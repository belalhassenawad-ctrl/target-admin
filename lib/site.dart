import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

/// رابط الموقع الأساسي (نفس الدومين اللي الموقع شغال عليه).
const String kSite = 'https://target-menu.pages.dev';

/// إعدادات Cloudinary (نفس اللي في الموقع).
const String _cloud = 'ziw251fm';
const String _preset = 'target_menu';

Future<void> openUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// فتح صفحة الفرع في الموقع (زي «معاينة الفرع» في لوحة الموقع).
Future<void> previewBranch(String id) => openUrl('$kSite/#b/$id');

final _picker = ImagePicker();

Future<XFile?> pickImage() =>
    _picker.pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 90);

Future<XFile?> pickVideo() => _picker.pickVideo(source: ImageSource.gallery);

String _err(dynamic j) {
  try {
    final e = (j as Map)['error'];
    if (e is Map && e['message'] != null) return '${e['message']}';
    if (e != null) return '$e';
  } catch (_) {}
  return 'upload failed';
}

/// رفع صورة: نفس منطق الموقع — توقيع من /api/sign-upload (للموظفين المفعّلين) ثم Cloudinary.
/// بيرجّع الرابط النهائي بعد التحسين (f_auto,q_auto,w_<w>).
Future<String> uploadImage(XFile f, {int w = 1200}) async {
  final bytes = await f.readAsBytes();
  if (bytes.length > 8 * 1024 * 1024) {
    throw Exception('الصورة لازم تكون أقل من 8MB');
  }
  Map<String, String> fields = {'upload_preset': _preset};
  final u = FirebaseAuth.instance.currentUser;
  if (u != null) {
    final tok = await u.getIdToken();
    final r = await http.post(Uri.parse('$kSite/api/sign-upload'),
        headers: {'Authorization': 'Bearer $tok', 'Content-Type': 'application/json'},
        body: '{}');
    if (r.statusCode == 200) {
      final g = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      fields = {
        'api_key': '${g['api_key']}',
        'timestamp': '${g['timestamp']}',
        'signature': '${g['signature']}',
        'upload_preset': '${g['preset']}',
        'folder': '${g['folder']}',
      };
    } else if (r.statusCode != 404 && r.statusCode != 405) {
      String m = 'غير مصرح بالرفع';
      try {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        final e = (j as Map)['error'];
        if (e == 'not configured') m = 'مفاتيح Cloudinary ناقصة في إعدادات الموقع';
        if (e == 'not staff') m = 'حسابك مش مسجّل كموظف';
        if (e == 'inactive') m = 'حسابك موقوف';
      } catch (_) {}
      throw Exception('$m [${r.statusCode}]');
    }
  }
  final url = await _cldPost('image', bytes, f.name, fields);
  return url.replaceFirst('/upload/', '/upload/f_auto,q_auto,w_$w/');
}

/// رفع فيديو الهيرو (نفس تحويلات الموقع). بيرجّع {v: رابط mp4, p: صورة البوستر}.
Future<({String v, String p})> uploadVideo(XFile f) async {
  final size = await f.length();
  if (size > 80 * 1048576) throw Exception('الفيديو كبير جداً (الحد 80 ميجا)');
  final bytes = await f.readAsBytes();
  final url = await _cldPost('video', bytes, f.name, {'upload_preset': _preset});
  final base = url.replaceFirst(RegExp(r'\.\w+$'), '');
  return (
    v: '${base.replaceFirst('/upload/', '/upload/f_mp4,vc_h264,q_auto,w_1280,br_1500k/')}.mp4',
    p: '${base.replaceFirst('/upload/', '/upload/so_0,f_jpg,q_auto,w_1280/')}.jpg',
  );
}

Future<String> _cldPost(
    String kind, Uint8List bytes, String name, Map<String, String> fields) async {
  final req = http.MultipartRequest(
      'POST', Uri.parse('https://api.cloudinary.com/v1_1/$_cloud/$kind/upload'));
  req.fields.addAll(fields);
  req.files.add(http.MultipartFile.fromBytes('file', bytes,
      filename: name.isEmpty ? 'upload' : name));
  final res = await http.Response.fromStream(await req.send());
  final j = jsonDecode(utf8.decode(res.bodyBytes));
  final url = (j as Map)['secure_url'];
  if (url is! String) throw Exception(_err(j));
  return url;
}
