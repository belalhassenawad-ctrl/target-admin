import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';

class OverviewPage extends StatelessWidget {
  final Staff me;
  final CfgStore cfg;
  final StaffStore? store;
  final void Function(String id) onOpenBranch;
  final VoidCallback onOpenAccounts;
  const OverviewPage({
    super.key,
    required this.me,
    required this.cfg,
    required this.store,
    required this.onOpenBranch,
    required this.onOpenAccounts,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([cfg, if (store != null) store!]),
      builder: (context, _) {
        if (!cfg.loaded) {
          return const PageSkeleton();
        }
        if (cfg.error) {
          return const EmptyState(Icons.cloud_off_rounded,
              'تعذر تحميل البيانات — راجع الاتصال وصلاحيات Firestore');
        }
        final mine = branches.where((b) => me.canBranch(b.id)).toList();
        final stats = mine.map((b) {
          final all = cfg.items(b);
          final off = all.where((i) => i.hidden).toList();
          final dl = all.where((i) => i.discount > 0 && !i.hidden).length;
          return (b: b, n: all.length, off: off, dl: dl);
        }).toList();
        final tAv = stats.fold<int>(0, (s, x) => s + x.n - x.off.length);
        final tOff = stats.fold<int>(0, (s, x) => s + x.off.length);
        final tDl = stats.fold<int>(0, (s, x) => s + x.dl);
        final hr = DateTime.now().hour;
        final hid = <(Branch, Item)>[
          for (final s in stats)
            for (final i in s.off) (s.b, i)
        ];
        final reqs = (store?.requests.length ?? 0) + (store?.pwRequests.length ?? 0);

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Reveal(
              child: PageHeader(
                '${hr < 12 ? 'صباح الخير' : 'مساء الخير'}، ${me.name}',
                '${arDate(DateTime.now())} · ${roles[me.role]?.name ?? me.role}',
                lead: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: kLine)),
                  alignment: Alignment.center,
                  child: Text(hr < 12 ? '☀️' : (hr < 18 ? '👋' : '🌙'),
                      style: const TextStyle(fontSize: 26)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (reqs > 0)
              Reveal(
                index: 1,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    onTap: onOpenAccounts,
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      const IconBox(Icons.notifications_active_rounded,
                          fg: kWarn, bg: kWarnBg),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('عندك $reqs طلب في انتظارك',
                              style: T(15, w: FontWeight.w800)),
                          Text('طلبات تفعيل أو إعادة تعيين كلمة مرور',
                              style: T(12.5, c: kMute, w: FontWeight.w500)),
                        ]),
                      ),
                      const Icon(Icons.chevron_left_rounded, color: kMute),
                    ]),
                  ),
                ),
              ),
            Reveal(
              index: 2,
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.75,
                children: [
                  StatTile(Icons.bar_chart_rounded, 'عدد الفروع', mine.length),
                  StatTile(Icons.visibility_outlined, 'أصناف متاحة', tAv,
                      fg: kOk, bg: kOkBg),
                  StatTile(Icons.visibility_off_outlined, 'أصناف موقوفة', tOff,
                      fg: tOff > 0 ? kWarn : kMute,
                      bg: tOff > 0 ? kWarnBg : const Color(0xFFEFEDEA)),
                  StatTile(Icons.local_offer_outlined, 'عروض نشطة', tDl,
                      fg: tDl > 0 ? kRed : kMute,
                      bg: tDl > 0 ? kBadBg : const Color(0xFFEFEDEA)),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('الفروع', style: T(20, w: FontWeight.w800)),
            Text('اضغط على الفرع لإدارة أصنافه',
                style: T(12.5, c: kMute, w: FontWeight.w500)),
            const SizedBox(height: 10),
            if (mine.isEmpty)
              const EmptyState(Icons.storefront_rounded, 'مفيش فروع متاحة لحسابك.'),
            for (var k = 0; k < stats.length; k++)
              Reveal(
                index: 3 + k,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _branchCard(stats[k]),
                ),
              ),
            if (hid.isNotEmpty) ...[
              const SizedBox(height: 10),
              Reveal(index: 4, child: _hiddenCard(hid)),
            ],
          ],
        );
      },
    );
  }

  Widget _branchCard(({Branch b, int n, List<Item> off, int dl}) s) {
    final av = s.n - s.off.length;
    final frac = s.n == 0 ? 0.0 : av / s.n;
    return AppCard(
      top: s.b.color,
      onTap: () => onOpenBranch(s.b.id),
      child: Column(children: [
        Row(children: [
          branchLogo(s.b.id, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.b.name, style: T(17, w: FontWeight.w800)),
              Text(branchTagline[s.b.id] ?? '',
                  style: T(12.5, c: kMute, w: FontWeight.w500)),
            ]),
          ),
          const Icon(Icons.chevron_left_rounded, color: kMute),
        ]),
        const SizedBox(height: 14),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: frac),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: const Color(0xFFEFEDEA),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF22A55B)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Pill('$av متاح من ${s.n}'),
          const SizedBox(width: 8),
          if (s.off.isNotEmpty) Pill('${s.off.length} موقوف', fg: kWarn, bg: kWarnBg),
          if (s.dl > 0) ...[
            const SizedBox(width: 8),
            Pill('${s.dl} عرض', fg: kRed, bg: kBadBg),
          ],
        ]),
      ]),
    );
  }

  Widget _hiddenCard(List<(Branch, Item)> hid) {
    final shown = hid.take(6).toList();
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('أصناف موقوفة', style: T(17, w: FontWeight.w800))),
          Pill('${hid.length}'),
        ]),
        const SizedBox(height: 10),
        for (final h in shown)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onOpenBranch(h.$1.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                branchLogo(h.$1.id, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(h.$2.name,
                      style: T(14.5, w: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                Text(h.$1.name, style: T(12, c: kMute, w: FontWeight.w500)),
              ]),
            ),
          ),
        if (hid.length > shown.length)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('و ${hid.length - shown.length} أصناف أخرى — افتح الفرع لعرضها',
                textAlign: TextAlign.center, style: T(12.5, c: kMute, w: FontWeight.w500)),
          ),
      ]),
    );
  }
}
