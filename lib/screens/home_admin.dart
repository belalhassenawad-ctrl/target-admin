import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../site.dart';
import '../theme.dart';
import '../ui.dart';

/// الصفحة الرئيسية: فريق تطوير الموقع + فيديو الهيرو + كثافة الطبقة البيضاء.
class HomeAdminPage extends StatefulWidget {
  final CfgStore cfg;
  const HomeAdminPage({super.key, required this.cfg});
  @override
  State<HomeAdminPage> createState() => _HomeAdminPageState();
}

const _countryCodes = <(String, String, String)>[
  ('20', '🇪🇬', 'مصر'),
  ('966', '🇸🇦', 'السعودية'),
  ('971', '🇦🇪', 'الإمارات'),
  ('965', '🇰🇼', 'الكويت'),
  ('974', '🇶🇦', 'قطر'),
  ('973', '🇧🇭', 'البحرين'),
  ('968', '🇴🇲', 'عُمان'),
  ('962', '🇯🇴', 'الأردن'),
  ('961', '🇱🇧', 'لبنان'),
  ('964', '🇮🇶', 'العراق'),
  ('963', '🇸🇾', 'سوريا'),
  ('970', '🇵🇸', 'فلسطين'),
  ('967', '🇾🇪', 'اليمن'),
  ('218', '🇱🇾', 'ليبيا'),
  ('249', '🇸🇩', 'السودان'),
  ('212', '🇲🇦', 'المغرب'),
  ('213', '🇩🇿', 'الجزائر'),
  ('216', '🇹🇳', 'تونس'),
  ('90', '🇹🇷', 'تركيا'),
  ('44', '🇬🇧', 'بريطانيا'),
  ('1', '🇺🇸', 'أمريكا/كندا'),
  ('49', '🇩🇪', 'ألمانيا'),
  ('33', '🇫🇷', 'فرنسا'),
  ('39', '🇮🇹', 'إيطاليا'),
];

const _defRole = ('مصمم ومطور', 'Designer & Developer');
const _defTeam = <(String, String)>[
  ('بلال حسن عوض', 'Belal Hassen Awad'),
  ('يوسف محمد يوسف', 'Youssef Mohamed Youssef'),
  ('شهاب محمود إبراهيم', 'Shehab Mahmoud Ibrahim'),
];

class _Member {
  final TextEditingController a, e, r, re, n;
  String cc;
  _Member({String a0 = '', String e0 = '', String r0 = '', String re0 = '', String n0 = '', this.cc = '20'})
      : a = TextEditingController(text: a0),
        e = TextEditingController(text: e0),
        r = TextEditingController(text: r0),
        re = TextEditingController(text: re0),
        n = TextEditingController(text: n0);
  void dispose() {
    for (final c in [a, e, r, re, n]) {
      c.dispose();
    }
  }

  Map<String, dynamic> toMap() {
    final d = n.text.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
    return {
      'a': a.text.trim(),
      'e': e.text.trim(),
      'r': r.text.trim(),
      're': re.text.trim(),
      'cc': cc,
      if (d.isNotEmpty) 'n': d,
    };
  }
}

class _HomeAdminPageState extends State<HomeAdminPage> {
  bool _init = false;
  final List<_Member> _team = [];
  final _url = TextEditingController();
  double _ov = 60;
  bool _uploading = false;
  bool _savingTeam = false;
  String _status = '';

  @override
  void dispose() {
    for (final m in _team) {
      m.dispose();
    }
    _url.dispose();
    super.dispose();
  }

  void _load() {
    final hm = widget.cfg.hm;
    final tm = (hm['tm'] as List?) ?? [];
    if (tm.isNotEmpty) {
      for (final x in tm) {
        if (x is! Map) continue;
        _team.add(_Member(
          a0: '${x['a'] ?? ''}',
          e0: '${x['e'] ?? ''}',
          r0: '${x['r'] ?? ''}',
          re0: '${x['re'] ?? ''}',
          n0: '${x['n'] ?? ''}',
          cc: '${x['cc'] ?? '20'}',
        ));
      }
    } else {
      for (final d in _defTeam) {
        _team.add(_Member(a0: d.$1, e0: d.$2, r0: _defRole.$1, re0: _defRole.$2));
      }
    }
    _url.text = '${hm['v'] ?? ''}';
    final o = hm['o'];
    _ov = o is num ? o.toDouble().clamp(0, 95) : 60;
    _init = true;
  }

  Future<void> _save(Map<String, dynamic> hmPatch, {String ok = 'تم الحفظ ✓'}) async {
    try {
      await patchCfg({'hm': hmPatch});
      if (mounted) toast(context, ok);
    } catch (_) {
      if (mounted) toast(context, 'لا تملك صلاحية التعديل');
    }
  }

  Future<void> _saveTeam() async {
    for (final m in _team) {
      final d = m.n.text.replaceAll(RegExp(r'\D'), '');
      if (d.isNotEmpty && (d.length < 5 || d.length > 13)) {
        toast(context, 'اكتب رقم صحيح لـ ${m.a.text.trim().isEmpty ? 'العضو' : m.a.text.trim()}');
        return;
      }
    }
    setState(() => _savingTeam = true);
    await _save({'tm': _team.map((m) => m.toMap()).toList()}, ok: 'تم حفظ الفريق ✓');
    if (mounted) setState(() => _savingTeam = false);
  }

  Future<void> _resetTeam() async {
    final ok = await confirmDlg(context, 'استرجاع الافتراضي',
        'هيرجع الفريق للأسماء الأصلية ويمسح التعديلات.',
        ok: 'استرجاع');
    if (!ok) return;
    for (final m in _team) {
      m.dispose();
    }
    setState(() {
      _team
        ..clear()
        ..addAll(_defTeam.map((d) =>
            _Member(a0: d.$1, e0: d.$2, r0: _defRole.$1, re0: _defRole.$2)));
    });
    await _save({'tm': <dynamic>[]}, ok: 'اتسترجع الافتراضي ✓');
  }

  Future<void> _pickVideo() async {
    final f = await pickVideo();
    if (f == null) return;
    setState(() {
      _uploading = true;
      _status = 'جاري رفع الفيديو… ممكن ياخد دقيقة';
    });
    try {
      final u = await uploadVideo(f);
      await _save({'v': u.v, 'p': u.p}, ok: 'تم رفع الفيديو ✓');
      _url.text = u.v;
      _status = '';
    } catch (e) {
      _status = 'فشل الرفع — جرّب فيديو أصغر';
      if (mounted) toast(context, '${e is Exception ? e.toString().replaceFirst('Exception: ', '') : 'فشل رفع الفيديو'}');
    }
    if (mounted) setState(() => _uploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.cfg,
      builder: (context, _) {
        if (!_init && widget.cfg.loaded) _load();
        if (!_init) return const PageSkeleton();
        final hm = widget.cfg.hm;
        final video = '${hm['v'] ?? ''}';
        final poster = '${hm['p'] ?? ''}';
        final legacy = ((hm['ct'] as List?) ?? [])
            .whereType<Map>()
            .where((x) => '${x['n'] ?? ''}'.replaceAll(RegExp(r'\D'), '').length >= 5)
            .toList();
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            Reveal(
              child: PageHeader('الصفحة الرئيسية',
                  'فيديو الهيرو وفريق تطوير الموقع وأرقام تواصلهم',
                  lead: const IconBox(Icons.home_rounded, fg: kRed, bg: kBadBg, size: 54)),
            ),
            const SizedBox(height: 16),
            if (legacy.isNotEmpty) ...[
              Reveal(index: 1, child: _legacyCard(legacy)),
              const SizedBox(height: 14),
            ],
            Reveal(index: 1, child: _teamCard()),
            const SizedBox(height: 14),
            Reveal(index: 2, child: _videoCard(video, poster)),
            const SizedBox(height: 14),
            Reveal(index: 3, child: _overlayCard(poster)),
          ],
        );
      },
    );
  }

  Widget _legacyCard(List<Map> legacy) {
    return AppCard(
      top: kWarn,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('أرقام قديمة', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
            'في أرقام محفوظة من القائمة القديمة وما زالت ظاهرة للعملاء. انقل كل رقم لعضو الفريق المناسب ثم احذف القديمة.',
            style: T(12.5, c: kMute, w: FontWeight.w500, h: 1.7)),
        const SizedBox(height: 8),
        for (final x in legacy)
          Text('${x['l'] ?? x['le'] ?? ''} — +${x['cc'] ?? '20'} ${x['n']}',
              textDirection: TextDirection.ltr, style: T(13)),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GhostButton('حذف الأرقام القديمة',
              icon: Icons.delete_outline_rounded,
              color: kBad,
              onTap: () => _save({'ct': <dynamic>[]}, ok: 'اتحذفت ✓')),
        ),
      ]),
    );
  }

  // ───────── فريق التطوير ─────────
  Widget _teamCard() {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('فريق تطوير الموقع', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(children: [
            for (var i = 0; i < _team.length; i++)
              Reveal(key: ObjectKey(_team[i]), child: _memberCard(_team[i], i)),
          ]),
        ),
        Wrap(spacing: 10, runSpacing: 10, children: [
          GhostButton('إضافة عضو', icon: Icons.add_rounded, onTap: () {
            tap();
            setState(() => _team.add(_Member(r0: _defRole.$1, re0: _defRole.$2)));
          }),
          GhostButton('استرجاع الافتراضي', icon: Icons.restore_rounded, onTap: _resetTeam),
          GradButton('حفظ الفريق',
              icon: Icons.check_rounded, dense: true, busy: _savingTeam, onTap: _saveTeam),
        ]),
        const SizedBox(height: 10),
        Text(
            'بيظهر في القائمة الجانبية تحت اسم كل عضو. العضو اللي من غير اسم مش بيظهر. رقم الهاتف اختياري، ولما يتكتب بيظهر للعملاء في «تواصل معنا» وبيفتح الاتصال عند الضغط عليه.',
            style: T(12, c: kMute, w: FontWeight.w500, h: 1.7)),
      ]),
    );
  }

  Widget _memberCard(_Member m, int i) {
    Widget f(String label, TextEditingController c, {bool ltr = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: T(12.5, w: FontWeight.w800)),
            const SizedBox(height: 5),
            TextField(
                controller: c,
                style: T(14.5),
                textDirection: ltr ? TextDirection.ltr : null),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF9F7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        f('الاسم بالعربي', m.a),
        f('الاسم بالإنجليزي', m.e, ltr: true),
        f('الوظيفة (عربي)', m.r),
        f('الوظيفة (إنجليزي)', m.re, ltr: true),
        Text('رقم الهاتف للتواصل (اختياري — رمز الدولة ثم الرقم)',
            style: T(12.5, w: FontWeight.w800)),
        const SizedBox(height: 5),
        Row(textDirection: TextDirection.ltr, children: [
          SizedBox(
            width: 150,
            child: InputDecorator(
              decoration: const InputDecoration(),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _countryCodes.any((c) => c.$1 == m.cc) ? m.cc : '20',
                  isExpanded: true,
                  style: T(13.5),
                  items: [
                    for (final c in _countryCodes)
                      DropdownMenuItem(
                          value: c.$1,
                          child: Text('${c.$2} ${c.$3} (+${c.$1})',
                              overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => m.cc = v ?? '20'),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: m.n,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.phone,
              style: T(14.5),
              decoration: const InputDecoration(hintText: '1012345678'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GhostButton('حذف', icon: Icons.delete_outline_rounded, color: kBad,
              onTap: () => setState(() => _team.removeAt(i).dispose())),
        ),
      ]),
    );
  }

  // ───────── فيديو الهيرو ─────────
  Widget _videoCard(String video, String poster) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('فيديو خلفية الصفحة الرئيسية', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 190,
            color: const Color(0xFFF3EFEC),
            alignment: Alignment.center,
            child: video.isEmpty
                ? Text('لا يوجد فيديو — الهيرو بخلفيته الحالية', style: T(13, c: kMute))
                : GestureDetector(
                    onTap: () => openUrl(video),
                    child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
                      if (poster.isNotEmpty)
                        netImg(poster, fit: BoxFit.cover, cacheW: 900)
                      else
                        Container(color: const Color(0xFF2B1015)),
                      Container(color: Colors.black26),
                      Center(
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .9),
                              shape: BoxShape.circle),
                          child: const Icon(Icons.play_arrow_rounded, size: 38, color: kRed),
                        ),
                      ),
                    ]),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _uploading
              ? Padding(
                  key: const ValueKey('up'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(children: [
                    const ClipRRect(
                      borderRadius: BorderRadius.all(Radius.circular(99)),
                      child: LinearProgressIndicator(
                          minHeight: 8, color: kRed, backgroundColor: Color(0xFFF0EBE8)),
                    ),
                    const SizedBox(height: 8),
                    Text(_status, style: T(12.5, c: kMute)),
                  ]),
                )
              : const SizedBox.shrink(key: ValueKey('no')),
        ),
        Wrap(spacing: 10, runSpacing: 10, children: [
          GradButton(video.isEmpty ? 'رفع فيديو' : 'تغيير الفيديو',
              icon: Icons.upload_rounded, dense: true, busy: _uploading, onTap: _pickVideo),
          if (video.isNotEmpty)
            GhostButton('حذف الفيديو', icon: Icons.delete_outline_rounded, color: kBad,
                onTap: () async {
              final ok = await confirmDlg(
                  context, 'حذف الفيديو', 'الهيرو هيرجع لخلفيته الحالية.',
                  ok: 'حذف', danger: true);
              if (!ok) return;
              _url.text = '';
              await _save({'v': '', 'p': ''}, ok: 'اتحذف الفيديو');
            }),
        ]),
        if (_status.isNotEmpty && !_uploading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_status, style: T(12.5, c: kBad)),
          ),
        const SizedBox(height: 10),
        Text(
            'الأفضل فيديو قصير (10–20 ثانية) بحجم أقل من 15 ميجا، بدون صوت. بيشتغل تلقائياً ومتكرر ورا نص الهيرو.',
            style: T(12, c: kMute, w: FontWeight.w500, h: 1.7)),
        const SizedBox(height: 12),
        Text('أو الصق رابط فيديو مباشر (mp4)', style: T(13, w: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: _url,
          textDirection: TextDirection.ltr,
          style: T(13),
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          onSubmitted: _saveUrl,
          onTapOutside: (_) => FocusScope.of(context).unfocus(),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GhostButton('حفظ الرابط', icon: Icons.link_rounded,
              onTap: () => _saveUrl(_url.text)),
        ),
      ]),
    );
  }

  void _saveUrl(String raw) {
    final v = raw.trim();
    if (v.isNotEmpty && !v.startsWith('https://')) {
      toast(context, 'الرابط لازم يبدأ بـ https://');
      return;
    }
    _save({'v': v, 'p': ''}, ok: 'تم حفظ الرابط ✓');
  }

  // ───────── كثافة الطبقة البيضاء ─────────
  Widget _overlayCard(String poster) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('كثافة الطبقة البيضاء فوق الفيديو', style: T(17, w: FontWeight.w800)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: Text('كل ما قلّت النسبة، الفيديو بيبان أكتر',
                  style: T(13, c: kMute, w: FontWeight.w500))),
          Text('${_ov.round()}%', style: T(15, c: kRed, w: FontWeight.w800)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 84,
            decoration: BoxDecoration(
              gradient: poster.isEmpty
                  ? const LinearGradient(colors: [Color(0xFF8A0B1F), Color(0xFFD9A441)])
                  : null,
              image: poster.isNotEmpty
                  ? DecorationImage(image: CachedNetworkImageProvider(poster, cacheManager: kImgCache), fit: BoxFit.cover)
                  : null,
            ),
            child: Container(
              alignment: Alignment.center,
              color: Colors.white.withValues(alpha: _ov / 100),
              child: Text('معاينة النص فوق الفيديو',
                  style: T(14.5, w: FontWeight.w800, c: const Color(0xFF1E1E1E))),
            ),
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
              activeTrackColor: kRed, thumbColor: kRed, inactiveTrackColor: kLine),
          child: Slider(
            value: _ov,
            min: 0,
            max: 95,
            divisions: 19,
            onChanged: (v) => setState(() => _ov = v),
            onChangeEnd: (v) => _save({'o': v.round()}, ok: 'تم حفظ الكثافة ✓'),
          ),
        ),
        Text('الافتراضي 60%. لو النص بقى صعب القراءة فوق الفيديو زوّد النسبة.',
            style: T(12, c: kMute, w: FontWeight.w500)),
      ]),
    );
  }
}
