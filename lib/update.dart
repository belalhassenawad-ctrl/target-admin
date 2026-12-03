import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'theme.dart';
import 'ui.dart';

/// اسم الريبو "owner/repo" — بيتحقن وقت البناء من GitHub Actions (--dart-define=REPO=...).
const String kRepo = String.fromEnvironment('REPO');

class UpdateInfo {
  final int build;
  final String name, apk, notes, sha;
  const UpdateInfo(this.build, this.name, this.apk, this.notes, this.sha);
}

/// بيقرا version.json من آخر Release. بيرجّع null لو مفيش تحديث أو حصل خطأ.
Future<UpdateInfo?> checkForUpdate() async {
  if (kRepo.isEmpty) return null;
  try {
    final r = await http
        .get(
          Uri.parse('https://github.com/$kRepo/releases/latest/download/version.json'),
          headers: const {'Cache-Control': 'no-cache'},
        )
        .timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final cur = int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
    final b = (j['build'] as num?)?.toInt() ?? 0;
    final apk = (j['apk'] as String?) ?? '';
    if (b <= cur || apk.isEmpty) return null;
    return UpdateInfo(b, (j['name'] as String?) ?? '$b', apk,
        (j['notes'] as String?)?.trim() ?? '', (j['sha256'] as String?) ?? '');
  } catch (_) {
    return null;
  }
}


enum UpState { idle, downloading, ready, error }

/// بيحمّل التحديث لوحده في الخلفية (بيكمّل من حيث وقف لو النت قطع)، بيعرض التقدّم في الإشعارات،
/// وبيحتفظ بالملف على الجهاز — فلما تضغط «ثبّت» بيتثبّت على طول من غير ما يحمّل من الأول.
class UpdateManager extends ChangeNotifier {
  UpdateManager._();
  static final UpdateManager I = UpdateManager._();

  UpdateInfo? info;
  UpState state = UpState.idle;
  double progress = 0;
  String error = '';
  File? _apk;
  bool _busy = false, _notifInit = false;
  int _lastNotifPct = -10;
  final FlutterLocalNotificationsPlugin _np = FlutterLocalNotificationsPlugin();

  Future<void> _initNotif() async {
    if (_notifInit) return;
    _notifInit = true;
    try {
      await _np.initialize(
        const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (r) {
          if (r.payload == 'install') install();
        },
      );
      await _np
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  Future<void> _notifProgress(int pct) async {
    if ((pct - _lastNotifPct).abs() < 3 && pct != 100) return;
    _lastNotifPct = pct;
    try {
      await _np.show(
        7001,
        'بنحمّل تحديث لوحة التحكم',
        'الإصدار ${info?.name ?? ''} — $pct%',
        NotificationDetails(
            android: AndroidNotificationDetails('upd_progress', 'تحميل التحديث',
                channelDescription: 'تقدّم تحميل تحديث التطبيق',
                importance: Importance.low,
                priority: Priority.low,
                showProgress: true,
                maxProgress: 100,
                progress: pct,
                onlyAlertOnce: true,
                ongoing: true,
                autoCancel: false)),
      );
    } catch (_) {}
  }

  Future<void> _notifReady() async {
    try {
      await _np.cancel(7001);
      await _np.show(
        7002,
        'التحديث جاهز ✓',
        'اضغط لتثبيت الإصدار ${info?.name ?? ''}',
        const NotificationDetails(
            android: AndroidNotificationDetails('upd_ready', 'التحديث جاهز',
                channelDescription: 'إشعار جاهزية التحديث',
                importance: Importance.high,
                priority: Priority.high)),
        payload: 'install',
      );
    } catch (_) {}
  }

  Future<File> _target(UpdateInfo u) async {
    final d = await getTemporaryDirectory();
    return File('${d.path}/target-admin-${u.build}.apk');
  }

  Future<bool> _verify(File f, String sha) async {
    if (!await f.exists()) return false;
    if (sha.isEmpty) return await f.length() > 1000000;
    final d = await sha256.bind(f.openRead()).first;
    return d.toString().toLowerCase() == sha.toLowerCase();
  }

  Future<void> _cleanOld(UpdateInfo u, File keep) async {
    try {
      final dir = keep.parent;
      await for (final e in dir.list()) {
        final n = e.path.split('/').last;
        if (n.startsWith('target-admin-') &&
            !n.startsWith('target-admin-${u.build}.apk')) {
          try {
            await e.delete();
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// بدء (أو استكمال) تحميل التحديث. آمنة تتنادى أكتر من مرة.
  Future<void> begin(UpdateInfo u, {bool force = false}) async {
    if (_busy) return;
    if (!force && info?.build == u.build && state == UpState.ready) return;
    _busy = true;
    info = u;
    error = '';
    state = UpState.downloading;
    notifyListeners();
    await _initNotif();
    try {
      final apk = await _target(u);
      _apk = apk;
      await _cleanOld(u, apk);
      if (await _verify(apk, u.sha)) {
        _finish();
        return;
      }
      if (await apk.exists()) await apk.delete();
      final part = File('${apk.path}.part');
      final client = http.Client();
      try {
        for (var attempt = 0; attempt < 2; attempt++) {
          var have = await part.exists() ? await part.length() : 0;
          final req = http.Request('GET', Uri.parse(u.apk));
          if (have > 0) req.headers['Range'] = 'bytes=$have-';
          final res = await client.send(req).timeout(const Duration(seconds: 30));
          if (res.statusCode == 416) {
            if (await part.exists()) await part.delete();
            continue;
          }
          if (res.statusCode != 200 && res.statusCode != 206) {
            throw Exception('HTTP ${res.statusCode}');
          }
          final resumed = res.statusCode == 206;
          if (!resumed) have = 0;
          final total = have + (res.contentLength ?? 0);
          final sink = part.openWrite(mode: resumed ? FileMode.append : FileMode.write);
          var got = have;
          var tick = DateTime.now();
          try {
            await for (final chunk in res.stream.timeout(const Duration(seconds: 40))) {
              sink.add(chunk);
              got += chunk.length;
              if (total > 0 && DateTime.now().difference(tick).inMilliseconds > 250) {
                tick = DateTime.now();
                progress = (got / total).clamp(0.0, 1.0);
                notifyListeners();
                unawaited(_notifProgress((progress * 100).round()));
              }
            }
          } finally {
            await sink.close();
          }
          break;
        }
      } finally {
        client.close();
      }
      if (!await part.exists()) throw Exception('no file');
      await part.rename(apk.path);
      if (!await _verify(apk, u.sha)) {
        await apk.delete();
        throw Exception('checksum');
      }
      _finish();
    } catch (e) {
      _busy = false;
      state = UpState.error;
      error = e.toString().contains('checksum')
          ? 'الملف اتحمّل ناقص — اضغط «حاول تاني».'
          : 'انقطع التحميل — اضغط «حاول تاني» وهيكمّل من حيث وقف.';
      try {
        await _np.cancel(7001);
      } catch (_) {}
      notifyListeners();
    }
  }

  void _finish() {
    _busy = false;
    progress = 1;
    state = UpState.ready;
    notifyListeners();
    unawaited(_notifReady());
  }

  /// فتح مثبّت أندرويد على الملف المحمّل (من غير تحميل تاني).
  Future<String?> install() async {
    final f = _apk;
    if (f == null || state != UpState.ready || !await f.exists()) {
      return 'الملف مش جاهز — جرّب تاني.';
    }
    try {
      final r = await OpenFilex.open(f.path,
          type: 'application/vnd.android.package-archive');
      if (r.type == ResultType.done) return null;
      return 'فعّل «السماح بالتثبيت من هذا المصدر» للتطبيق من الإعدادات، وبعدين اضغط ثبّت تاني.';
    } catch (_) {
      return 'تعذر فتح المثبّت.';
    }
  }
}

/// بيفحص التحديثات تلقائي: عند فتح التطبيق، وكل مرة ترجع له من الخلفية (بحد أدنى 5 دقايق).
class UpdateGate extends StatefulWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  DateTime? _last;
  bool _showing = false;
  int _dismissed = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_showing || kRepo.isEmpty) return;
    final now = DateTime.now();
    if (_last != null && now.difference(_last!) < const Duration(minutes: 5)) return;
    _last = now;
    final u = await checkForUpdate();
    if (u == null) return;
    // تحميل تلقائي في الخلفية بمجرد وجود تحديث (بيكمّل من حيث وقف ويظهر في الإشعارات)
    unawaited(UpdateManager.I.begin(u));
    if (!mounted || u.build <= _dismissed) return;
    _showing = true;
    await showUpdateSheet(context, u);
    _dismissed = u.build; // لو قفلها "لاحقًا" مش هنزعجه تاني لحد ما يفتح التطبيق من جديد
    _showing = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<void> showUpdateSheet(BuildContext context, UpdateInfo u) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 460),
        reverseDuration: Duration(milliseconds: 260),
        curve: Curves.easeOutQuart,
        reverseCurve: Curves.easeInCubic),
    builder: (_) => Directionality(
        textDirection: TextDirection.rtl, child: _UpdateSheet(u: u)),
  );
}

/// زرار "تحقق من تحديث" اليدوي (من السايد بار).
Future<void> checkUpdateManually(BuildContext context) async {
  toast(context, 'بنفحص التحديثات…');
  final u = await checkForUpdate();
  if (!context.mounted) return;
  if (u == null) {
    toast(context, kRepo.isEmpty
        ? 'التحديث التلقائي متاح بس في النسخة المبنية من GitHub'
        : 'أنت على آخر إصدار ✓');
  } else {
    unawaited(UpdateManager.I.begin(u));
    await showUpdateSheet(context, u);
  }
}

/// سطر الإصدار الحالي في السايد بار.
class VersionRow extends StatelessWidget {
  const VersionRow({super.key});
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (_, s) {
        final v = s.data?.version ?? '';
        return Pressable(
          onTap: () => checkUpdateManually(context),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              const Icon(Icons.system_update_alt_rounded,
                  color: Colors.white54, size: 18),
              const SizedBox(width: 8),
              Expanded(
                  child: Text('تحقق من تحديث',
                      style: T(12.5, c: Colors.white70, w: FontWeight.w600))),
              if (v.isNotEmpty)
                Text('v$v',
                    textDirection: TextDirection.ltr,
                    style: T(11.5, c: Colors.white38, w: FontWeight.w600)),
            ]),
          ),
        );
      },
    );
  }
}

class _UpdateSheet extends StatefulWidget {
  final UpdateInfo u;
  const _UpdateSheet({required this.u});
  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);
  String _msg = '';

  @override
  void initState() {
    super.initState();
    UpdateManager.I.begin(widget.u); // لو لسه ما بدأش
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _install() async {
    HapticFeedback.mediumImpact();
    final m = await UpdateManager.I.install();
    if (mounted) setState(() => _msg = m ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                  color: kLine, borderRadius: BorderRadius.circular(9))),
          const SizedBox(height: 22),
          Reveal(
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (_, c) => Transform.scale(
                  scale: 1 + .06 * Curves.easeInOut.transform(_pulse.value),
                  child: c),
              child: Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  gradient: kRedGrad,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                        color: kRed.withValues(alpha: .4),
                        blurRadius: 26,
                        offset: const Offset(0, 10))
                  ],
                ),
                child: const Icon(Icons.rocket_launch_rounded,
                    color: Colors.white, size: 36),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Reveal(
              index: 1,
              child: Text('تحديث جديد متاح', style: T(22, w: FontWeight.w800))),
          const SizedBox(height: 8),
          Reveal(
            index: 2,
            child: Pill('الإصدار ${widget.u.name}', fg: kRed, bg: kBadBg),
          ),
          if (widget.u.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Reveal(
              index: 3,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 140),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: const Color(0xFFF6F3F0),
                    borderRadius: BorderRadius.circular(16)),
                child: SingleChildScrollView(
                  child: Text(widget.u.notes,
                      style: T(13.5, c: kMute, h: 1.7, w: FontWeight.w500)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          ListenableBuilder(
            listenable: UpdateManager.I,
            builder: (context, _) => AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _body(UpdateManager.I),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _later(String t) => Center(
      child: GhostButton(t, onTap: () => Navigator.of(context).maybePop()));

  Widget _body(UpdateManager m) {
    switch (m.state) {
      case UpState.ready:
        return Column(
            key: const ValueKey('ready'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('التحديث اتحمّل وجاهز ✓ — اضغط ثبّت وهيفتح لوحده بعد التثبيت.',
                  textAlign: TextAlign.center,
                  style: T(13, c: kOk, w: FontWeight.w700, h: 1.6)),
              const SizedBox(height: 12),
              GradButton('ثبّت الآن', icon: Icons.system_update_alt_rounded, onTap: _install),
              if (_msg.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: kBadBg, borderRadius: BorderRadius.circular(14)),
                  child: Text(_msg, style: T(13, c: kBad, h: 1.6)),
                ),
              ],
              const SizedBox(height: 8),
              _later('لاحقًا'),
            ]);
      case UpState.error:
        return Column(
            key: const ValueKey('err'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: kBadBg, borderRadius: BorderRadius.circular(14)),
                child: Text(m.error, style: T(13, c: kBad, h: 1.6)),
              ),
              const SizedBox(height: 12),
              GradButton('حاول تاني',
                  icon: Icons.refresh_rounded,
                  onTap: () => m.begin(widget.u, force: true)),
              const SizedBox(height: 8),
              _later('لاحقًا'),
            ]);
      case UpState.idle:
      case UpState.downloading:
        final p = m.progress;
        return Column(
            key: const ValueKey('dl'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                    child: Text('بنحمّل التحديث…', style: T(14, w: FontWeight.w800))),
                Text('${(p * 100).round()}%',
                    style: T(14, c: kRed, w: FontWeight.w800)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: SizedBox(
                  height: 10,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: p),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Stack(children: [
                      Container(color: const Color(0xFFF0EBE8)),
                      FractionallySizedBox(
                        widthFactor: v.clamp(0.02, 1.0),
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                            decoration: const BoxDecoration(gradient: kRedGrad)),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                  'التحميل شغال في الخلفية وبتشوفه في الإشعارات — تقدر تقفل النافذة وتكمّل شغلك، وهيجيلك إشعار لما يجهز.',
                  style: T(12.5, c: kMute, w: FontWeight.w500, h: 1.6)),
              const SizedBox(height: 10),
              _later('إخفاء'),
            ]);
    }
  }
}
