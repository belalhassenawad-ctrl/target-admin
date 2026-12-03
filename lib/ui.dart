import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'theme.dart';

void tap() => HapticFeedback.selectionClick();

/// كاش صور على الجهاز (بيفضل 4 شهور) — الصورة بتتحمّل مرة واحدة بس من النت وبعدها من التطبيق نفسه.
final CacheManager kImgCache = CacheManager(Config('target_admin_img',
    stalePeriod: const Duration(days: 120), maxNrOfCacheObjects: 2000));

final Map<String, Uint8List> _memImg = {};

/// فك صورة base64 مرة واحدة وتخزينها في الذاكرة (بدل فكها مع كل إعادة رسم).
Uint8List? _decodeData(String src) {
  final k = '${src.length}:${src.hashCode}';
  final hit = _memImg[k];
  if (hit != null) return hit;
  try {
    final b = base64Decode(src.split(',').last);
    if (_memImg.length > 150) _memImg.remove(_memImg.keys.first);
    return _memImg[k] = b;
  } catch (_) {
    return null;
  }
}

/// صورة من النت بكاش دائم على الجهاز.
Widget netImg(String url,
        {double? width,
        double? height,
        BoxFit fit = BoxFit.cover,
        int? cacheW,
        Widget? fallback}) =>
    CachedNetworkImage(
      imageUrl: url,
      cacheManager: kImgCache,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: cacheW,
      fadeInDuration: const Duration(milliseconds: 120),
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => fallback ?? const SizedBox(),
      errorWidget: (_, _, _) => fallback ?? const SizedBox(),
    );

/// أي صورة: رابط http (بكاش) أو data: base64 (بتتفك مرة واحدة).
Widget anyImage(String src,
    {double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
    int? cacheW,
    Widget? fallback}) {
  if (src.startsWith('data:')) {
    final b = _decodeData(src);
    if (b == null) return fallback ?? const SizedBox();
    return Image.memory(b,
        width: width, height: height, fit: fit, gaplessPlayback: true);
  }
  return netImg(src,
      width: width, height: height, fit: fit, cacheW: cacheW, fallback: fallback);
}

void toast(BuildContext c, String m) {
  final s = ScaffoldMessenger.of(c);
  s.hideCurrentSnackBar();
  s.showSnackBar(SnackBar(
      content: Text(m, style: T(14, c: Colors.white), textDirection: TextDirection.rtl),
      duration: const Duration(seconds: 3)));
}

Future<bool> confirmDlg(BuildContext c, String title, String body,
    {String ok = 'تأكيد', bool danger = false}) async {
  final r = await showGeneralDialog<bool>(
    context: c,
    barrierDismissible: true,
    barrierLabel: 'close',
    barrierColor: Colors.black.withValues(alpha: .5),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, _, _) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(title, style: T(18, w: FontWeight.w800)),
        content: Text(body, style: T(14, c: kMute, h: 1.6)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('إلغاء', style: T(14, c: kMute))),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: danger ? kBad : kRed,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ok, style: T(14, c: Colors.white, w: FontWeight.w800))),
        ],
      ),
    ),
    transitionBuilder: (ctx, a, _, child) {
      final cv = CurvedAnimation(
          parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: .86, end: 1).animate(cv),
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, .04), end: Offset.zero)
                .animate(cv),
            child: child,
          ),
        ),
      );
    },
  );
  return r == true;
}

/// ظهور تدريجي (fade + slide + scale خفيف) بتأخير متتابع حسب الترتيب.
/// بيشتغل مرة واحدة بس (من غير ما يتعاد لما تعمل scroll).
class Reveal extends StatefulWidget {
  final Widget child;
  final int index;
  final Offset from;
  const Reveal(
      {super.key,
      required this.child,
      this.index = 0,
      this.from = const Offset(0, 24)});
  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _c;
  late final Animation<double> _a;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final delay = 45 * widget.index.clamp(0, 10).toInt();
    const dur = 560;
    _c = AnimationController(
        vsync: this, duration: Duration(milliseconds: dur + delay));
    _a = CurvedAnimation(
        parent: _c,
        curve: Interval(delay / (dur + delay), 1, curve: Curves.easeOutCubic));
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _a,
      child: AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (_, c) {
          final v = _a.value;
          return Transform.translate(
            offset: widget.from * (1 - v),
            child: Transform.scale(scale: .95 + .05 * v, child: c),
          );
        },
      ),
    );
  }
}

/// ضغطة بتصغّر العنصر شوية (تفاعل لمسي).
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              tap();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? .96 : 1,
        duration: Duration(milliseconds: _down ? 90 : 320),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? top; // شريط لوني أعلى الكارت زي كروت الفروع
  final VoidCallback? onTap;
  const AppCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.top,
      this.onTap});
  @override
  Widget build(BuildContext context) {
    final body = Container(
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
        boxShadow: softShadow(),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (top != null) Container(height: 4, color: top),
          Padding(padding: padding, child: child),
        ],
      ),
    );
    return onTap == null ? body : Pressable(onTap: onTap, child: body);
  }
}

/// أيقونة داخل مربع ملوّن (زي ax-si في الموقع).
class IconBox extends StatelessWidget {
  final IconData icon;
  final Color fg, bg;
  final double size;
  const IconBox(this.icon,
      {super.key,
      this.fg = kMute,
      this.bg = const Color(0xFFEFEDEA),
      this.size = 46});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: bg, borderRadius: BorderRadius.circular(size * .3)),
        child: Icon(icon, color: fg, size: size * .46),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color fg, bg;
  const Pill(this.text, {super.key, this.fg = kMute, this.bg = const Color(0xFFEFEDEA)});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: T(12.5, c: fg, w: FontWeight.w800)),
      );
}

/// عدّاد بيتحرك لحد الرقم.
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  const CountUp(this.value, {super.key, required this.style});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 750),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text('${v.round()}', style: style),
      );
}

class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color fg, bg;
  const StatTile(this.icon, this.label, this.value,
      {super.key, this.fg = kMute, this.bg = const Color(0xFFEFEDEA)});
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          IconBox(icon, fg: fg, bg: bg, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                CountUp(value, style: T(24, w: FontWeight.w800, h: 1.2)),
                Text(label, style: T(12, c: kMute, h: 1.2), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ]),
      );
}

class GradButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool busy;
  final bool dense;
  const GradButton(this.text,
      {super.key, this.icon, this.onTap, this.busy = false, this.dense = false});
  @override
  Widget build(BuildContext context) {
    final on = onTap != null && !busy;
    return Pressable(
      onTap: on ? onTap : null,
      child: AnimatedOpacity(
        opacity: on ? 1 : .6,
        duration: const Duration(milliseconds: 200),
        child: Container(
          height: dense ? 44 : 52,
          padding: EdgeInsets.symmetric(horizontal: dense ? 16 : 22),
          decoration: BoxDecoration(
            gradient: kRedGrad,
            borderRadius: BorderRadius.circular(dense ? 14 : 16),
            boxShadow: [
              BoxShadow(
                  color: kRed.withValues(alpha: .32),
                  blurRadius: 16,
                  offset: const Offset(0, 6))
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              else ...[
                if (icon != null) ...[
                  Icon(icon, color: Colors.white, size: 19),
                  const SizedBox(width: 8),
                ],
                Text(text, style: T(dense ? 14 : 16, c: Colors.white, w: FontWeight.w800)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  const GhostButton(this.text,
      {super.key, this.icon, this.onTap, this.color = kInk});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kLine),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 7),
            ],
            Text(text, style: T(13.5, c: color, w: FontWeight.w700)),
          ]),
        ),
      );
}

class PageHeader extends StatelessWidget {
  final String title, sub;
  final Widget? lead;
  final List<Widget> actions;
  const PageHeader(this.title, this.sub,
      {super.key, this.lead, this.actions = const []});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (lead != null) ...[lead!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T(24, w: FontWeight.w800)),
                  if (sub.isNotEmpty)
                    Text(sub, style: T(13, c: kMute, w: FontWeight.w500)),
                ],
              ),
            ),
          ]),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        ],
      );
}

Widget branchLogo(String id, {double size = 44}) => Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .1),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * .28),
        border: Border.all(color: const Color(0x14000000)),
      ),
      child: _logoImg(id),
    );

Widget _logoImg(String id) {
  final lg = gCfg?.branchCfg(id)['lg'];
  final asset = Image.asset('assets/logos/$id.webp',
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Icon(Icons.storefront, color: kMute));
  if (lg is String && lg.startsWith('http')) {
    return netImg(lg, fit: BoxFit.contain, cacheW: 160, fallback: asset);
  }
  return asset;
}

Widget itemThumb(Item it, {double size = 52}) {
  final fallback = Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
        color: const Color(0xFFF3EFEC),
        borderRadius: BorderRadius.circular(size * .22)),
    child: Center(
        child: Text(it.emoji.isEmpty ? '🍽️' : it.emoji,
            style: TextStyle(fontSize: size * .5))),
  );
  if (it.image.isEmpty) return fallback;
  final img = anyImage(it.image,
      width: size,
      height: size,
      fit: BoxFit.cover,
      cacheW: (size * 3).round(),
      fallback: fallback);
  return ClipRRect(borderRadius: BorderRadius.circular(size * .22), child: img);
}

/// لافتة "مفيش بيانات".
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconBox(icon, size: 64),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center, style: T(15, c: kMute)),
        ]),
      );
}

class SwitchTile extends StatelessWidget {
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SwitchTile(this.title, this.sub, this.value, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T(14.5, w: FontWeight.w800)),
              Text(sub, style: T(12, c: kMute, w: FontWeight.w500)),
            ]),
          ),
          Switch(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: kOk,
            onChanged: (v) {
              tap();
              onChanged(v);
            },
          ),
        ]),
      );
}


/// هيكل تحميل (skeleton) لامع بدل الدايرة الدوّارة.
class PageSkeleton extends StatefulWidget {
  const PageSkeleton({super.key});
  @override
  State<PageSkeleton> createState() => _PageSkeletonState();
}

class _PageSkeletonState extends State<PageSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _b(double h, {double? w, double r = 18}) => Container(
        height: h,
        width: w,
        decoration: BoxDecoration(
            color: const Color(0xFFE2DCD8), borderRadius: BorderRadius.circular(r)),
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final t = _c.value;
          return LinearGradient(
            begin: Alignment(-2 + 4 * t, -.3),
            end: Alignment(-1 + 4 * t, .3),
            colors: const [Color(0xFFE2DCD8), Color(0xFFF7F4F1), Color(0xFFE2DCD8)],
          ).createShader(r);
        },
        child: child,
      ),
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(children: [
            _b(56, w: 56, r: 18),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _b(20, w: 170, r: 8),
              const SizedBox(height: 8),
              _b(13, w: 110, r: 8),
            ])),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _b(70)),
            const SizedBox(width: 10),
            Expanded(child: _b(70)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _b(70)),
            const SizedBox(width: 10),
            Expanded(child: _b(70)),
          ]),
          const SizedBox(height: 18),
          _b(54, r: 20),
          const SizedBox(height: 14),
          for (var i = 0; i < 4; i++) ...[_b(78), const SizedBox(height: 10)],
        ],
      ),
    );
  }
}
