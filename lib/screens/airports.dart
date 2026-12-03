import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
import '../site.dart';
import '../theme.dart';
import '../ui.dart';

/// المطارات والدعوات: مناطق التشغيل (GPS) + دعوات الدخول من بره المطار + مفتاح الإشعارات.
class AirportsPage extends StatefulWidget {
  final Staff me;
  final CfgStore cfg;
  const AirportsPage({super.key, required this.me, required this.cfg});
  @override
  State<AirportsPage> createState() => _AirportsPageState();
}

class _Zone {
  final TextEditingController n, lat, lng, r;
  bool on;
  _Zone({String name = '', num? la, num? lo, num rad = 3000, this.on = true})
      : n = TextEditingController(text: name),
        lat = TextEditingController(text: la == null ? '' : '$la'),
        lng = TextEditingController(text: lo == null ? '' : '$lo'),
        r = TextEditingController(text: '$rad');
  void dispose() {
    for (final c in [n, lat, lng, r]) {
      c.dispose();
    }
  }
}

class _AirportsPageState extends State<AirportsPage> {
  bool _lock = true;
  bool _init = false;
  bool _saving = false;
  final _ttl = TextEditingController(text: '10');
  final List<_Zone> _zones = [];

  // دعوات
  final _inName = TextEditingController();
  final _inHours = TextEditingController();
  final _inMax = TextEditingController();
  int _dur = 1440;
  bool _making = false;

  // إشعارات
  final _vapid = TextEditingController();
  bool _vInit = false;

  static const _durs = <(int, String)>[
    (30, 'نص ساعة'),
    (60, 'ساعة'),
    (360, '6 ساعات'),
    (1440, 'يوم'),
    (4320, '3 أيام'),
    (10080, 'أسبوع'),
    (0, 'بدون حدود'),
  ];

  @override
  void dispose() {
    for (final z in _zones) {
      z.dispose();
    }
    for (final c in [_ttl, _inName, _inHours, _inMax, _vapid]) {
      c.dispose();
    }
    super.dispose();
  }

  void _loadFrom(CfgStore cfg) {
    final g = cfg.cfg['gf'] is Map ? cfg.gf : null;
    if (g == null) {
      // نفس الافتراضي في الموقع
      _lock = true;
      _ttl.text = '10';
      _zones.add(_Zone(name: 'مطار برج العرب الدولي', la: 30.9177, lo: 29.6964, rad: 3000));
    } else {
      _lock = g['on'] == 1 || g['on'] == true;
      _ttl.text = '${g['ttl'] ?? 10}';
      for (final z in (g['z'] as List? ?? [])) {
        if (z is! Map) continue;
        _zones.add(_Zone(
          name: '${z['n'] ?? ''}',
          la: z['lat'] as num?,
          lo: z['lng'] as num?,
          rad: (z['r'] as num?) ?? 3000,
          on: z['on'] != 0,
        ));
      }
    }
    _init = true;
  }

  Future<void> _here(_Zone z) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) toast(context, 'شغّل الـ GPS من إعدادات الموبايل');
        return;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
        if (mounted) toast(context, 'اسمح للتطبيق بالوصول للموقع');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)));
      setState(() {
        z.lat.text = pos.latitude.toStringAsFixed(6);
        z.lng.text = pos.longitude.toStringAsFixed(6);
      });
      if (mounted) toast(context, 'تم أخذ إحداثيات موقعك ✓');
    } catch (_) {
      if (mounted) toast(context, 'تعذر تحديد موقعك — جرّب تاني');
    }
  }

  Future<void> _saveZones() async {
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < _zones.length; i++) {
      final z = _zones[i];
      final la = double.tryParse(z.lat.text.trim());
      final lo = double.tryParse(z.lng.text.trim());
      final r = double.tryParse(z.r.text.trim());
      if (la == null || lo == null || la < -90 || la > 90 || lo < -180 || lo > 180 ||
          r == null || r < 50 || r > 50000) {
        toast(context, 'راجع إحداثيات ونصف قطر المنطقة ${i + 1} (من 50 لـ 50000 متر)');
        return;
      }
      out.add({
        'n': z.n.text.trim().substring(0, min(60, z.n.text.trim().length)),
        'lat': la,
        'lng': lo,
        'r': r.round(),
        'on': z.on ? 1 : 0,
      });
    }
    if (_lock && !out.any((z) => z['on'] == 1)) {
      final ok = await confirmDlg(context, 'مفيش منطقة مفعّلة',
          'الموقع هيفضل مفتوح للكل. تكمل؟', ok: 'كمّل');
      if (!ok) return;
    }
    setState(() => _saving = true);
    try {
      await patchCfg({
        'gf': {
          'on': _lock ? 1 : 0,
          'ttl': (int.tryParse(_ttl.text.trim()) ?? 10).clamp(1, 120),
          'z': out,
        }
      });
      if (mounted) toast(context, 'تم الحفظ ✓');
    } catch (_) {
      if (mounted) toast(context, 'لا تملك صلاحية التعديل');
    }
    if (mounted) setState(() => _saving = false);
  }

  String _code() {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(8, (_) => a[r.nextInt(a.length)]).join();
  }

  Future<void> _makeInvite() async {
    final h = double.tryParse(_inHours.text.trim());
    final dur = (h != null && h > 0) ? (h * 60).round() : _dur;
    final mt = _inMax.text.trim();
    final mx = mt.isEmpty ? 1 : max(0, int.tryParse(mt) ?? 0);
    final nm = _inName.text.trim();
    setState(() => _making = true);
    try {
      await FirebaseFirestore.instance.doc('gateInvites/${_code()}').set({
        'n': nm.substring(0, min(40, nm.length)),
        'dur': dur,
        'max': mx,
        'at': DateTime.now().millisecondsSinceEpoch,
        'by': widget.me.email,
      });
      _inName.clear();
      _inHours.clear();
      _inMax.clear();
      if (mounted) toast(context, 'تم إنشاء الدعوة ✓');
    } catch (_) {
      if (mounted) toast(context, 'لا تملك صلاحية — انشر قواعد gateInvites');
    }
    if (mounted) setState(() => _making = false);
  }

  String _durText(int d) {
    if (d <= 0) return 'بدون حدود';
    if (d < 60) return '$d دقيقة';
    if (d < 1440) return '${(d / 60).toStringAsFixed(d % 60 == 0 ? 0 : 1)} ساعة';
    return '${(d / 1440).toStringAsFixed(d % 1440 == 0 ? 0 : 1)} يوم';
  }

  Future<void> _saveVapid() async {
    final v = _vapid.text.trim();
    if (v.isNotEmpty && !RegExp(r'^[A-Za-z0-9_-]{80,100}$').hasMatch(v)) {
      toast(context, 'المفتاح غير صالح');
      return;
    }
    try {
      await cfgRef.set({'push': v.isEmpty ? FieldValue.delete() : {'vapid': v}},
          SetOptions(merge: true));
      if (mounted) toast(context, 'تم الحفظ ✓');
    } catch (_) {
      if (mounted) toast(context, 'لا تملك صلاحية التعديل');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_init && widget.cfg.loaded) _loadFrom(widget.cfg);
    if (!_vInit && widget.cfg.loaded) {
      _vapid.text = '${widget.cfg.push['vapid'] ?? ''}';
      _vInit = true;
    }
    if (!_init) return const PageSkeleton();
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Reveal(
          child: PageHeader('المطارات والدعوات',
              'الموقع بيفتح بس جوه المناطق دي — أو بدعوة منك. للأدمن فقط',
              lead: const IconBox(Icons.flight_land_rounded,
                  fg: kRed, bg: kBadBg, size: 54)),
        ),
        const SizedBox(height: 16),
        Reveal(index: 1, child: _zonesCard()),
        const SizedBox(height: 14),
        Reveal(index: 2, child: _invitesCard()),
        const SizedBox(height: 14),
        Reveal(index: 3, child: _pushCard()),
      ],
    );
  }

  // ───────── مناطق التشغيل ─────────
  Widget _zonesCard() {
    return AppCard(
      top: _lock ? kOk : kMute,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('📍 مناطق التشغيل', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 6),
        SwitchTile('قفل الموقع على المناطق دي', 'لو مقفول الموقع مفتوح للكل', _lock,
            (v) => setState(() => _lock = v)),
        Row(children: [
          Text('إعادة فحص الموقع كل', style: T(13, c: kMute)),
          const SizedBox(width: 10),
          SizedBox(
            width: 76,
            child: TextField(
              controller: _ttl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: T(15),
            ),
          ),
          const SizedBox(width: 10),
          Text('دقيقة', style: T(13, c: kMute)),
        ]),
        const SizedBox(height: 14),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(children: [
            if (_zones.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text('مفيش مناطق — لو القفل شغّال من غير مناطق الموقع هيفضل مفتوح للكل.',
                    style: T(12.5, c: kMute, w: FontWeight.w500)),
              ),
            for (var i = 0; i < _zones.length; i++)
              Reveal(key: ObjectKey(_zones[i]), child: _zoneCard(_zones[i], i)),
          ]),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 10, runSpacing: 10, children: [
          GhostButton('إضافة منطقة (مطار جديد)', icon: Icons.add_rounded, onTap: () {
            tap();
            setState(() => _zones.add(_Zone()));
          }),
          GradButton('حفظ المناطق',
              icon: Icons.check_rounded, dense: true, busy: _saving, onTap: _saveZones),
        ]),
        const SizedBox(height: 10),
        Text(
            'الفحص بيتم من موقع الجهاز (GPS) — جوه المباني الدقة ممكن تقل، فخلّي نصف القطر مريح (مثلًا 2-3 كم للمطار). لوحة الأدمن مش متقفلة عليك.',
            style: T(12, c: kMute, w: FontWeight.w500, h: 1.7)),
      ]),
    );
  }

  Widget _zoneCard(_Zone z, int i) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF9F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
            controller: z.n,
            style: T(15),
            decoration: const InputDecoration(hintText: 'اسم المنطقة / المطار')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _num(z.lng, 'خط الطول')),
          const SizedBox(width: 8),
          Expanded(child: _num(z.lat, 'خط العرض')),
          const SizedBox(width: 8),
          Expanded(child: _num(z.r, 'نصف القطر (م)', dec: false)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Switch(
            value: z.on,
            activeThumbColor: Colors.white,
            activeTrackColor: kOk,
            onChanged: (v) {
              tap();
              setState(() => z.on = v);
            },
          ),
          Text('مفعّلة', style: T(13, w: FontWeight.w700)),
          const Spacer(),
          GhostButton('موقعي الحالي', icon: Icons.my_location_rounded, onTap: () => _here(z)),
          const SizedBox(width: 8),
          GhostButton('حذف', icon: Icons.delete_outline_rounded, color: kBad, onTap: () async {
            final ok = await confirmDlg(context, 'حذف المنطقة',
                'تحذف "${z.n.text.trim().isEmpty ? 'المنطقة ${i + 1}' : z.n.text.trim()}"؟',
                ok: 'حذف', danger: true);
            if (!ok) return;
            setState(() => _zones.removeAt(i).dispose());
          }),
        ]),
      ]),
    );
  }

  Widget _num(TextEditingController c, String hint, {bool dec = true}) => TextField(
        controller: c,
        textDirection: TextDirection.ltr,
        keyboardType: TextInputType.numberWithOptions(decimal: dec, signed: dec),
        style: T(14),
        decoration: InputDecoration(hintText: hint),
      );

  // ───────── الدعوات ─────────
  Widget _invitesCard() {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('🎟️ دعوات الدخول من بِرّه المطار', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(
            controller: _inName,
            maxLength: 40,
            style: T(15),
            decoration: const InputDecoration(
                hintText: 'لمين الدعوة؟ (اختياري)', counterText: '')),
        const SizedBox(height: 10),
        InputDecorator(
          decoration: const InputDecoration(),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _dur,
              isExpanded: true,
              style: T(15),
              items: [
                for (final d in _durs) DropdownMenuItem(value: d.$1, child: Text(d.$2))
              ],
              onChanged: (v) => setState(() => _dur = v ?? 1440),
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
            controller: _inHours,
            textDirection: TextDirection.ltr,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: T(15),
            decoration: const InputDecoration(hintText: 'أو مدة مخصصة بالساعات')),
        const SizedBox(height: 10),
        TextField(
            controller: _inMax,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.number,
            style: T(15),
            decoration: const InputDecoration(
                hintText: 'عدد الأشخاص (فاضي = شخص واحد، 0 = بدون حد)')),
        const SizedBox(height: 14),
        GradButton('إنشاء دعوة',
            icon: Icons.confirmation_number_outlined, busy: _making, onTap: _makeInvite),
        const SizedBox(height: 10),
        Text(
            'المؤقت بيبدأ من أول مرة اللينك يتفتح (من أي جهاز) وبعدها بيتحسب للكل. «بدون حدود» تفضل شغّالة لحد ما تلغيها. اللينك بيشتغل لشخص واحد لو سبت العدد فاضي (اكتب رقم لأكتر، أو 0 لبدون حد) — كل جهاز بيتحسب شخص. لو الدعوة خلصت مدتها أو اتلغت أو اكتمل عددها، المستخدم بيتقفل عليه خلال دقيقة.',
            style: T(12, c: kMute, w: FontWeight.w500, h: 1.7)),
        const SizedBox(height: 14),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('gateInvites')
              .orderBy('at', descending: true)
              .limit(100)
              .snapshots(),
          builder: (context, s) {
            if (s.hasError) {
              return Text('تعذر تحميل الدعوات — راجع الصلاحيات',
                  style: T(13, c: kBad));
            }
            if (!s.hasData) {
              return const Padding(
                  padding: EdgeInsets.all(14),
                  child: Center(child: CircularProgressIndicator(color: kRed)));
            }
            final docs = s.data!.docs;
            if (docs.isEmpty) return Text('مفيش دعوات.', style: T(13, c: kMute));
            return Column(children: [
              for (var i = 0; i < docs.length; i++)
                Reveal(
                    key: ValueKey(docs[i].id),
                    index: i > 6 ? 6 : i,
                    child: _InviteTile(
                        id: docs[i].id, v: docs[i].data(), durText: _durText)),
            ]);
          },
        ),
      ]),
    );
  }

  // ───────── إشعارات ─────────
  Widget _pushCard() {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('🔔 إشعارات الطلب (حتى والموقع مقفول)', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 12),
        TextField(
            controller: _vapid,
            textDirection: TextDirection.ltr,
            style: T(13),
            decoration: const InputDecoration(hintText: 'VAPID Public Key')),
        const SizedBox(height: 12),
        GradButton('حفظ المفتاح', icon: Icons.check_rounded, onTap: _saveVapid),
        const SizedBox(height: 10),
        Text(
            'من غير المفتاح ده + تحديث الـ Worker (ملف worker.js المرفق) الإشعار بيوصل بس والموقع مفتوح في الخلفية.',
            style: T(12, c: kMute, w: FontWeight.w500, h: 1.7)),
      ]),
    );
  }
}

class _InviteTile extends StatelessWidget {
  final String id;
  final Map<String, dynamic> v;
  final String Function(int) durText;
  const _InviteTile({required this.id, required this.v, required this.durText});

  @override
  Widget build(BuildContext context) {
    final link = '$kSite/#inv=$id';
    final dur = (v['dur'] as num?)?.toInt() ?? 0;
    final max = (v['max'] as num?)?.toInt() ?? 0;
    final at = (v['at'] as num?)?.toInt() ?? 0;
    final by = (v['by'] as String?) ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF9F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
              child: Text((v['n'] as String?)?.isNotEmpty == true ? v['n'] : 'بدون اسم',
                  style: T(15, w: FontWeight.w800))),
          Text('⏱ ${durText(dur)}', style: T(12.5, c: kMute)),
        ]),
        const SizedBox(height: 6),
        Text(id,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
                fontFamily: 'monospace', letterSpacing: 3, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.doc('gateuse/$id').snapshots(),
          builder: (_, s) {
            String t = max > 0 ? '👥 0 / $max · لسه ما اتفتحتش' : '👥 0 (بدون حد) · لسه ما اتفتحتش';
            final d = s.data;
            if (d != null && d.exists) {
              final z = d.data() ?? {};
              final n = ((z['u'] as Map?) ?? {}).length;
              final a = (z['at'] as num?)?.toInt() ?? 0;
              String e = ' · بدون انتهاء';
              if (dur > 0 && a > 0) {
                final end = DateTime.fromMillisecondsSinceEpoch(a + dur * 60000);
                e = ' · ${end.isBefore(DateTime.now()) ? 'انتهت' : 'تنتهي'} ${_fmt(end)}';
              }
              t = '👥 $n${max > 0 ? ' / $max' : ' (بدون حد)'}$e';
            }
            return Text(t, style: T(12.5, c: kMute, w: FontWeight.w500));
          },
        ),
        if (at > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
                'اتعملت ${_fmt(DateTime.fromMillisecondsSinceEpoch(at))}${by.isEmpty ? '' : ' — $by'}',
                style: T(11.5, c: kMute, w: FontWeight.w500)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GhostButton('نسخ اللينك', icon: Icons.copy_rounded, onTap: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (context.mounted) toast(context, 'تم نسخ لينك الدعوة ✓');
          }),
          GhostButton('مشاركة', icon: Icons.ios_share_rounded, onTap: () {
            Share.share('دعوة دخول منيو Target:\n$link');
          }),
          GhostButton('إلغاء الدعوة', icon: Icons.block_rounded, color: kBad, onTap: () async {
            final ok = await confirmDlg(context, 'إلغاء الدعوة',
                'أي جهاز بيستخدمها هيتقفل عليه.',
                ok: 'إلغاء الدعوة', danger: true);
            if (!ok) return;
            try {
              await FirebaseFirestore.instance.doc('gateInvites/$id').delete();
              if (context.mounted) toast(context, 'تم إلغاء الدعوة');
            } catch (_) {
              if (context.mounted) toast(context, 'تعذر الإلغاء');
            }
          }),
        ]),
      ]),
    );
  }

  static String _fmt(DateTime d) {
    final h = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    String p(int x) => x.toString().padLeft(2, '0');
    return '${d.year}/${p(d.month)}/${p(d.day)} $h:${p(d.minute)} ${d.hour >= 12 ? 'م' : 'ص'}';
  }
}
