import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';

const Map<String, String> _layers = {
  'shield': 'الكاباتشا (Shield)',
  'turnstile': 'Turnstile',
  'risk': 'فحص المخاطرة',
  'rate': 'حدود الطلبات',
  'auth': 'الحساب',
  'geo': 'الموقع',
  'config': 'إعدادات السيرفر',
};

class GuardLogPage extends StatefulWidget {
  const GuardLogPage({super.key});
  @override
  State<GuardLogPage> createState() => _GuardLogPageState();
}

class _GuardLogPageState extends State<GuardLogPage> {
  List<Map<String, dynamic>>? rows;
  String err = '';
  String res = ''; // '', pass, block

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => err = '');
    try {
      final q = await db
          .collection('guardlog')
          .orderBy('ts', descending: true)
          .limit(300)
          .get();
      rows = q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
    } on FirebaseException catch (e) {
      rows = [];
      err = e.code == 'permission-denied'
          ? 'مفيش صلاحية — لازم تدخل بالحساب الرئيسي وتتأكد من قواعد Firestore.'
          : 'تعذر تحميل السجل (${e.code})';
    } catch (_) {
      rows = [];
      err = 'تعذر تحميل السجل';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final all = rows;
    if (all == null) return const PageSkeleton();
    final list = all.where((r) {
      final ok = r['res'] == 'pass';
      if (res == 'pass') return ok;
      if (res == 'block') return !ok;
      return true;
    }).toList();
    final pass = all.where((r) => r['res'] == 'pass').length;
    return RefreshIndicator(
      color: kRed,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Reveal(
            child: PageHeader('سجل الحماية', 'كل محاولة دخول للموقع ونتيجة فحصها',
                lead: const IconBox(Icons.shield_rounded, fg: kOk, bg: kOkBg, size: 54)),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _mini('مقبول', pass, kOk, kOkBg, 'pass')),
            const SizedBox(width: 10),
            Expanded(child: _mini('مرفوض', all.length - pass, kBad, kBadBg, 'block')),
          ]),
          const SizedBox(height: 12),
          if (err.isNotEmpty)
            EmptyState(Icons.error_outline_rounded, err)
          else if (list.isEmpty)
            const EmptyState(Icons.shield_outlined, 'السجل فاضي')
          else
            for (var k = 0; k < list.length; k++) _row(list[k], k),
        ],
      ),
    );
  }

  Widget _mini(String t, int n, Color fg, Color bg, String key) => GestureDetector(
        onTap: () {
          tap();
          setState(() => res = res == key ? '' : key);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: res == key ? fg : Colors.transparent, width: 1.6),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CountUp(n, style: T(26, c: fg, w: FontWeight.w800)),
            Text(t, style: T(12.5, c: fg, w: FontWeight.w700)),
          ]),
        ),
      );

  Widget _row(Map<String, dynamic> r, int k) {
    final ok = r['res'] == 'pass';
    final sh = r['sh'] is num ? (r['sh'] as num).toDouble() : null;
    final scol = sh == null
        ? kMute
        : (sh < .3 ? kBad : (sh < .7 ? kWarn : kOk));
    final ts = DateTime.fromMillisecondsSinceEpoch(((r['ts'] as num?) ?? 0).toInt());
    final dev = [r['os'], r['br'], r['mob'] == true ? 'موبايل' : 'كمبيوتر']
        .where((e) => e != null && '$e'.isNotEmpty)
        .join(' · ');
    final f = ((r['f'] as Map?) ?? {}).entries.map((e) => '${e.key}=${e.value}').join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Reveal(
        index: k,
        child: AppCard(
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(ok ? '✅ مقبول' : '⛔ مرفوض',
                    style: T(14, w: FontWeight.w800, c: ok ? kOk : kBad)),
                if (!ok) Pill(_layers['${r['layer']}'] ?? '${r['layer'] ?? '—'}', fg: kBad, bg: kBadBg),
                Pill('كاباتشا ${sh == null ? '—' : sh.toStringAsFixed(2)}',
                    fg: scol, bg: scol.withValues(alpha: .1)),
              ]),
              subtitle: Text('${arDate(ts)} · ${arTime(ts)}',
                  style: T(11.5, c: kMute, w: FontWeight.w500)),
              children: [
                if (dev.isNotEmpty) _kv('الجهاز', dev),
                if ('${r['cc'] ?? ''}'.isNotEmpty)
                  _kv('الدولة', '${r['cc']}${r['org'] != null ? ' · ${r['org']}' : ''}'),
                if (f.isNotEmpty) _kv('تفاصيل', f),
                if ('${r['why'] ?? ''}'.isNotEmpty) _kv('السبب', '${r['why']}'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$k: ', style: T(13, w: FontWeight.w800)),
          TextSpan(text: v, style: T(13, c: kMute, w: FontWeight.w500)),
        ])),
      );
}
