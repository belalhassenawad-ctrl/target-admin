import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'menu_data.dart';

const String superEmail = 'belalhassenawad@gmail.com';

// ───────────────────────── النماذج ─────────────────────────

class Branch {
  final String id, name;
  final int step;
  final Color color;
  Branch(this.id, this.name, this.step, this.color);
}

class Cat {
  final String code, name, emoji;
  Cat(this.code, this.name, this.emoji);
}

class Item {
  final String id, branch;
  final bool custom;
  String name, cat, emoji, image;
  // حقول إضافية (نفس مفاتيح الموقع): الاسم الإنجليزي والمكونات وصور الأحجام والشارات
  String nameEn, ingAr, ingEn, img0;
  Map<String, String> zim;
  bool isNew, prio, noSuggest;
  List<String> sizes;
  List<num?> sizePrices;
  num price, discount;
  bool hidden;
  final int step;

  Item({
    required this.id,
    required this.branch,
    required this.custom,
    required this.name,
    required this.cat,
    required this.emoji,
    required this.image,
    required this.sizes,
    required this.sizePrices,
    required this.price,
    required this.discount,
    required this.hidden,
    required this.step,
    this.nameEn = '',
    this.ingAr = '',
    this.ingEn = '',
    this.img0 = '',
    this.zim = const {},
    this.isNew = false,
    this.prio = false,
    this.noSuggest = false,
  });

  num rawPrice(int i) => sizePrices[i] ?? (price + i * step);
  num shownPrice(int i) {
    final r = rawPrice(i);
    return discount > 0 ? (r * (1 - discount / 100)).round() : r;
  }
}

class Role {
  final String name, desc;
  final Color color;
  final List<String> perms;
  const Role(this.name, this.desc, this.color, this.perms);
}

const Map<String, Role> roles = {
  'owner': Role('الأدمن', 'صلاحيات كاملة', Color(0xFFC8102E),
      ['toggle', 'price', 'items', 'cats', 'branch', 'backup']),
  'hb': Role('هيد بار', 'يدير مشروبات الفرع وأصنافها', Color(0xFFBE185D),
      ['toggle', 'items']),
  'bm': Role('مدير الفرع', 'إدارة كاملة لأصناف وأقسام الفرع',
      Color(0xFF1D4ED8), ['toggle', 'price', 'items', 'cats']),
  'am': Role('مساعد مدير', 'تشغيل الأصناف وتعديل الأسعار', Color(0xFF0F766E),
      ['toggle', 'price']),
  'emp': Role('موظف', 'تشغيل وإيقاف الأصناف', Color(0xFF475569), ['toggle']),
  'sup': Role('سوبر فايزر', 'إيقاف وتشغيل الأصناف فقط', Color(0xFFB45309),
      ['toggle']),
  'area': Role('مدير منطقة', 'يشرف على فروع المنطقة', Color(0xFF0E7490),
      ['toggle', 'price', 'items', 'cats', 'branch']),
  'multi': Role('مدير فروع', 'يدير أكتر من فرع بصلاحيات واسعة',
      Color(0xFF7A1FD1), ['toggle', 'price', 'items', 'cats', 'branch']),
};

const List<List<String>> permList = [
  ['toggle', 'إيقاف وتشغيل الأصناف', 'إخفاء الصنف مؤقتًا لو خلص'],
  ['price', 'تعديل الأسعار والخصومات', 'السعر وسعر الأحجام والعروض'],
  ['items', 'إضافة وتعديل وحذف الأصناف', 'الاسم والصور والأحجام'],
  ['cats', 'إدارة الأقسام', 'إضافة وترتيب الأقسام'],
  ['branch', 'إعدادات الفرع', 'الشعار والغلاف والوصف'],
  ['backup', 'النسخ الاحتياطي', 'تصدير واستيراد البيانات'],
];

class Staff {
  final String email, name, role;
  final List<String> branches;
  final Map<String, dynamic> perms;
  final bool active;
  final String status;
  final num? seen;
  final bool online;
  final String phone, jt;
  Staff(this.email, this.name, this.role, this.branches, this.perms,
      {this.active = true,
      this.status = 'active',
      this.seen,
      this.online = false,
      this.phone = '',
      this.jt = ''});

  factory Staff.fromDoc(Map<String, dynamic> d, String em) => Staff(
        em,
        (d['n'] as String?) ?? em,
        (d['role'] as String?) ?? 'emp',
        ((d['branches'] as List?) ?? []).map((e) => '$e').toList(),
        ((d['perms'] as Map?) ?? {}).cast<String, dynamic>(),
        active: d['active'] != false,
        status: (d['status'] as String?) ?? 'active',
        seen: (d['pLs'] ?? d['pT'] ?? d['lastLogin']) as num?,
        online: d['pOn'] == true,
        phone: '${d['phone'] ?? ''}',
        jt: (d['jt'] as String?) ?? '',
      );

  bool get isOwner => role == 'owner';
  bool get isSuper => email == superEmail;
  bool canBranch(String b) =>
      isOwner || branches.contains('*') || branches.contains(b);
  bool can(String perm, String b) =>
      isOwner || (perms[perm] == true && canBranch(b));
  bool get allBranches => isOwner || branches.contains('*');
}

// ───────────────────────── بيانات المنيو ─────────────────────────

final Map<String, dynamic> _base =
    jsonDecode(kMenuJson) as Map<String, dynamic>;

Color hexColor(String h) {
  var s = h.replaceAll('#', '');
  if (s.length == 3) s = s.split('').map((c) => c + c).join();
  return Color(int.parse('FF$s', radix: 16));
}

final List<Branch> branches = (_base['B'] as List)
    .map((b) => Branch(b['id'] as String, b['n'] as String,
        (b['s'] as num).toInt(), hexColor(b['c'] as String)))
    .toList();

Branch? branchById(String id) {
  for (final b in branches) {
    if (b.id == id) return b;
  }
  return null;
}

const Map<String, String> branchTagline = {
  'segafredo': 'قهوة إيطالية أصيلة',
  'chezedy': 'قهوة ومشروبات وحلويات',
  'burger': 'برجر وسناكس',
  'edwards': 'بيتزا وإيطالي',
  'abuauf': 'بن ومكسرات وحلويات',
  'tseppas': 'شوكولاتة وحلويات فاخرة',
};

List<Cat> catsOf(String b) => ((_base['K'][b] as List?) ?? [])
    .map((c) => Cat(
        c[0] as String, c[1] as String, (c.length > 2 ? c[2] : '') as String))
    .toList();

/// مفاتيح الحقول الإضافية في cfg/menu (نفس مفاتيح الموقع).
const String kKeyNameEn = 'ne', kKeyIngAr = 'g', kKeyIngEn = 'ge';

String _s(dynamic v) => v is String ? v : '';

Map<String, String> _zimOf(Map<String, dynamic> m) {
  final z = m['zim'];
  if (z is! Map) return {};
  return {
    for (final e in z.entries)
      if (e.value is String && (e.value as String).isNotEmpty) '${e.key}': e.value as String
  };
}

String imageOf(Map<String, dynamic> m) {
  final i = m['i'];
  if (i is String && i.isNotEmpty) return i;
  final z = m['zim'];
  if (z is Map) {
    for (final v in z.values) {
      if (v is String && v.isNotEmpty) return v;
    }
  }
  return '';
}

(List<String>, List<num?>) _zparse(String s) {
  final labels = <String>[];
  final prices = <num?>[];
  for (final part in s.split(',')) {
    final x = part.trim();
    if (x.isEmpty) continue;
    final a = x.split('=');
    labels.add(a[0].trim());
    prices.add(a.length > 1 ? num.tryParse(a[1].trim()) : null);
  }
  return labels.isEmpty ? ([''], [null]) : (labels, prices);
}

List<Item> buildItems(Branch br, Map<String, dynamic> cfg) {
  final o = (cfg['o'] as Map?)?.cast<String, dynamic>() ?? {};
  final custom = ((cfg['a'] as Map?)?[br.id] as List?) ?? [];
  final zmap = (_base['Z'] as Map).cast<String, dynamic>();
  final out = <Item>[];

  final base = (_base['M'][br.id] as List).cast<String>();
  for (var i = 0; i < base.length; i++) {
    final a = base[i].split('|');
    final id = '${br.id}$i';
    final ov = (o[id] as Map?)?.cast<String, dynamic>() ?? {};
    if (ov['del'] == true) continue;
    final code = a.length > 2 ? a[2] : '';
    final zs =
        ov['z'] != null ? '${ov['z']}' : ((zmap[code] as String?) ?? code);
    final z = _zparse(zs);
    out.add(Item(
      id: id,
      branch: br.id,
      custom: false,
      name: (ov['n'] as String?) ?? a[0].replaceAll('★', ''),
      cat: (ov['c'] as String?) ?? a[1],
      emoji: (ov['e'] as String?) ?? (a.length > 4 ? a[4] : ''),
      image: imageOf(ov),
      nameEn: _s(ov[kKeyNameEn]),
      ingAr: _s(ov[kKeyIngAr]),
      ingEn: _s(ov[kKeyIngEn]),
      img0: _s(ov['i']),
      zim: _zimOf(ov),
      isNew: ov['w'] != null ? ov['w'] == true : a[0].startsWith('★'),
      prio: ov['r'] == true,
      noSuggest: ov['nx'] == true,
      sizes: z.$1,
      sizePrices: z.$2,
      price: ov['p'] != null
          ? (num.tryParse('${ov['p']}') ?? 0)
          : (num.tryParse(a[3]) ?? 0),
      discount: num.tryParse('${ov['d'] ?? 0}') ?? 0,
      hidden: ov['x'] == true,
      step: br.step,
    ));
  }
  for (final c in custom) {
    final m = (c as Map).cast<String, dynamic>();
    final z = _zparse('${m['z'] ?? ''}');
    out.add(Item(
      id: '${m['id']}',
      branch: br.id,
      custom: true,
      name: '${m['n'] ?? ''}',
      cat: '${m['c'] ?? ''}',
      emoji: '${m['e'] ?? ''}',
      image: imageOf(m),
      nameEn: _s(m[kKeyNameEn]),
      ingAr: _s(m[kKeyIngAr]),
      ingEn: _s(m[kKeyIngEn]),
      img0: _s(m['i']),
      zim: _zimOf(m),
      isNew: m['w'] == true,
      prio: m['r'] == true,
      noSuggest: m['nx'] == true,
      sizes: z.$1,
      sizePrices: z.$2,
      price: num.tryParse('${m['p'] ?? 0}') ?? 0,
      discount: num.tryParse('${m['d'] ?? 0}') ?? 0,
      hidden: m['x'] == true,
      step: br.step,
    ));
  }
  return out;
}

// ───────────────────────── المخزن (Firestore) ─────────────────────────

final db = FirebaseFirestore.instance;
final DocumentReference<Map<String, dynamic>> cfgRef = db.doc('cfg/menu');

/// آخر مخزن إعدادات شغّال (علشان الودجتس البسيطة زي branchLogo تقرا اللوجو المخصّص).
CfgStore? gCfg;

Future<void> patchItem(Item it, Map<String, dynamic> patch) async {
  if (!it.custom) {
    await cfgRef.set({
      'o': {it.id: patch}
    }, SetOptions(merge: true));
    return;
  }
  await db.runTransaction((tx) async {
    final snap = await tx.get(cfgRef);
    final data = snap.data() ?? {};
    final a = Map<String, dynamic>.from((data['a'] as Map?) ?? {});
    final list = List<dynamic>.from((a[it.branch] as List?) ?? []);
    for (var i = 0; i < list.length; i++) {
      final m = Map<String, dynamic>.from(list[i] as Map);
      if (m['id'] == it.id) {
        m.addAll(patch);
        list[i] = m;
      }
    }
    tx.update(cfgRef, {'a.${it.branch}': list});
  });
}

Future<void> patchBranch(String id, Map<String, dynamic> patch) => cfgRef.set({
      'br': {id: patch}
    }, SetOptions(merge: true));

/// دمج (merge) حقل أو أكتر في cfg/menu — القوائم بتتبدّل كاملة والخرايط بتتدمج.
Future<void> patchCfg(Map<String, dynamic> patch) =>
    cfgRef.set(patch, SetOptions(merge: true));

/// المفاتيح اللي النسخة الاحتياطية بتحفظها (نفس payload() في الموقع).
const backupKeys = [
  'o', 'a', 'k', 'ck', 'br', 'co', 'of', 'hm', 'pg', 'bot', 'gf', 'push',
  'mv', 'mva', 'mvb'
];

/// الأصناف الأساسية المحذوفة (del=true) لفرع معيّن.
List<String> deletedKeys(Map<String, dynamic> cfg, String branchId) {
  final o = (cfg['o'] as Map?) ?? {};
  final re = RegExp('^' + RegExp.escape(branchId) + r'\d+$');
  final out = <String>[];
  o.forEach((k, v) {
    if (re.hasMatch('$k') && v is Map && v['del'] == true) out.add('$k');
  });
  return out;
}

Future<void> restoreDeleted(List<String> keys) => cfgRef.set({
      'o': {for (final k in keys) k: {'del': false}}
    }, SetOptions(merge: true));

Future<void> setBot(bool off, String by) => cfgRef.set({
      'bot': {'off': off, 'at': DateTime.now().millisecondsSinceEpoch, 'by': by}
    }, SetOptions(merge: true));

/// مخزن واحد للإعدادات الحيّة (cfg/menu) — كل الشاشات بتسمعه.
class CfgStore extends ChangeNotifier {
  Map<String, dynamic> cfg = {};
  bool loaded = false;
  bool error = false;
  final Map<String, List<Item>> _cache = {};
  StreamSubscription? _sub;

  CfgStore() {
    gCfg = this;
    _sub = cfgRef.snapshots().listen((s) {
      cfg = s.data() ?? {};
      loaded = true;
      error = false;
      _cache.clear();
      notifyListeners();
    }, onError: (_) {
      error = true;
      loaded = true;
      notifyListeners();
    });
  }

  List<Item> items(Branch b) => _cache.putIfAbsent(b.id, () => buildItems(b, cfg));

  Map<String, dynamic> branchCfg(String id) =>
      ((cfg['br'] as Map?)?[id] as Map?)?.cast<String, dynamic>() ?? {};

  Map<String, dynamic> _m(String k) =>
      ((cfg[k] as Map?) ?? {}).cast<String, dynamic>();
  Map<String, dynamic> get gf => _m('gf');
  Map<String, dynamic> get hm => _m('hm');
  Map<String, dynamic> get push => _m('push');
  bool get gfOn => cfg['gf'] == null ? true : (gf['on'] == 1 || gf['on'] == true);

  bool get botOff => ((cfg['bot'] as Map?)?['off']) == true;
  Map<String, dynamic> get bot =>
      ((cfg['bot'] as Map?) ?? {}).cast<String, dynamic>();

  @override
  void dispose() {
    if (gCfg == this) gCfg = null;
    _sub?.cancel();
    super.dispose();
  }
}

/// مخزن الموظفين وطلبات كلمة المرور (للأدمن فقط).
class StaffStore extends ChangeNotifier {
  List<Staff> list = [];
  List<Map<String, dynamic>> pw = [];
  bool loaded = false;
  StreamSubscription? _a, _b;

  StaffStore() {
    _a = db.collection('staff').snapshots().listen((q) {
      list = q.docs.map((d) => Staff.fromDoc(d.data(), d.id)).toList();
      loaded = true;
      notifyListeners();
    }, onError: (_) {
      loaded = true;
      notifyListeners();
    });
    _b = db.collection('pwreq').snapshots().listen((q) {
      pw = q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      notifyListeners();
    }, onError: (_) {});
  }

  List<Staff> get requests =>
      list.where((a) => a.status == 'requested' && a.active).toList();
  List<Map<String, dynamic>> get pwRequests =>
      pw.where((a) => a['status'] == 'requested').toList();

  @override
  void dispose() {
    _a?.cancel();
    _b?.cancel();
    super.dispose();
  }
}

String fmtNum(num n) => n == n.roundToDouble() ? '${n.toInt()}' : '$n';

const _arMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس',
  'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
];
const _arDays = [
  'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'
];

String arDate(DateTime d) =>
    '${_arDays[d.weekday - 1]}، ${d.day} ${_arMonths[d.month - 1]}';

String arTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'ص' : 'م'}';
}

String seenText(Staff a) {
  final ms = a.seen;
  if (ms == null || ms == 0) return 'لم يظهر بعد';
  if (a.online) return 'متصل الآن';
  final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  final now = DateTime.now();
  final diff = now.difference(d);
  if (diff.inMinutes < 1) return 'آخر ظهور: منذ لحظات';
  final t0 = DateTime(now.year, now.month, now.day);
  if (!d.isBefore(t0)) return 'آخر ظهور: اليوم ${arTime(d)}';
  if (!d.isBefore(t0.subtract(const Duration(days: 1)))) {
    return 'آخر ظهور: أمس ${arTime(d)}';
  }
  return 'آخر ظهور: ${d.day} ${_arMonths[d.month - 1]} ${arTime(d)}';
}

// ───────────────────────── عمليات جماعية وإضافة/حذف ─────────────────────────

/// إيقاف/تشغيل مجموعة أصناف مرة واحدة (قسم كامل مثلاً).
Future<void> bulkHidden(List<Item> items, bool hidden) async {
  final base = items.where((i) => !i.custom).toList();
  final custom = items.where((i) => i.custom).toList();
  if (base.isNotEmpty) {
    await cfgRef.set({
      'o': {
        for (final i in base) i.id: {'x': hidden}
      }
    }, SetOptions(merge: true));
  }
  if (custom.isNotEmpty) {
    await db.runTransaction((tx) async {
      final snap = await tx.get(cfgRef);
      final data = snap.data() ?? {};
      final a = Map<String, dynamic>.from((data['a'] as Map?) ?? {});
      final upd = <String, dynamic>{};
      for (final br in custom.map((e) => e.branch).toSet()) {
        final ids = custom.where((e) => e.branch == br).map((e) => e.id).toSet();
        final list = List<dynamic>.from((a[br] as List?) ?? []);
        for (var k = 0; k < list.length; k++) {
          final m = Map<String, dynamic>.from(list[k] as Map);
          if (ids.contains('${m['id']}')) {
            m['x'] = hidden;
            list[k] = m;
          }
        }
        upd['a.$br'] = list;
      }
      tx.update(cfgRef, upd);
    });
  }
}

Future<void> addCustomItem(String branch, Map<String, dynamic> item) =>
    db.runTransaction((tx) async {
      final snap = await tx.get(cfgRef);
      final data = snap.data() ?? {};
      final a = Map<String, dynamic>.from((data['a'] as Map?) ?? {});
      final list = List<dynamic>.from((a[branch] as List?) ?? []);
      list.add(item);
      if (snap.exists) {
        tx.update(cfgRef, {'a.$branch': list});
      } else {
        tx.set(cfgRef, {
          'a': {branch: list}
        });
      }
    });

/// حذف: الصنف المضاف بيتشال من القايمة، والأساسي بيتعلّم del=true (زي الموقع، وبيتسترجع من الموقع).
Future<void> deleteItem(Item it) async {
  if (!it.custom) {
    await cfgRef.set({
      'o': {
        it.id: {'del': true}
      }
    }, SetOptions(merge: true));
    return;
  }
  await db.runTransaction((tx) async {
    final snap = await tx.get(cfgRef);
    final data = snap.data() ?? {};
    final a = Map<String, dynamic>.from((data['a'] as Map?) ?? {});
    final list = List<dynamic>.from((a[it.branch] as List?) ?? [])
      ..removeWhere((e) => '${(e as Map)['id']}' == it.id);
    tx.update(cfgRef, {'a.${it.branch}': list});
  });
}
