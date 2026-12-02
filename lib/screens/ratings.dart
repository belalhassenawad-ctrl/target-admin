import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';

class RatingsPage extends StatefulWidget {
  const RatingsPage({super.key});
  @override
  State<RatingsPage> createState() => _RatingsPageState();
}

class _RatingsPageState extends State<RatingsPage> {
  String rng = '7';
  int stars = 0;
  String br = '';
  List<Map<String, dynamic>>? rows;
  String err = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  (int, int) _bounds() {
    final d = DateTime.now();
    final s0 = DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
    const D = 86400000;
    switch (rng) {
      case 't':
        return (s0, s0 + D);
      case 'y':
        return (s0 - D, s0);
      case '30':
        return (s0 - 29 * D, s0 + D);
      case 'all':
        return (0, s0 + D);
      default:
        return (s0 - 6 * D, s0 + D);
    }
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      err = '';
    });
    final b = _bounds();
    try {
      final q = await db
          .collection('ratings')
          .where('at', isGreaterThanOrEqualTo: b.$1)
          .where('at', isLessThan: b.$2)
          .orderBy('at', descending: true)
          .limit(500)
          .get();
      rows = q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
    } on FirebaseException catch (e) {
      rows = [];
      err = e.code == 'permission-denied'
          ? 'مفيش صلاحية — ادخل بحساب الأدمن وتأكد من قواعد Firestore.'
          : 'تعذر تحميل التقييمات (${e.code})';
    } catch (_) {
      rows = [];
      err = 'تعذر تحميل التقييمات';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final all = rows ?? [];
    final list = all.where((r) {
      if (stars > 0 && (r['stars'] as num?)?.toInt() != stars) return false;
      if (br.isNotEmpty && !((r['br'] as List?) ?? []).contains(br)) return false;
      return true;
    }).toList();
    final n = list.length;
    final avg = n == 0
        ? 0.0
        : list.fold<double>(0, (s, r) => s + ((r['stars'] as num?) ?? 0).toDouble()) / n;
    final dist = List.generate(
        5, (i) => list.where((r) => (r['stars'] as num?)?.toInt() == 5 - i).length);

    return RefreshIndicator(
      color: kRed,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Reveal(
            child: PageHeader('التقييمات', 'آراء العملاء بعد كل طلب',
                lead: const IconBox(Icons.star_rounded, fg: kWarn, bg: kWarnBg, size: 54)),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 38,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final r in const [
                ['t', 'اليوم'],
                ['y', 'أمس'],
                ['7', '٧ أيام'],
                ['30', '٣٠ يوم'],
                ['all', 'الكل'],
              ])
                _chip(r[1], rng == r[0], () {
                  setState(() => rng = r[0]);
                  _load();
                }),
            ]),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              _chip('كل الفروع', br.isEmpty, () => setState(() => br = '')),
              for (final b in branches)
                _chip(b.name, br == b.id, () => setState(() => br = br == b.id ? '' : b.id)),
            ]),
          ),
          const SizedBox(height: 12),
          if (busy && rows == null)
            const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator(color: kRed)))
          else if (err.isNotEmpty)
            EmptyState(Icons.error_outline_rounded, err)
          else ...[
            AppCard(
              child: Row(children: [
                Column(children: [
                  Text(avg.toStringAsFixed(1), style: T(40, w: FontWeight.w800)),
                  Text('★' * avg.round() + '☆' * (5 - avg.round()),
                      style: const TextStyle(color: Color(0xFFF5A623), fontSize: 16)),
                  Text('$n تقييم', style: T(12, c: kMute, w: FontWeight.w500)),
                ]),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(children: [
                    for (var i = 0; i < 5; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Text('${5 - i}', style: T(12, c: kMute)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: n == 0 ? 0 : dist[i] / n),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, _) => ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: v,
                                  minHeight: 7,
                                  backgroundColor: const Color(0xFFEFEDEA),
                                  valueColor: const AlwaysStoppedAnimation(Color(0xFFF5A623)),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                              width: 26,
                              child: Text('${dist[i]}',
                                  textAlign: TextAlign.end, style: T(12, c: kMute))),
                        ]),
                      ),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                _chip('كل النجوم', stars == 0, () => setState(() => stars = 0)),
                for (var s = 5; s >= 1; s--)
                  _chip('$s ★', stars == s, () => setState(() => stars = stars == s ? 0 : s)),
              ]),
            ),
            const SizedBox(height: 10),
            if (list.isEmpty)
              const EmptyState(Icons.star_border_rounded, 'مفيش تقييمات في الفترة دي'),
            for (var k = 0; k < list.length && k < 100; k++) _row(list[k], k),
          ],
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> r, int k) {
    final st = ((r['stars'] as num?) ?? 0).toInt();
    final at = DateTime.fromMillisecondsSinceEpoch(((r['at'] as num?) ?? 0).toInt());
    final tags = ((r['tags'] as List?) ?? []).map((e) => '$e').toList();
    final text = '${r['text'] ?? ''}'.trim();
    final note = '${r['note'] ?? ''}'.trim();
    final bs = ((r['br'] as List?) ?? []).map((e) => branchById('$e')?.name ?? '$e').join(' / ');
    final col = st >= 4 ? kOk : (st == 3 ? kWarn : kBad);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Reveal(
        index: k,
        child: AppCard(
          top: col,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('★' * st + '☆' * (5 - st),
                  style: const TextStyle(color: Color(0xFFF5A623), fontSize: 17)),
              const Spacer(),
              Text('${arDate(at)} · ${arTime(at)}',
                  style: T(11.5, c: kMute, w: FontWeight.w500)),
            ]),
            if (bs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(bs, style: T(13, w: FontWeight.w800)),
              ),
            if (tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in tags) Pill(t, fg: col, bg: col.withValues(alpha: .1)),
                ]),
              ),
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('“$text”', style: T(14, h: 1.6)),
              ),
            if (note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('ملاحظة الطلب: $note',
                    style: T(12.5, c: kMute, w: FontWeight.w500)),
              ),
            if (((r['total'] as num?) ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('الإجمالي: ${fmtNum(r['total'] as num)} ج.م',
                    style: T(12.5, c: kMute, w: FontWeight.w700)),
              ),
          ]),
        ),
      ),
    );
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
            child: Text(t, style: T(12.5, w: FontWeight.w700, c: on ? Colors.white : kInk)),
          ),
        ),
      );
}
