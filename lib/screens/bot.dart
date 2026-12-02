import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';

class BotPage extends StatefulWidget {
  final Staff me;
  final CfgStore cfg;
  const BotPage({super.key, required this.me, required this.cfg});
  @override
  State<BotPage> createState() => _BotPageState();
}

class _BotPageState extends State<BotPage> {
  bool busy = false;

  Future<void> _toggle(bool off) async {
    if (!off) {
      final ok = await confirmDlg(context, 'إيقاف البوت',
          'الطلبات الجديدة مش هتتبعت لتيليجرام لحد ما تشغّله تاني.',
          ok: 'إيقاف', danger: true);
      if (!ok) return;
    }
    setState(() => busy = true);
    try {
      await setBot(!off, widget.me.email);
      if (mounted) toast(context, off ? 'البوت اشتغل ✓' : 'البوت اتوقف');
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحفظ — راجع الصلاحيات');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.cfg,
      builder: (context, _) {
        final off = widget.cfg.botOff;
        final bot = widget.cfg.bot;
        final at = bot['at'] is num
            ? DateTime.fromMillisecondsSinceEpoch((bot['at'] as num).toInt())
            : null;
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          children: [
            Reveal(
              child: PageHeader('بوت تيليجرام',
                  'التحكم في إرسال الطلبات لجروبات الفروع — للأدمن فقط',
                  lead: IconBox(Icons.smart_toy_rounded,
                      fg: off ? kBad : kOk, bg: off ? kBadBg : kOkBg, size: 54)),
            ),
            const SizedBox(height: 16),
            Reveal(
              index: 1,
              child: AppCard(
                top: off ? kBad : kOk,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Text(off ? '🔴' : '🟢',
                          key: ValueKey(off), style: const TextStyle(fontSize: 22)),
                    ),
                    const SizedBox(width: 10),
                    Text(off ? 'البوت متوقف' : 'البوت شغّال',
                        style: T(19, w: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 10),
                  Text(
                    off
                        ? 'الطلبات الجديدة مش بتتبعت لجروبات تيليجرام. العميل بيشوف الإيصال عادي وبيعرضه للكاشير، والطلب بيتسجل في «طلباتي». أزرار الكاشير في الرسائل القديمة لسه شغّالة.'
                        : 'أي طلب جديد بيتبعت لجروب كل فرع تلقائيًا، وحالة الدفع والتجهيز بتتحدّث عند العميل.',
                    style: T(13.5, c: kMute, w: FontWeight.w500, h: 1.8),
                  ),
                  if (at != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                          'آخر تغيير: ${arDate(at)} ${arTime(at)}${'${bot['by'] ?? ''}'.isNotEmpty ? ' — ${bot['by']}' : ''}',
                          style: T(12, c: kMute, w: FontWeight.w500)),
                    ),
                  const SizedBox(height: 16),
                  GradButton(off ? 'تشغيل البوت' : 'إيقاف البوت',
                      icon: off ? Icons.play_arrow_rounded : Icons.stop_rounded,
                      busy: busy,
                      onTap: () => _toggle(off)),
                  const SizedBox(height: 8),
                  Text('التغيير بيسري على الطلبات خلال ثواني.',
                      textAlign: TextAlign.center,
                      style: T(11.5, c: kMute, w: FontWeight.w500)),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}
