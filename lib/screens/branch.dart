import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../site.dart';
import '../theme.dart';
import '../ui.dart';

class BranchPage extends StatefulWidget {
  final Branch branch;
  final Staff staff;
  final CfgStore cfg;
  const BranchPage(
      {super.key, required this.branch, required this.staff, required this.cfg});
  @override
  State<BranchPage> createState() => _BranchPageState();
}

class _BranchPageState extends State<BranchPage> {
  int tab = 0;
  bool _rev = false;
  final _tabKeys = List.generate(6, (_) => GlobalKey());
  String q = '';
  String cat = '';
  String state = ''; // '', off, disc

  Branch get b => widget.branch;
  Staff get me => widget.staff;
  bool get canToggle => me.can('toggle', b.id);
  bool get canPrice => me.can('price', b.id);
  bool get canItems => me.can('items', b.id);
  bool get canCats => me.can('cats', b.id);
  bool get canBranch => me.can('branch', b.id);

  Future<void> _run(Future<void> f, {String? ok}) async {
    try {
      await f;
      if (ok != null && mounted) toast(context, ok);
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحفظ — راجع صلاحياتك أو الاتصال');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.cfg,
      builder: (context, _) {
        if (!widget.cfg.loaded) {
          return const PageSkeleton();
        }
        final all = widget.cfg.items(b);
        final off = all.where((i) => i.hidden).length;
        final dl = all.where((i) => i.discount > 0 && !i.hidden).length;

        final tabs = <(String, IconData, bool)>[
          ('الأصناف', Icons.list_rounded, true),
          ('العروض', Icons.local_offer_outlined, true),
          ('الأكثر مبيعًا', Icons.bar_chart_rounded, true),
          ('الأقسام', Icons.grid_view_rounded, true),
          ('إعدادات الفرع', Icons.settings_outlined, canBranch),
        ].where((t) => t.$3).toList();
        if (tab >= tabs.length) tab = 0;

        return Stack(children: [
          ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
            children: [
              Reveal(
                child: Row(children: [
                  branchLogo(b.id, size: 60),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(b.name, style: T(24, w: FontWeight.w800)),
                      Text(
                          (widget.cfg.branchCfg(b.id)['t'] as String?)?.isNotEmpty == true
                              ? widget.cfg.branchCfg(b.id)['t'] as String
                              : (branchTagline[b.id] ?? ''),
                          style: T(13, c: kMute, w: FontWeight.w500)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              Reveal(
                index: 1,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: GhostButton('معاينة الفرع',
                      icon: Icons.visibility_outlined, onTap: () => previewBranch(b.id)),
                ),
              ),
              const SizedBox(height: 14),
              Reveal(
                index: 1,
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.9,
                  children: [
                    StatTile(Icons.grid_view_rounded, 'إجمالي الأصناف', all.length),
                    StatTile(Icons.visibility_outlined, 'متاح الآن', all.length - off,
                        fg: kOk, bg: kOkBg),
                    StatTile(Icons.visibility_off_outlined, 'موقوف مؤقتاً', off,
                        fg: off > 0 ? kWarn : kMute,
                        bg: off > 0 ? kWarnBg : const Color(0xFFEFEDEA)),
                    StatTile(Icons.local_offer_outlined, 'عروض نشطة', dl,
                        fg: dl > 0 ? kRed : kMute,
                        bg: dl > 0 ? kBadBg : const Color(0xFFEFEDEA)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Reveal(index: 2, child: _tabBar(tabs)),
              const SizedBox(height: 14),
              PageTransitionSwitcher(
                duration: const Duration(milliseconds: 380),
                reverse: _rev,
                transitionBuilder: (child, a, sa) => SharedAxisTransition(
                  animation: a,
                  secondaryAnimation: sa,
                  transitionType: SharedAxisTransitionType.horizontal,
                  fillColor: Colors.transparent,
                  child: child,
                ),
                child: KeyedSubtree(
                  key: ValueKey(tabs[tab].$1),
                  child: _tabBody(tabs[tab].$1, all),
                ),
              ),
            ],
          ),
          if (canItems)
            Positioned(
              left: 16,
              bottom: 16,
              child: IgnorePointer(
                ignoring: tabs[tab].$1 != 'الأصناف',
                child: AnimatedScale(
                  scale: tabs[tab].$1 == 'الأصناف' ? 1 : 0,
                  alignment: Alignment.bottomLeft,
                  duration: const Duration(milliseconds: 340),
                  curve: tabs[tab].$1 == 'الأصناف'
                      ? Curves.easeOutBack
                      : Curves.easeInCubic,
                  child: GradButton('صنف جديد',
                      icon: Icons.add_rounded,
                      onTap: () => _editSheet(null, all)),
                ),
              ),
            ),
        ]);
      },
    );
  }

  Widget _tabBar(List<(String, IconData, bool)> tabs) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kLine),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var k = 0; k < tabs.length; k++)
              GestureDetector(
                key: _tabKeys[k],
                onTap: () {
                  tap();
                  if (k == tab) return;
                  setState(() {
                    _rev = k > tab;
                    tab = k;
                  });
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final cx = _tabKeys[k].currentContext;
                    if (cx != null) {
                      Scrollable.ensureVisible(cx,
                          alignment: .5,
                          duration: const Duration(milliseconds: 380),
                          curve: Curves.easeOutCubic);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.only(left: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: tab == k ? kRedGrad : null,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(children: [
                    Icon(tabs[k].$2, size: 18, color: tab == k ? Colors.white : kMute),
                    const SizedBox(width: 7),
                    Text(tabs[k].$1,
                        style: T(13.5,
                            w: FontWeight.w800, c: tab == k ? Colors.white : kMute)),
                  ]),
                ),
              ),
          ]),
        ),
      );

  Widget _tabBody(String name, List<Item> all) {
    switch (name) {
      case 'العروض':
        return _offers(all);
      case 'الأكثر مبيعًا':
        return _best(all);
      case 'الأقسام':
        return _cats(all);
      case 'إعدادات الفرع':
        return _settings();
      default:
        return _items(all);
    }
  }

  // ───────────── الأصناف ─────────────
  Widget _items(List<Item> all) {
    final cats = catsOf(b.id);
    final used = <String>{...all.map((e) => e.cat)};
    final qq = q.trim().toLowerCase();
    final list = all.where((i) {
      if (cat.isNotEmpty && i.cat != cat) return false;
      if (state == 'off' && !i.hidden) return false;
      if (state == 'disc' && i.discount <= 0) return false;
      if (qq.isNotEmpty && !i.name.toLowerCase().contains(qq)) return false;
      return true;
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        onChanged: (v) => setState(() => q = v),
        style: T(15),
        decoration: const InputDecoration(
            hintText: 'ابحث عن صنف…', prefixIcon: Icon(Icons.search_rounded)),
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 40,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          _chip('الكل', cat.isEmpty && state.isEmpty, () => setState(() {
                cat = '';
                state = '';
              })),
          _chip('موقوف', state == 'off',
              () => setState(() => state = state == 'off' ? '' : 'off')),
          _chip('عليه خصم', state == 'disc',
              () => setState(() => state = state == 'disc' ? '' : 'disc')),
          for (final c in cats.where((c) => used.contains(c.code)))
            _chip('${c.emoji} ${c.name}'.trim(), cat == c.code,
                () => setState(() => cat = cat == c.code ? '' : c.code)),
        ]),
      ),
      const SizedBox(height: 10),
      if (list.isEmpty)
        const EmptyState(Icons.search_off_rounded, 'مفيش أصناف مطابقة')
      else
        for (var k = 0; k < list.length; k++)
          Reveal(
            key: ValueKey('${b.id}-${list[k].id}'),
            index: k > 8 ? 8 : k,
            child: _tile(list[k], all),
          ),
    ]);
  }

  Widget _chip(String t, bool on, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(left: 8),
        child: GestureDetector(
          onTap: () {
            tap();
            f();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? kSide : Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? kSide : kLine),
            ),
            child: Text(t,
                style: T(13, w: FontWeight.w700, c: on ? Colors.white : kInk)),
          ),
        ),
      );

  Widget _tile(Item it, List<Item> all) {
    final multi = it.sizes.length > 1;
    final price = multi
        ? '${fmtNum(it.shownPrice(0))} – ${fmtNum(it.shownPrice(it.sizes.length - 1))}'
        : fmtNum(it.shownPrice(0));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedOpacity(
        opacity: it.hidden ? .55 : 1,
        duration: const Duration(milliseconds: 250),
        child: AppCard(
          padding: const EdgeInsets.all(12),
          onTap: (canPrice || canItems) ? () => _editSheet(it, all) : null,
          child: Row(children: [
            itemThumb(it, size: 54),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.name,
                    style: T(14.5, w: FontWeight.w800),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('$price ج.م', style: T(13, c: kMute)),
                  if (it.discount > 0)
                    Pill('خصم ${fmtNum(it.discount)}%', fg: kRed, bg: kBadBg),
                ]),
              ]),
            ),
            if (canToggle)
              Switch(
                value: !it.hidden,
                activeThumbColor: Colors.white,
                activeTrackColor: kOk,
                onChanged: (_) {
                  tap();
                  _run(patchItem(it, {'x': !it.hidden}));
                },
              )
            else
              Pill(it.hidden ? 'موقوف' : 'متاح',
                  fg: it.hidden ? kBad : kOk, bg: it.hidden ? kBadBg : kOkBg),
          ]),
        ),
      ),
    );
  }

  // ───────────── العروض ─────────────
  Widget _offers(List<Item> all) {
    final list = all.where((i) => i.discount > 0).toList()
      ..sort((a, c) => c.discount.compareTo(a.discount));
    if (list.isEmpty) {
      return const EmptyState(Icons.local_offer_outlined,
          'مفيش عروض دلوقتي.\nافتح أي صنف من تبويب «الأصناف» وحدد نسبة خصم.');
    }
    return Column(children: [for (final i in list) _tile(i, all)]);
  }

  // ───────────── الأكثر مبيعًا ─────────────
  Widget _best(List<Item> all) {
    final bc = widget.cfg.branchCfg(b.id);
    final ids = ((bc['bsl'] as List?) ?? []).map((e) => '$e').toList();
    final manual = bc['bs'] == 'm';
    final list = [
      for (final id in ids)
        ...all.where((i) => i.id == id)
    ];
    final tg = ((bc['tg'] as Map?) ?? {}).cast<String, dynamic>();
    final tgIds = ((tg['ids'] as List?) ?? []).map((e) => '$e').toList();
    final focus = [for (final id in tgIds) ...all.where((i) => i.id == id)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('الأكثر مبيعًا', style: T(17, w: FontWeight.w800))),
            Pill(manual ? 'يدوي' : 'تلقائي'),
          ]),
          const SizedBox(height: 8),
          if (list.isEmpty)
            Text('لسه مفيش ترتيب محفوظ للأكثر مبيعًا في الفرع ده.',
                style: T(13.5, c: kMute, w: FontWeight.w500))
          else
            for (var k = 0; k < list.length; k++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        gradient: k < 3 ? kRedGrad : null,
                        color: k < 3 ? null : const Color(0xFFEFEDEA),
                        borderRadius: BorderRadius.circular(10)),
                    child: Text('${k + 1}',
                        style: T(13, c: k < 3 ? Colors.white : kMute, w: FontWeight.w800)),
                  ),
                  const SizedBox(width: 10),
                  itemThumb(list[k], size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(list[k].name,
                          style: T(14, w: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis)),
                ]),
              ),
        ]),
      ),
      if (tg.isNotEmpty) ...[
        const SizedBox(height: 12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('🎯 التارجت اليومي', style: T(17, w: FontWeight.w800)),
            const SizedBox(height: 8),
            if ('${tg['amt'] ?? ''}'.isNotEmpty)
              Text('${tg['amt']} ج.م', style: T(22, w: FontWeight.w800, c: kRed)),
            if ('${tg['note'] ?? ''}'.isNotEmpty)
              Text('${tg['note']}', style: T(13.5, c: kMute, w: FontWeight.w500)),
            if (focus.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final f in focus) Pill(f.name, fg: kRed, bg: kBadBg),
              ]),
            ],
          ]),
        ),
      ],
    ]);
  }

  // ───────────── الأقسام ─────────────
  Widget _cats(List<Item> all) {
    final cats = catsOf(b.id);
    final rows = [
      for (final c in cats)
        (c: c, items: all.where((i) => i.cat == c.code).toList())
    ].where((r) => r.items.isNotEmpty).toList();
    if (rows.isEmpty) return const EmptyState(Icons.grid_view_rounded, 'مفيش أقسام');
    return Column(children: [
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Builder(builder: (_) {
            final off = r.items.where((i) => i.hidden).length;
            final allOff = off == r.items.length;
            return AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: const Color(0xFFF3EFEC),
                      borderRadius: BorderRadius.circular(14)),
                  child: Text(r.c.emoji, style: const TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.c.name, style: T(15.5, w: FontWeight.w800)),
                    Text(
                        '${r.items.length} صنف${off > 0 ? ' · $off موقوف' : ''}',
                        style: T(12.5, c: off > 0 ? kWarn : kMute, w: FontWeight.w500)),
                  ]),
                ),
                if (canToggle)
                  Switch(
                    value: !allOff,
                    activeThumbColor: Colors.white,
                    activeTrackColor: kOk,
                    onChanged: (v) async {
                      tap();
                      final ok = await confirmDlg(
                          context,
                          v ? 'تشغيل القسم' : 'إيقاف القسم',
                          v
                              ? 'هيتشغّل كل أصناف «${r.c.name}» (${r.items.length}).'
                              : 'هيتوقف كل أصناف «${r.c.name}» (${r.items.length}) مؤقتًا.',
                          ok: v ? 'تشغيل' : 'إيقاف',
                          danger: !v);
                      if (ok) _run(bulkHidden(r.items, !v), ok: 'تم ✓');
                    },
                  ),
              ]),
            );
          }),
        ),
    ]);
  }

  // ───────────── إعدادات الفرع ─────────────
  Widget _settings() => _BranchSettings(
      key: ValueKey('set-${b.id}'), branch: b, cfg: widget.cfg, run: _run);

  // ───────────── شيت تعديل/إضافة صنف ─────────────
  Future<void> _editSheet(Item? it, List<Item> all) async {
    final res = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
          duration: Duration(milliseconds: 420),
          reverseDuration: Duration(milliseconds: 260),
          curve: Curves.easeOutQuart,
          reverseCurve: Curves.easeInCubic),
            isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: EditSheet(
            item: it,
            branch: b,
            canPrice: canPrice,
            canItems: canItems,
            canToggle: canToggle),
      ),
    );
    if (res != null && mounted) toast(context, res);
  }
}

class _BranchSettings extends StatefulWidget {
  final Branch branch;
  final CfgStore cfg;
  final Future<void> Function(Future<void>, {String? ok}) run;
  const _BranchSettings(
      {super.key, required this.branch, required this.cfg, required this.run});
  @override
  State<_BranchSettings> createState() => _BranchSettingsState();
}

class _BranchSettingsState extends State<_BranchSettings> {
  late final TextEditingController t, te, s, amt, note;

  @override
  void initState() {
    super.initState();
    final bc = widget.cfg.branchCfg(widget.branch.id);
    final tg = ((bc['tg'] as Map?) ?? {}).cast<String, dynamic>();
    t = TextEditingController(
        text: (bc['t'] as String?) ?? branchTagline[widget.branch.id] ?? '');
    te = TextEditingController(text: (bc['te'] as String?) ?? '');
    s = TextEditingController(text: '${bc['s'] ?? widget.branch.step}');
    amt = TextEditingController(text: '${tg['amt'] ?? ''}');
    note = TextEditingController(text: '${tg['note'] ?? ''}');
  }

  @override
  void dispose() {
    for (final c in [t, te, s, amt, note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.branch.id;
    final bc = widget.cfg.branchCfg(id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('هوية الفرع', style: T(17, w: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(children: [
            branchLogo(id, size: 76),
            const SizedBox(width: 14),
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                GhostButton('تغيير اللوجو',
                    icon: Icons.upload_rounded,
                    onTap: _busy ? null : () => _upload('lg', 600, 'اللوجو')),
                if (((bc['lg'] as String?) ?? '').isNotEmpty)
                  GhostButton('استرجاع الأصلي',
                      icon: Icons.restore_rounded,
                      onTap: () => _reset('lg', 'اللوجو')),
              ]),
            ),
          ]),
          const SizedBox(height: 18),
          Text('صورة الغلاف', style: T(15, w: FontWeight.w800)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 150,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: KeyedSubtree(key: ValueKey('${bc['cv']}'), child: _cover(id, bc)),
                ),
                if (_busy)
                  Container(
                    color: Colors.black38,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(color: Colors.white),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            GhostButton('رفع صورة الغلاف',
                icon: Icons.upload_rounded,
                onTap: _busy ? null : () => _upload('cv', 1400, 'الغلاف')),
            if (((bc['cv'] as String?) ?? '').isNotEmpty)
              GhostButton('حذف / استرجاع الأصلي',
                  icon: Icons.delete_outline_rounded,
                  color: kBad,
                  onTap: () => _reset('cv', 'الغلاف')),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('بيانات الفرع', style: T(17, w: FontWeight.w800)),
          const SizedBox(height: 12),
          _f('الوصف تحت اسم الفرع', t, null),
          _f('الوصف بالإنجليزي (اختياري)', te, null, ltr: true),
          _f('زيادة سعر كل حجم أكبر (ج.م)', s, 'لو للصنف أحجام ومحددتش سعر لكل حجم، يزيد السعر بهذا المبلغ.',
              num: true),
          const SizedBox(height: 4),
          GradButton('حفظ بيانات الفرع', icon: Icons.check_rounded, onTap: () {
            final step = (num.tryParse(s.text.trim()) ?? 0).round().clamp(0, 100000);
            widget.run(
                patchBranch(id, {'t': t.text.trim(), 'te': te.text.trim(), 's': step}),
                ok: 'تم الحفظ ✓');
          }),
        ]),
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('🎯 التارجت اليومي', style: T(17, w: FontWeight.w800)),
          const SizedBox(height: 12),
          _f('التارجت اليومي (ج.م)', amt, 'رقم تفكّر فيه للفرع النهاردة (للمتابعة بس).', num: true),
          _f('ملاحظة / تركيز اليوم', note, 'مثال: ركّزوا على القهوة المثلجة والحلو.'),
          GradButton('حفظ التارجت', icon: Icons.check_rounded, onTap: () {
            final a = (num.tryParse(amt.text.trim()) ?? 0).round();
            widget.run(
                patchBranch(id, {
                  'tg': {
                    'amt': a == 0 ? '' : a,
                    'note': note.text.trim(),
                    'ts': DateTime.now().millisecondsSinceEpoch,
                  }
                }),
                ok: 'تم حفظ التارجت ✓');
          }),
        ]),
      ),
      Builder(builder: (context) {
        final del = deletedKeys(widget.cfg.cfg, id);
        return AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: del.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: AppCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('أصناف محذوفة', style: T(17, w: FontWeight.w800)),
                          const SizedBox(height: 12),
                          GhostButton('استرجاع ${del.length} صنف محذوف',
                              icon: Icons.restore_rounded, onTap: () async {
                            final ok = await confirmDlg(context, 'استرجاع المحذوف',
                                'هيرجّع ${del.length} صنف اتحذفوا من الفرع ده.',
                                ok: 'استرجاع');
                            if (!ok) return;
                            widget.run(restoreDeleted(del), ok: 'تم استرجاع ${del.length} صنف ✓');
                          }),
                        ]),
                  ),
                ),
        );
      }),
    ]);
  }

  bool _busy = false;

  Widget _cover(String id, Map<String, dynamic> bc) {
    final cv = bc['cv'];
    final fallback = Image.asset('assets/covers/$id.webp',
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
              color: const Color(0xFFF3EFEC),
              alignment: Alignment.center,
              child: Text('لا توجد صورة غلاف', style: T(13, c: kMute)),
            ));
    if (cv is String && cv.startsWith('http')) {
      return netImg(cv, fit: BoxFit.cover, cacheW: 900, fallback: fallback);
    }
    return fallback;
  }

  Future<void> _upload(String field, int w, String label) async {
    final f = await pickImage();
    if (f == null) return;
    setState(() => _busy = true);
    try {
      final url = await uploadImage(f, w: w);
      await patchBranch(widget.branch.id, {field: url});
      if (mounted) toast(context, 'تم تحديث $label ✓');
    } catch (e) {
      if (mounted) {
        toast(context, e.toString().replaceFirst('Exception: ', ''));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset(String field, String label) async {
    final ok = await confirmDlg(context, 'استرجاع الأصلي',
        'هيرجع $label للصورة الأصلية.',
        ok: 'استرجاع');
    if (!ok) return;
    widget.run(patchBranch(widget.branch.id, {field: ''}), ok: 'اتسترجع الأصلي ✓');
  }

  Widget _f(String label, TextEditingController c, String? hint,
      {bool num = false, bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T(13, w: FontWeight.w800)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          style: T(15),
          textDirection: ltr ? TextDirection.ltr : null,
          keyboardType: num ? TextInputType.number : TextInputType.text,
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(hint, style: T(11.5, c: kMute, w: FontWeight.w500)),
          ),
      ]),
    );
  }
}

// ───────────────────────── شيت التعديل ─────────────────────────

// ───────────── محرر الصنف (نفس حقول الموقع) ─────────────

const List<String> _kStdSizes = ['8oz', '12oz', '16oz', '20oz'];

num _zRank(String n) {
  if (RegExp(r'\d').hasMatch(n)) {
    final f = double.tryParse(n.replaceAll(RegExp(r'[^0-9.]'), ''));
    if (f != null) return f;
  }
  const m = {'XS': .5, 'S': 1, 'M': 2, 'L': 3, 'XL': 4};
  return m[n.trim().toUpperCase()] ?? 999;
}

class _Sz {
  final String name;
  final TextEditingController c;
  _Sz(this.name, String price) : c = TextEditingController(text: price);
}

class EditSheet extends StatefulWidget {
  final Item? item; // null = صنف جديد
  final Branch branch;
  final bool canPrice, canItems, canToggle;
  const EditSheet(
      {super.key,
      required this.item,
      required this.branch,
      required this.canPrice,
      required this.canItems,
      this.canToggle = true});
  @override
  State<EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<EditSheet> {
  late final TextEditingController _name, _nameEn, _ingAr, _ingEn, _emoji, _d, _p, _extra;
  final List<_Sz> _sz = [];
  late String _cat;
  late String _img;
  late Map<String, String> _zim;
  String _imgKey = ''; // '' = الصورة الأساسية، غير كده = اسم الحجم
  bool _avail = true, _new = false, _prio = false, _noSug = false;
  final Set<String> _others = {};
  bool _busy = false, _upl = false;
  String? _err;

  bool get isNew => widget.item == null;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it?.name ?? '');
    _nameEn = TextEditingController(text: it?.nameEn ?? '');
    _ingAr = TextEditingController(text: it?.ingAr ?? '');
    _ingEn = TextEditingController(text: it?.ingEn ?? '');
    _emoji = TextEditingController(text: it?.emoji ?? '');
    _d = TextEditingController(
        text: (it != null && it.discount > 0) ? fmtNum(it.discount) : '');
    _p = TextEditingController(text: it == null ? '' : fmtNum(it.rawPrice(0)));
    _extra = TextEditingController();
    if (it != null &&
        (it.sizes.length > 1 || (it.sizes.length == 1 && it.sizes[0].isNotEmpty))) {
      for (var i = 0; i < it.sizes.length; i++) {
        _sz.add(_Sz(it.sizes[i], fmtNum(it.rawPrice(i))));
      }
    }
    final cats = catsOf(widget.branch.id);
    _cat = it?.cat ?? (cats.isNotEmpty ? cats.first.code : '');
    _img = it?.img0 ?? '';
    _zim = {...?it?.zim};
    _avail = it == null ? true : !it.hidden;
    _new = it?.isNew ?? false;
    _prio = it?.prio ?? false;
    _noSug = it?.noSuggest ?? false;
  }

  @override
  void dispose() {
    for (final c in [_name, _nameEn, _ingAr, _ingEn, _emoji, _d, _p, _extra]) {
      c.dispose();
    }
    for (final s in _sz) {
      s.c.dispose();
    }
    super.dispose();
  }

  String get _curImg => _imgKey.isEmpty ? _img : (_zim[_imgKey] ?? '');

  Future<void> _pickImg() async {
    final f = await pickImage();
    if (f == null) return;
    setState(() {
      _upl = true;
      _err = null;
    });
    try {
      final url = await uploadImage(f, w: 900);
      if (!mounted) return;
      setState(() {
        if (_imgKey.isEmpty) {
          _img = url;
        } else {
          _zim[_imgKey] = url;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _err = e.toString().replaceFirst('Exception: ', ''));
    }
    if (mounted) setState(() => _upl = false);
  }

  void _delImg() => setState(() {
        if (_imgKey.isEmpty) {
          _img = '';
        } else {
          _zim.remove(_imgKey);
        }
      });

  void _toggleSize(String n) {
    setState(() {
      final i = _sz.indexWhere((s) => s.name == n);
      if (i >= 0) {
        _sz.removeAt(i);
        _zim.remove(n);
        if (_imgKey == n) _imgKey = '';
      } else {
        _sz.add(_Sz(n, ''));
        _sz.sort((a, b) => _zRank(a.name).compareTo(_zRank(b.name)));
      }
    });
  }

  void _addExtra() {
    final n = _extra.text.trim();
    if (n.isEmpty) return;
    if (!_sz.any((s) => s.name == n)) _toggleSize(n);
    _extra.clear();
  }

  Map<String, String> _zimOut(Iterable<String> orig, Iterable<String> sizeNames) {
    final out = <String, String>{for (final k in orig) k: ''};
    _zim.forEach((k, v) {
      if (v.isNotEmpty && sizeNames.contains(k)) out[k] = v;
    });
    return out;
  }

  Future<void> _save() async {
    final it = widget.item;
    final editItems = widget.canItems || isNew;
    final editPrice = widget.canPrice || isNew;
    final name = _name.text.trim();
    if (editItems && name.isEmpty) {
      setState(() => _err = 'اكتب اسم الصنف');
      return;
    }
    num? single;
    final zp = <num>[];
    if (editPrice) {
      if (_sz.isNotEmpty) {
        for (final s in _sz) {
          final n = num.tryParse(s.c.text.trim());
          if (n == null || n < 0) {
            setState(() => _err = 'اكتب سعر ${s.name}');
            return;
          }
          zp.add(n);
        }
      } else {
        single = num.tryParse(_p.text.trim());
        if (single == null || single < 0) {
          setState(() => _err = 'اكتب سعر صحيح');
          return;
        }
      }
    }
    final d = _d.text.trim().isEmpty ? 0 : num.tryParse(_d.text.trim());
    if (d == null || d < 0 || d > 90) {
      setState(() => _err = 'الخصم لازم يكون من 0 إلى 90');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final names = _sz.map((s) => s.name).toList();
    Map<String, dynamic> common(Iterable<String> origZim) {
      final m = <String, dynamic>{};
      if (editItems) {
        m['n'] = name;
        m[kKeyNameEn] = _nameEn.text.trim();
        m['e'] = _emoji.text.trim();
        m['i'] = _img;
        m['zim'] = _zimOut(origZim, names);
        m[kKeyIngAr] = _ingAr.text.trim();
        m[kKeyIngEn] = _ingEn.text.trim();
        m['w'] = _new;
        m['r'] = _prio;
        m['nx'] = _noSug;
      }
      if (editPrice) {
        m['d'] = d;
        if (_sz.isNotEmpty) {
          m['z'] = [for (var i = 0; i < _sz.length; i++) '${_sz[i].name}=${fmtNum(zp[i])}']
              .join(',');
          m['p'] = zp.first;
        } else {
          m['z'] = '';
          m['p'] = single;
        }
      }
      if (widget.canToggle || isNew) m['x'] = !_avail;
      return m;
    }

    try {
      final ts = DateTime.now().millisecondsSinceEpoch;
      if (isNew) {
        await addCustomItem(widget.branch.id,
            {...common(const []), 'id': '${widget.branch.id}~$ts', 'c': _cat});
      } else {
        await patchItem(it!, {...common(it.zim.keys), if (editItems) 'c': _cat});
      }
      var n = 0;
      if (editItems && editPrice) {
        for (final id in _others) {
          final br = branchById(id);
          if (br == null) continue;
          final list = gCfg?.items(br) ?? const <Item>[];
          Item? hit;
          for (final x in list) {
            if (x.name.trim().toLowerCase() == name.toLowerCase()) {
              hit = x;
              break;
            }
          }
          final cats = catsOf(id);
          final cat = cats.any((c) => c.code == _cat)
              ? _cat
              : (cats.isNotEmpty ? cats.first.code : _cat);
          if (hit != null) {
            await patchItem(hit, {...common(hit.zim.keys), 'c': cat});
          } else {
            await addCustomItem(id, {...common(const []), 'id': '$id~$ts', 'c': cat});
          }
          n++;
        }
      }
      if (mounted) {
        Navigator.pop(
            context,
            isNew
                ? 'تمت إضافة الصنف ✓'
                : (n > 0 ? 'تم الحفظ وتطبيقه على $n فرع ✓' : 'تم الحفظ ✓'));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = 'تعذر الحفظ — راجع صلاحياتك أو الاتصال';
        });
      }
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDlg(context, 'حذف الصنف',
        'هيتحذف «${widget.item!.name}» من المنيو. متأكد؟',
        ok: 'حذف', danger: true);
    if (!ok) return;
    try {
      await deleteItem(widget.item!);
      if (mounted) Navigator.pop(context, 'تم حذف الصنف');
    } catch (_) {
      if (mounted) setState(() => _err = 'تعذر الحذف');
    }
  }

  // ───── عناصر مساعدة ─────
  Widget _sec(String t, [String? sub]) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: T(16, w: FontWeight.w800)),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(sub, style: T(12, c: kMute, w: FontWeight.w500, h: 1.5)),
            ),
        ]),
      );

  Widget _tf(TextEditingController c, String label,
          {String? hint, String? helper, int lines = 1, bool ltr = false, bool numeric = false, String? suffix, ValueChanged<String>? onChanged}) =>
      TextField(
        controller: c,
        style: T(15),
        minLines: lines,
        maxLines: lines,
        textDirection: ltr ? TextDirection.ltr : null,
        onChanged: onChanged,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : (lines > 1 ? TextInputType.multiline : TextInputType.text),
        decoration: InputDecoration(
            labelText: label, hintText: hint, helperText: helper, suffixText: suffix),
      );

  Widget _pill(String t, bool on, VoidCallback f, {IconData? icon, Color? color}) {
    final col = color ?? kRed;
    return GestureDetector(
      onTap: () {
        tap();
        f();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: on ? col : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: on ? col : kLine),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: on ? Colors.white : kMute),
            const SizedBox(width: 5),
          ],
          Text(t, style: T(13, w: FontWeight.w700, c: on ? Colors.white : kInk)),
        ]),
      ),
    );
  }

  Widget _imageSection() {
    final u = _curImg;
    final keys = <String>['', ..._sz.map((s) => s.name)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sec(_sz.isEmpty ? 'صورة الصنف' : 'صورة كل حجم',
          _sz.isEmpty
              ? 'يفضّل صورة مربعة وواضحة، بتتضغط وتتحسّن تلقائياً قبل الرفع.'
              : 'اختر الحجم وارفع صورته. الحجم اللي مفيهوش صورة بيستخدم الصورة «الأساسية».'),
      if (_sz.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in keys)
              _pill(k.isEmpty ? 'الأساسية' : k, _imgKey == k, () => setState(() => _imgKey = k),
                  icon: (k.isEmpty ? _img : (_zim[k] ?? '')).isNotEmpty
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined),
          ]),
        ),
      Container(
        height: 180,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFF3EFEC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kLine),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: _upl
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2.6, color: kRed))
              : (u.isEmpty
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.image_outlined, size: 38, color: kMute),
                      const SizedBox(height: 6),
                      Text(_imgKey.isEmpty ? 'مفيش صورة' : 'هتستخدم الصورة الأساسية',
                          style: T(13, c: kMute)),
                    ]))
                  : anyImage(u, fit: BoxFit.contain, width: double.infinity, height: 180, cacheW: 900)),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
            child: GhostButton(u.isEmpty ? 'رفع صورة' : 'تغيير الصورة',
                icon: Icons.upload_rounded, onTap: _upl ? null : _pickImg)),
        if (u.isNotEmpty) ...[
          const SizedBox(width: 8),
          GhostButton('حذف', icon: Icons.delete_outline_rounded, color: kBad, onTap: _delImg),
        ],
      ]),
    ]);
  }

  Widget _sizesSection() {
    final names = <String>[..._kStdSizes, ..._sz.map((s) => s.name).where((n) => !_kStdSizes.contains(n))];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sec('نوع الكوب والسعر',
          'اختر نوع الكوب (8 / 12 / 16 / 20) ثم اكتب سعره. لو الصنف بحجم واحد سيب الأحجام فاضية.'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in names) _pill(n, _sz.any((s) => s.name == n), () => _toggleSize(n)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
            child: TextField(
          controller: _extra,
          style: T(15),
          textDirection: TextDirection.ltr,
          onSubmitted: (_) => _addExtra(),
          decoration: const InputDecoration(hintText: 'حجم آخر: L أو 24oz'),
        )),
        const SizedBox(width: 8),
        GhostButton('إضافة', icon: Icons.add_rounded, onTap: _addExtra),
      ]),
      const SizedBox(height: 10),
      if (_sz.isEmpty)
        _tf(_p, 'السعر', numeric: true, suffix: 'ج.م')
      else
        for (final s in _sz)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Container(
                width: 74,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: const Color(0xFFF3EFEC), borderRadius: BorderRadius.circular(14)),
                child: Text(s.name, style: T(14, w: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              Expanded(child: _tf(s.c, 'السعر', numeric: true, suffix: 'ج.م')),
              IconButton(
                  onPressed: () => _toggleSize(s.name),
                  icon: const Icon(Icons.close_rounded, color: kMute)),
            ]),
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final cats = catsOf(widget.branch.id);
    final editItems = widget.canItems || isNew;
    final editPrice = widget.canPrice || isNew;
    final mq = MediaQuery.of(context);
    final h = (mq.size.height * .9 - mq.viewInsets.bottom).clamp(340.0, mq.size.height).toDouble();
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SizedBox(
        height: h,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 6),
            child: Row(children: [
              Expanded(
                  child: Text(isNew ? 'صنف جديد' : 'تعديل الصنف',
                      style: T(20, w: FontWeight.w800))),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: kMute)),
            ]),
          ),
          const Divider(height: 1, color: kLine),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (editItems) _imageSection(),
                if (editItems) ...[
                  _sec('بيانات الصنف'),
                  _tf(_name, 'اسم الصنف'),
                  const SizedBox(height: 12),
                  _tf(_nameEn, 'الاسم بالإنجليزي (اختياري)',
                      hint: 'English name',
                      ltr: true,
                      helper: 'يظهر للعميل لما يختار النسخة الإنجليزية. لو فاضي يظهر الاسم العادي.'),
                  const SizedBox(height: 12),
                  _tf(_ingAr, 'المكونات (اختياري)',
                      hint: 'مثال: لبن، إسبريسو، كراميل',
                      lines: 2,
                      helper: 'اكتبها مفصولة بفاصلة. لو سبتها فاضية مش هتظهر للعميل.'),
                  const SizedBox(height: 12),
                  _tf(_ingEn, 'المكونات بالإنجليزي (اختياري)',
                      hint: 'e.g. Milk, espresso, caramel',
                      lines: 2,
                      ltr: true,
                      helper: 'تظهر في النسخة الإنجليزية. لو فاضية يظهر العربي.'),
                  _sec('القسم'),
                  SizedBox(
                    height: 42,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (final c in cats)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _pill('${c.emoji} ${c.name}'.trim(), _cat == c.code,
                              () => setState(() => _cat = c.code), color: kSide),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  _tf(_emoji, 'إيموجي بديل', hint: '🍽️', helper: 'يظهر لو مفيش صورة'),
                ],
                if (editPrice) ...[
                  const SizedBox(height: 12),
                  _tf(_d, 'خصم %', numeric: true, helper: 'اتركه فاضي لو مفيش خصم'),
                  _sizesSection(),
                ],
                if (editItems || widget.canToggle) ...[
                  _sec('الظهور والاقتراحات'),
                  if (widget.canToggle || isNew)
                    SwitchTile('متاح للطلب', 'لو أوقفته يظهر للعميل «غير متاح حالياً»', _avail,
                        (v) => setState(() => _avail = v)),
                  if (editItems) ...[
                    SwitchTile('شارة «جديد»', 'تظهر بجانب اسم الصنف', _new,
                        (v) => setState(() => _new = v)),
                    SwitchTile('أولوية في الاقتراحات ⭐', 'يُقترح على العميل أكتر', _prio,
                        (v) => setState(() => _prio = v)),
                    SwitchTile('عدم الاقتراح', 'لا يظهر ضمن «يكمّل طلبك»', _noSug,
                        (v) => setState(() => _noSug = v)),
                  ],
                ],
                if (editItems && editPrice && branches.length > 1) ...[
                  _sec('تطبيق على فروع أخرى',
                      'اختر الفروع: لو الصنف موجود بنفس الاسم يتحدّث الاسم والسعر والخصم والأحجام والصورة، ولو مش موجود يتضاف منه نسخة.'),
                  for (final b in branches.where((b) => b.id != widget.branch.id))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GestureDetector(
                        onTap: () {
                          tap();
                          setState(() =>
                              _others.contains(b.id) ? _others.remove(b.id) : _others.add(b.id));
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _others.contains(b.id) ? kBadBg : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: _others.contains(b.id) ? kRed : kLine,
                                width: _others.contains(b.id) ? 1.6 : 1),
                          ),
                          child: Row(children: [
                            branchLogo(b.id, size: 36),
                            const SizedBox(width: 10),
                            Expanded(child: Text(b.name, style: T(14, w: FontWeight.w800))),
                            Icon(
                                _others.contains(b.id)
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                color: _others.contains(b.id) ? kRed : kMute),
                          ]),
                        ),
                      ),
                    ),
                ],
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  child: _err == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: kBadBg, borderRadius: BorderRadius.circular(12)),
                            child: Text(_err!, style: T(13, c: kBad)),
                          ),
                        ),
                ),
              ]),
            ),
          ),
          const Divider(height: 1, color: kLine),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + (mq.viewInsets.bottom > 0 ? 0 : mq.padding.bottom)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                    child: GradButton('حفظ', icon: Icons.check_rounded, busy: _busy, onTap: _save)),
                const SizedBox(width: 10),
                GhostButton('إلغاء', onTap: () => Navigator.pop(context)),
              ]),
              if (!isNew && widget.canItems)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline_rounded, color: kBad),
                    label: Text('حذف الصنف', style: T(14, c: kBad, w: FontWeight.w800)),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
