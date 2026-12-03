import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';

/// نسخة احتياطية: تصدير كل إعدادات المنيو كـ JSON، أو استيراد نسخة قديمة.
Future<void> showBackupSheet(BuildContext context, CfgStore cfg) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 420),
        reverseDuration: Duration(milliseconds: 260),
        curve: Curves.easeOutQuart,
        reverseCurve: Curves.easeInCubic),
    builder: (_) => Directionality(
        textDirection: TextDirection.rtl, child: _BackupSheet(cfg: cfg)),
  );
}

class _BackupSheet extends StatefulWidget {
  final CfgStore cfg;
  const _BackupSheet({required this.cfg});
  @override
  State<_BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<_BackupSheet> {
  late final TextEditingController _t;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final out = <String, dynamic>{};
    for (final k in backupKeys) {
      if (widget.cfg.cfg.containsKey(k)) out[k] = widget.cfg.cfg[k];
    }
    _t = TextEditingController(
        text: const JsonEncoder.withIndent(' ').convert(_plain(out)));
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  /// بيحوّل أي قيم مش JSON (زي Timestamp) لشكل ينفع يتصدّر.
  dynamic _plain(dynamic v) {
    if (v is Map) return v.map((k, x) => MapEntry('$k', _plain(x)));
    if (v is List) return v.map(_plain).toList();
    if (v == null || v is num || v is bool || v is String) return v;
    try {
      final ms = (v as dynamic).millisecondsSinceEpoch;
      if (ms is int) return ms;
    } catch (_) {}
    return '$v';
  }

  Future<void> _share() async {
    try {
      final bytes = utf8.encode(_t.text);
      await Share.shareXFiles([
        XFile.fromData(Uint8List.fromList(bytes),
            mimeType: 'application/json', name: 'menu-backup.json')
      ], fileNameOverrides: ['menu-backup.json']);
    } catch (_) {
      if (mounted) toast(context, 'تعذر المشاركة — استخدم «نسخ»');
    }
  }

  Future<void> _import() async {
    dynamic x;
    try {
      x = jsonDecode(_t.text);
    } catch (_) {
      toast(context, 'الملف مش JSON صالح');
      return;
    }
    if (x is! Map) {
      toast(context, 'الملف مش JSON صالح');
      return;
    }
    final data = <String, dynamic>{
      for (final k in backupKeys)
        if (x.containsKey(k)) k: x[k]
    };
    if (data.isEmpty) {
      toast(context, 'مفيش بيانات منيو في الملف ده');
      return;
    }
    final ok = await confirmDlg(
        context,
        'استيراد وحفظ',
        'هيستبدل كل بيانات المنيو الحالية (أصناف، أسعار، أقسام، صور) بالنسخة دي. متأكد؟',
        ok: 'استبدال',
        danger: true);
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await cfgRef.set(data);
      if (mounted) {
        toast(context, 'تم الاستيراد ✓');
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) toast(context, 'لا تملك صلاحية — الاستيراد للأدمن فقط');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                      color: kLine, borderRadius: BorderRadius.circular(9))),
            ),
            const SizedBox(height: 18),
            Reveal(
              child: Row(children: [
                const IconBox(Icons.storage_rounded, fg: kRed, bg: kBadBg, size: 48),
                const SizedBox(width: 12),
                Expanded(child: Text('نسخة احتياطية', style: T(21, w: FontWeight.w800))),
                IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: kMute)),
              ]),
            ),
            const SizedBox(height: 10),
            Reveal(
              index: 1,
              child: Text(
                  'ده كل إعدادات المنيو (أصناف، أقسام، صور، أسعار، خصومات). انسخه أو شاركه كملف كنسخة احتياطية، أو الصق نسخة قديمة واستوردها.',
                  style: T(13, c: kMute, w: FontWeight.w500, h: 1.7)),
            ),
            const SizedBox(height: 12),
            Reveal(
              index: 2,
              child: TextField(
                controller: _t,
                maxLines: 9,
                minLines: 6,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                decoration: const InputDecoration(
                    hintText: 'الصق نسخة احتياطية هنا للاستيراد…'),
              ),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: 3,
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                GhostButton('نسخ', icon: Icons.copy_rounded, onTap: () async {
                  await Clipboard.setData(ClipboardData(text: _t.text));
                  if (mounted) toast(context, 'تم النسخ ✓');
                }),
                GhostButton('مشاركة كملف', icon: Icons.ios_share_rounded, onTap: _share),
                GhostButton('لصق من الحافظة', icon: Icons.content_paste_rounded,
                    onTap: () async {
                  final d = await Clipboard.getData(Clipboard.kTextPlain);
                  if (d?.text != null) setState(() => _t.text = d!.text!);
                }),
              ]),
            ),
            const SizedBox(height: 14),
            Reveal(
              index: 4,
              child: GradButton('استيراد وحفظ',
                  icon: Icons.upload_rounded, busy: _busy, onTap: _import),
            ),
          ]),
        ),
      ),
    );
  }
}
