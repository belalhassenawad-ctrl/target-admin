import 'package:animations/animations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../site.dart';
import '../theme.dart';
import '../ui.dart';
import '../update.dart';
import 'accounts.dart';
import 'airports.dart';
import 'backup.dart';
import 'bot.dart';
import 'branch.dart';
import 'guardlog.dart';
import 'home_admin.dart';
import 'overview.dart';
import 'ratings.dart';

/// الهيكل الرئيسي: سايد بار عنابي (Drawer) + شريط سفلي + تنقّل بين الأقسام.
class Shell extends StatefulWidget {
  final Staff staff;
  const Shell({super.key, required this.staff});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _key = GlobalKey<ScaffoldState>();
  late final CfgStore cfg = CfgStore();
  StaffStore? staffStore;
  String view = 'ov';
  bool _rev = false;
  int _ni = 0;

  Staff get me => widget.staff;

  @override
  void initState() {
    super.initState();
    if (me.isOwner) staffStore = StaffStore();
  }

  @override
  void dispose() {
    cfg.dispose();
    staffStore?.dispose();
    super.dispose();
  }

  int _order(String v) {
    switch (v) {
      case 'ov':
        return 0;
      case 'acc':
        return 1;
      case 'rt':
        return 2;
      case 'bot':
        return 3;
      case 'log':
        return 4;
      case 'hm':
        return 5;
      case 'gf':
        return 6;
    }
    if (v.startsWith('br:')) {
      final i = mine.indexWhere((b) => 'br:${b.id}' == v);
      return 10 + (i < 0 ? 0 : i);
    }
    return 0;
  }

  void go(String v) {
    if (v == view) {
      if (_key.currentState?.isDrawerOpen ?? false) Navigator.of(context).pop();
      return;
    }
    tap();
    setState(() {
      _rev = _order(v) > _order(view);
      view = v;
    });
    if (_key.currentState?.isDrawerOpen ?? false) Navigator.of(context).pop();
  }

  List<Branch> get mine => branches.where((b) => me.canBranch(b.id)).toList();

  String get title {
    if (view.startsWith('br:')) return branchById(view.substring(3))?.name ?? '';
    switch (view) {
      case 'acc':
        return 'إدارة الحسابات';
      case 'rt':
        return 'التقييمات';
      case 'log':
        return 'سجل الحماية';
      case 'hm':
        return 'الصفحة الرئيسية';
      case 'gf':
        return 'المطارات والدعوات';
      case 'bot':
        return 'بوت تيليجرام';
      default:
        return 'نظرة عامة';
    }
  }

  Widget page() {
    if (view.startsWith('br:')) {
      final b = branchById(view.substring(3));
      if (b != null && me.canBranch(b.id)) {
        return BranchPage(key: ValueKey(view), branch: b, staff: me, cfg: cfg);
      }
    }
    switch (view) {
      case 'acc':
        if (staffStore != null) {
          return AccountsPage(key: const ValueKey('acc'), me: me, store: staffStore!);
        }
        break;
      case 'rt':
        if (me.isOwner) return RatingsPage(key: const ValueKey('rt'));
        break;
      case 'log':
        if (me.isSuper) return GuardLogPage(key: const ValueKey('log'));
        break;
      case 'bot':
        if (me.isOwner) return BotPage(key: const ValueKey('bot'), me: me, cfg: cfg);
        break;
      case 'hm':
        if (me.isOwner) return HomeAdminPage(key: const ValueKey('hm'), cfg: cfg);
        break;
      case 'gf':
        if (me.isOwner) {
          return AirportsPage(key: const ValueKey('gf'), me: me, cfg: cfg);
        }
        break;
    }
    return OverviewPage(
      key: const ValueKey('ov'),
      me: me,
      cfg: cfg,
      store: staffStore,
      onOpenBranch: (id) => go('br:$id'),
      onOpenAccounts: () => go('acc'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBr = view.startsWith('br:');
    return PopScope(
      canPop: view == 'ov',
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_key.currentState?.isDrawerOpen ?? false) {
          Navigator.of(context).pop();
        } else if (view != 'ov') {
          setState(() {
            _rev = false;
            view = 'ov';
          });
        }
      },
      child: Scaffold(
        key: _key,
        drawer: Drawer(
          width: 310,
          backgroundColor: kSide,
          shape: const RoundedRectangleBorder(),
          child: _sidebar(),
        ),
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            _topBar(),
            Expanded(
              child: PageTransitionSwitcher(
                duration: const Duration(milliseconds: 440),
                reverse: _rev,
                transitionBuilder: (child, a, sa) => SharedAxisTransition(
                  animation: a,
                  secondaryAnimation: sa,
                  transitionType: SharedAxisTransitionType.horizontal,
                  fillColor: kBg,
                  child: child,
                ),
                child: page(),
              ),
            ),
          ]),
        ),
        bottomNavigationBar: isBr ? null : _bottomBar(),
      ),
    );
  }

  // ───── الشريط العلوي ─────
  Widget _topBar() {
    final badge = (staffStore?.requests.length ?? 0) + (staffStore?.pwRequests.length ?? 0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Row(children: [
        Pressable(
          onTap: () => _key.currentState?.openDrawer(),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: kSide,
              borderRadius: BorderRadius.circular(15),
              boxShadow: softShadow(.18),
            ),
            child: const Icon(Icons.menu_rounded, color: Colors.white),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .35), end: Offset.zero).animate(a),
                child: c,
              ),
            ),
            layoutBuilder: (cur, prev) => Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [...prev, if (cur != null) cur],
            ),
            child: Text(title,
                key: ValueKey(title),
                style: T(19, w: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ),
        ),
        if (me.isOwner)
          Pressable(
            onTap: () => go('acc'),
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: kLine)),
                child: const Icon(Icons.notifications_none_rounded, color: kInk),
              ),
              if (badge > 0)
                Positioned(
                  top: -4,
                  left: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: kRed, borderRadius: BorderRadius.circular(99)),
                    child: Text('$badge', style: T(11, c: Colors.white, w: FontWeight.w800)),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }

  // ───── الشريط السفلي ─────
  Widget _bottomBar() {
    final items = <(String, IconData, String)>[
      ('ov', Icons.space_dashboard_rounded, 'نظرة عامة'),
      if (me.isOwner) ('acc', Icons.groups_rounded, 'الحسابات'),
      if (me.isOwner) ('rt', Icons.star_rounded, 'التقييمات'),
      if (me.isOwner) ('bot', Icons.smart_toy_rounded, 'البوت'),
    ];
    if (items.length < 2) return const SizedBox.shrink();
    final n = items.length;
    final sel = items.indexWhere((e) => e.$1 == view);
    final x = -1 + 2 * (sel < 0 ? 0 : sel) / (n - 1);
    return Container(
      padding: EdgeInsets.fromLTRB(14, 8, 14, 10 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(color: kBg),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: kSide,
          borderRadius: BorderRadius.circular(22),
          boxShadow: softShadow(.22),
        ),
        child: Stack(children: [
          // المؤشر الأحمر بيتحرك بنعومة تحت الأيقونة المختارة
          Positioned.fill(
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 460),
              curve: Curves.easeOutBack,
              alignment: AlignmentDirectional(x, 0),
              child: AnimatedOpacity(
                opacity: sel < 0 ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: kRedGrad,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                              color: kRed.withValues(alpha: .4),
                              blurRadius: 14,
                              offset: const Offset(0, 4))
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(children: [
            for (final it in items)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => go(it.$1),
                  child: _BarItem(icon: it.$2, label: it.$3, on: view == it.$1),
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  // ───── السايد بار ─────
  Widget _sidebar() {
    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([cfg, if (staffStore != null) staffStore!]),
        builder: (context, _) {
          _ni = 0;
          final off = cfg.botOff;
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                      gradient: kRedGrad, borderRadius: BorderRadius.circular(15)),
                  child: const Icon(Icons.flight_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('لوحة التحكم', style: T(18, w: FontWeight.w800, c: Colors.white)),
                  Text('Control Panel', style: T(11.5, c: Colors.white54, w: FontWeight.w500)),
                ]),
              ]),
            ),
            const Divider(color: Colors.white12, height: 20),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  if (me.isOwner) ...[
                    _sec('الموظفين'),
                    _nav('acc', 'الموظفين', Icons.groups_outlined,
                        count: staffStore?.list.length),
                  ],
                  _sec('الفروع'),
                  for (final b in mine)
                    _nav('br:${b.id}', b.name, null,
                        logo: b.id, count: cfg.items(b).length),
                  _sec('أخرى'),
                  _nav('ov', 'نظرة عامة', Icons.bar_chart_rounded),
                  if (me.isOwner) _nav('hm', 'الصفحة الرئيسية', Icons.home_outlined),
                  if (me.isOwner)
                    _nav('gf', 'المطارات والدعوات', Icons.flight_land_rounded,
                        chip: cfg.gfOn ? 'شغّال' : 'متوقف', chipOk: cfg.gfOn),
                  if (me.isOwner) _nav('rt', 'التقييمات', Icons.star_outline_rounded),
                  if (me.isOwner)
                    _nav('bot', 'إيقاف البوت', Icons.shield_outlined,
                        chip: off ? 'متوقف' : 'شغّال', chipOk: !off),
                  if (me.isSuper) _nav('log', 'سجل الحماية', Icons.shield_moon_outlined),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${me.email} · ${roles[me.role]?.name ?? me.role}',
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.right,
                    style: T(11.5, c: Colors.white54, w: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                _sideBtn('عرض الموقع', Icons.home_outlined, () => openUrl(kSite)),
                if (me.isOwner) ...[
                  const SizedBox(height: 8),
                  _sideBtn('نسخة احتياطية', Icons.storage_rounded, () {
                    Navigator.of(context).pop();
                    showBackupSheet(context, cfg);
                  }),
                ],
                const SizedBox(height: 8),
                const VersionRow(),
                const SizedBox(height: 8),
                Pressable(
                  onTap: () async {
                    final ok = await confirmDlg(
                        context, 'تسجيل الخروج', 'متأكد إنك عايز تخرج من الحساب؟',
                        ok: 'خروج');
                    if (ok) await FirebaseAuth.instance.signOut();
                  },
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.logout_rounded, color: Color(0xFFFF8A9A), size: 20),
                      const SizedBox(width: 8),
                      Text('تسجيل الخروج',
                          style: T(14.5, c: const Color(0xFFFF8A9A), w: FontWeight.w800)),
                    ]),
                  ),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _sideBtn(String label, IconData icon, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(children: [
            Icon(icon, color: Colors.white70, size: 20),
            const SizedBox(width: 10),
            Text(label, style: T(14, c: Colors.white, w: FontWeight.w700)),
          ]),
        ),
      );

  Widget _sec(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
        child: Text(t, style: T(12, c: Colors.white38, w: FontWeight.w700)),
      );

  Widget _nav(String v, String label, IconData? icon,
      {String? logo, int? count, String? chip, bool chipOk = true}) {
    final on = view == v;
    return Reveal(
      index: _ni++,
      from: const Offset(34, 0),
      child: Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Pressable(
        onTap: () => go(v),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            gradient: on ? kRedGrad : null,
            color: on ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            boxShadow: on
                ? [BoxShadow(color: kRed.withValues(alpha: .35), blurRadius: 14, offset: const Offset(0, 5))]
                : null,
          ),
          child: Row(children: [
            if (logo != null)
              branchLogo(logo, size: 34)
            else
              Icon(icon, color: on ? Colors.white : Colors.white70, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: T(14.5, c: on ? Colors.white : Colors.white, w: on ? FontWeight.w800 : FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            if (chip != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    color: chipOk ? kOkBg : kBadBg,
                    borderRadius: BorderRadius.circular(99)),
                child: Text(chip, style: T(11.5, c: chipOk ? kOk : kBad, w: FontWeight.w800)),
              )
            else if (count != null)
              Container(
                constraints: const BoxConstraints(minWidth: 30),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: on ? .22 : .09),
                    borderRadius: BorderRadius.circular(99)),
                child: Text('$count',
                    textAlign: TextAlign.center,
                    style: T(12, c: Colors.white, w: FontWeight.w800)),
              ),
          ]),
        ),
      ),
    ),
    );
  }
}

class _BarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool on;
  const _BarItem({required this.icon, required this.label, required this.on});
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: on ? Colors.white : Colors.white54),
      duration: const Duration(milliseconds: 280),
      builder: (_, c, _) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: on ? 1.16 : 1,
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutBack,
            child: Icon(icon, size: 22, color: c),
          ),
          Text(label, style: T(10.5, w: FontWeight.w700, c: c ?? Colors.white54)),
        ],
      ),
    );
  }
}
