import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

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
    if (u == null || !mounted || u.build <= _dismissed) return;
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

enum _Phase { idle, downloading, installing, error }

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
  StreamSubscription<OtaEvent>? _sub;
  _Phase _phase = _Phase.idle;
  double _p = 0;
  String _err = '';

  @override
  void dispose() {
    _sub?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  void _start() {
    HapticFeedback.mediumImpact();
    setState(() {
      _phase = _Phase.downloading;
      _p = 0;
      _err = '';
    });
    try {
      _sub?.cancel();
      _sub = OtaUpdate()
          .execute(
            widget.u.apk,
            destinationFilename: 'target-admin-${widget.u.build}.apk',
            sha256checksum: widget.u.sha.isEmpty ? null : widget.u.sha,
          )
          .listen((e) {
        if (!mounted) return;
        switch (e.status) {
          case OtaStatus.DOWNLOADING:
            setState(() => _p = ((double.tryParse(e.value ?? '0') ?? 0) / 100)
                .clamp(0.0, 1.0));
            break;
          case OtaStatus.INSTALLING:
            setState(() => _phase = _Phase.installing);
            break;
          case OtaStatus.INSTALLATION_DONE:
            Navigator.of(context).maybePop();
            break;
          case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
            _fail('فعّل «السماح بالتثبيت من هذا المصدر» للتطبيق من الإعدادات، وبعدين اضغط تحديث تاني.');
            break;
          case OtaStatus.CHECKSUM_ERROR:
            _fail('الملف اتحمّل ناقص — جرّب تاني.');
            break;
          case OtaStatus.CANCELED:
            _fail('اتلغى التثبيت.');
            break;
          default:
            _fail('تعذر التحديث — راجع الإنترنت وجرّب تاني.');
        }
      }, onError: (_) => _fail('تعذر التحديث — راجع الإنترنت وجرّب تاني.'));
    } catch (_) {
      _fail('تعذر بدء التحديث.');
    }
  }

  void _fail(String m) {
    HapticFeedback.heavyImpact();
    setState(() {
      _phase = _Phase.error;
      _err = m;
    });
  }

  @override
  Widget build(BuildContext context) {
    final busy = _phase == _Phase.downloading || _phase == _Phase.installing;
    return PopScope(
      canPop: !busy,
      child: SafeArea(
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
                child: Text('تحديث جديد متاح',
                    style: T(22, w: FontWeight.w800))),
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
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                        scale: Tween<double>(begin: .96, end: 1).animate(a),
                        child: c)),
                child: _body(),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.downloading:
      case _Phase.installing:
        final inst = _phase == _Phase.installing;
        return Column(
            key: ValueKey(_phase),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                    child: Text(inst ? 'بيتم التثبيت…' : 'بنحمّل التحديث…',
                        style: T(14, w: FontWeight.w800))),
                if (!inst)
                  Text('${(_p * 100).round()}%',
                      style: T(14, c: kRed, w: FontWeight.w800)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: SizedBox(
                  height: 10,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: inst ? 1 : _p),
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
                  inst
                      ? 'اضغط «تحديث» في نافذة أندرويد، والتطبيق هيفتح لوحده بعد التثبيت.'
                      : 'متقفلش التطبيق لحد ما التحميل يخلص.',
                  style: T(12.5, c: kMute, w: FontWeight.w500, h: 1.6)),
            ]);
      case _Phase.error:
        return Column(
            key: const ValueKey('err'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: kBadBg, borderRadius: BorderRadius.circular(14)),
                child: Text(_err, style: T(13, c: kBad, h: 1.6)),
              ),
              const SizedBox(height: 12),
              GradButton('حاول تاني', icon: Icons.refresh_rounded, onTap: _start),
              const SizedBox(height: 8),
              GhostButton('لاحقًا', onTap: () => Navigator.of(context).maybePop()),
            ]);
      case _Phase.idle:
        return Column(
            key: const ValueKey('idle'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GradButton('حدّث الآن',
                  icon: Icons.download_rounded, onTap: _start),
              const SizedBox(height: 8),
              Center(
                child: GhostButton('لاحقًا',
                    onTap: () => Navigator.of(context).maybePop()),
              ),
            ]);
    }
  }
}
