import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../theme.dart';
import '../ui.dart';

class AccountsPage extends StatefulWidget {
  final Staff me;
  final StaffStore store;
  const AccountsPage({super.key, required this.me, required this.store});
  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  String q = '';
  String role = '';
  String st = '';

  Future<void> _run(Future<void> f, [String? ok]) async {
    try {
      await f;
      if (ok != null && mounted) toast(context, ok);
    } catch (_) {
      if (mounted) toast(context, 'تعذر الحفظ — راجع قواعد Firestore');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final s = widget.store;
        if (!s.loaded) {
          return const PageSkeleton();
        }
        final all = s.list;
        final active = all.where((a) => a.active && a.status == 'active').length;
        final reqs = s.requests;
        final blocked =
            all.where((a) => !a.active || a.status == 'rejected').length;
        final qq = q.trim().toLowerCase();
        final list = all.where((a) {
          if (role.isNotEmpty && a.role != role) return false;
          if (st == 'on' && !(a.active && a.status == 'active')) return false;
          if (st == 'off' && a.active && a.status != 'rejected') return false;
          if (st == 'req' && a.status != 'requested') return false;
          if (qq.isNotEmpty &&
              !a.name.toLowerCase().contains(qq) &&
              !a.email.contains(qq)) {
            return false;
          }
          return true;
        }).toList()
          ..sort((a, b) {
            if (a.isOwner != b.isOwner) return a.isOwner ? -1 : 1;
            return a.name.compareTo(b.name);
          });

        return Stack(children: [
          ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
            children: [
              Reveal(
                child: PageHeader(
                  'إدارة الحسابات',
                  'أضف الموظفين وحدّد وظيفة كل واحد وصلاحياته والفروع المسموح بها',
                  lead: const IconBox(Icons.groups_rounded,
                      fg: kOk, bg: kOkBg, size: 54),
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
                    StatTile(Icons.groups_outlined, 'إجمالي الحسابات', all.length),
                    StatTile(Icons.check_rounded, 'مفعّلة', active, fg: kOk, bg: kOkBg),
                    StatTile(Icons.mail_outline_rounded, 'طلبات تفعيل', reqs.length,
                        fg: reqs.isNotEmpty ? kWarn : kMute,
                        bg: reqs.isNotEmpty ? kWarnBg : const Color(0xFFEFEDEA)),
                    StatTile(Icons.visibility_off_outlined, 'موقوف / مرفوض', blocked),
                  ],
                ),
              ),
              if (s.pwRequests.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final r in s.pwRequests) _pwCard(r),
              ],
              if (reqs.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final a in reqs) _reqCard(a),
              ],
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  TextField(
                    onChanged: (v) => setState(() => q = v),
                    style: T(15),
                    decoration: const InputDecoration(
                        hintText: 'ابحث بالاسم أو البريد…',
                        prefixIcon: Icon(Icons.search_rounded)),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 38,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      _chip('كل الحالات', st.isEmpty, () => setState(() => st = '')),
                      _chip('مفعّل', st == 'on', () => setState(() => st = 'on')),
                      _chip('موقوف', st == 'off', () => setState(() => st = 'off')),
                      _chip('طلبات', st == 'req', () => setState(() => st = 'req')),
                      const SizedBox(width: 10),
                      for (final e in roles.entries.where((e) => e.key != 'owner'))
                        _chip(e.value.name, role == e.key,
                            () => setState(() => role = role == e.key ? '' : e.key)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyState(Icons.person_search_rounded, 'مفيش حسابات مطابقة'),
              for (var k = 0; k < list.length; k++)
                Reveal(index: k, child: _tile(list[k])),
            ],
          ),
          Positioned(
            left: 16,
            bottom: 16,
            child: GradButton('إضافة حساب',
                icon: Icons.add_rounded, onTap: () => _sheet(null)),
          ),
        ]);
      },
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

  Widget _pwCard(Map<String, dynamic> r) {
    final id = '${r['id']}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        top: kWarn,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('🔑 طلب إعادة تعيين كلمة مرور', style: T(15, w: FontWeight.w800)),
          Text('${r['n'] ?? id}\n$id',
              style: T(12.5, c: kMute, w: FontWeight.w500, h: 1.5)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: GradButton('موافقة', dense: true, onTap: () => _run(
                    db.doc('pwreq/$id').update({
                      'status': 'approved',
                      'by': widget.me.email,
                      'decAt': DateTime.now().millisecondsSinceEpoch,
                    }),
                    'تمت الموافقة ✓'))),
            const SizedBox(width: 10),
            GhostButton('رفض', color: kBad, onTap: () => _run(
                db.doc('pwreq/$id').update({
                  'status': 'rejected',
                  'by': widget.me.email,
                  'decAt': DateTime.now().millisecondsSinceEpoch,
                }),
                'تم رفض الطلب')),
          ]),
        ]),
      ),
    );
  }

  Widget _reqCard(Staff a) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          top: kWarn,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('🔔 طلب تفعيل حساب', style: T(15, w: FontWeight.w800)),
            Text('${a.name}\n${a.email}',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                style: T(12.5, c: kMute, w: FontWeight.w500, h: 1.5)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: GradButton('قبول', dense: true, onTap: () {
                final b = db.batch();
                b.set(db.doc('staff/${a.email}'), {
                  'status': 'active',
                  'active': true,
                  'okBy': widget.me.email,
                  'okAt': DateTime.now().millisecondsSinceEpoch,
                }, SetOptions(merge: true));
                b.delete(db.doc('invites/${a.email}'));
                _run(b.commit(), 'تم قبول ${a.name} ✓');
              })),
              const SizedBox(width: 10),
              GhostButton('رفض', color: kBad, onTap: () {
                final b = db.batch();
                b.set(db.doc('staff/${a.email}'), {
                  'status': 'rejected',
                  'rejBy': widget.me.email,
                  'rejAt': DateTime.now().millisecondsSinceEpoch,
                }, SetOptions(merge: true));
                b.delete(db.doc('invites/${a.email}'));
                _run(b.commit(), 'تم رفض الطلب');
              }),
            ]),
          ]),
        ),
      );

  Widget _tile(Staff a) {
    final r = roles[a.role] ?? roles['emp']!;
    final isMe = a.email == widget.me.email;
    final initial = a.name.isEmpty ? '؟' : String.fromCharCode(a.name.runes.first);
    final canManage = !a.isSuper && !isMe;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedOpacity(
        opacity: a.active ? 1 : .55,
        duration: const Duration(milliseconds: 200),
        child: AppCard(
          padding: const EdgeInsets.all(14),
          onTap: a.isSuper ? null : () => _sheet(a),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: r.color, borderRadius: BorderRadius.circular(16)),
                child: Text(initial, style: T(20, c: Colors.white, w: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(a.name, style: T(16, w: FontWeight.w800)),
                    Pill(a.isSuper ? 'الأدمن الرئيسي' : r.name,
                        fg: r.color, bg: r.color.withValues(alpha: .12)),
                    if (a.status == 'active' && a.active && !a.isSuper)
                      const Pill('مفعّل', fg: kOk, bg: kOkBg),
                    if (a.status == 'requested') const Pill('طلب تفعيل', fg: kWarn, bg: kWarnBg),
                    if (a.status == 'rejected') const Pill('مرفوض', fg: kBad, bg: kBadBg),
                    if (!a.active) const Pill('موقوف', fg: kBad, bg: kBadBg),
                  ]),
                  Text(a.email,
                      textDirection: TextDirection.ltr,
                      style: T(12.5, c: kMute, w: FontWeight.w500)),
                  if (!a.isSuper)
                    Row(children: [
                      if (a.online)
                        Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 5),
                            decoration: const BoxDecoration(
                                color: Color(0xFF22A55B), shape: BoxShape.circle)),
                      Text(seenText(a), style: T(11.5, c: kMute, w: FontWeight.w500)),
                    ]),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  if (a.allBranches)
                    Pill('كل الفروع', fg: Colors.white, bg: kRed)
                  else
                    for (final id in a.branches)
                      Pill(branchById(id)?.name ?? id),
                ]),
              ),
              if (canManage) ...[
                Switch(
                  value: a.active,
                  activeThumbColor: Colors.white,
                  activeTrackColor: kOk,
                  onChanged: (v) {
                    tap();
                    _run(db.doc('staff/${a.email}').update({'active': v}),
                        v ? 'تم تفعيل الحساب ✓' : 'تم إيقاف الحساب');
                  },
                ),
                IconButton(
                  tooltip: 'إعادة تعيين كلمة المرور',
                  icon: const Icon(Icons.lock_reset_rounded, color: kMute),
                  onPressed: () async {
                    final ok = await confirmDlg(context, 'إعادة تعيين',
                        'هيتبعت رابط إعادة تعيين كلمة المرور على ${a.email}.',
                        ok: 'إرسال');
                    if (!ok) return;
                    try {
                      await FirebaseAuth.instance.sendPasswordResetEmail(email: a.email);
                    } catch (_) {}
                    if (mounted) toast(context, 'اتبعت رابط إعادة التعيين ✓');
                  },
                ),
                IconButton(
                  tooltip: 'حذف',
                  icon: const Icon(Icons.delete_outline_rounded, color: kBad),
                  onPressed: () async {
                    final ok = await confirmDlg(context, 'حذف الحساب',
                        'هيتشال «${a.name}» من قايمة الموظفين.',
                        ok: 'حذف', danger: true);
                    if (ok) _run(db.doc('staff/${a.email}').delete(), 'تم حذف الحساب');
                  },
                ),
              ],
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _sheet(Staff? a) async {
    final res = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: const AnimationStyle(
          duration: Duration(milliseconds: 420),
          reverseDuration: Duration(milliseconds: 260),
          curve: Curves.easeOutQuart,
          reverseCurve: Curves.easeInCubic),
            isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: StaffSheet(existing: a, me: widget.me, all: widget.store.list),
      ),
    );
    if (res != null && mounted) toast(context, res);
  }
}

class StaffSheet extends StatefulWidget {
  final Staff? existing;
  final Staff me;
  final List<Staff> all;
  const StaffSheet({super.key, this.existing, required this.me, required this.all});
  @override
  State<StaffSheet> createState() => _StaffSheetState();
}

class _StaffSheetState extends State<StaffSheet> {
  late final TextEditingController _name, _email;
  String role = '';
  Set<String> brs = {};
  Map<String, bool> perms = {};
  bool _busy = false;
  String? _err;

  bool get isNew => widget.existing == null;
  bool get allB => brs.contains('*');

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _name = TextEditingController(text: a?.name ?? '');
    _email = TextEditingController(text: a?.email ?? '');
    role = (a != null && a.role != 'owner') ? a.role : '';
    brs = {...?a?.branches};
    perms = {for (final p in permList) p[0]: a?.perms[p[0]] == true};
  }

  void _setRole(String k) {
    role = k;
    perms = {for (final p in permList) p[0]: roles[k]!.perms.contains(p[0])};
  }

  Future<void> _save() async {
    final em = _email.text.trim().toLowerCase();
    if (isNew && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(em)) {
      setState(() => _err = 'اكتب بريد إلكتروني صحيح');
      return;
    }
    if (isNew && widget.all.any((x) => x.email == em)) {
      setState(() => _err = 'البريد ده مضاف قبل كده');
      return;
    }
    if (role.isEmpty) {
      setState(() => _err = 'اختر الوظيفة');
      return;
    }
    if (brs.isEmpty) {
      setState(() => _err = 'اختر فرع واحد على الأقل');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final now = DateTime.now().millisecondsSinceEpoch;
    final name = _name.text.trim().isEmpty ? em : _name.text.trim();
    final doc = <String, dynamic>{
      if (isNew) 'createdAt': now,
      if (isNew) 'status': 'pending',
      'email': isNew ? em : widget.existing!.email,
      'n': name,
      'role': role,
      'jt': role,
      'perms': perms,
      'branches': brs.toList(),
      'active': widget.existing?.active ?? true,
      'by': widget.me.email,
    };
    try {
      final b = db.batch();
      b.set(db.doc('staff/${doc['email']}'), doc, SetOptions(merge: true));
      if (isNew) b.set(db.doc('invites/$em'), {'n': name, 'r': role, 'at': now});
      await b.commit();
      if (mounted) {
        Navigator.pop(context,
            isNew ? 'تمت الإضافة ✓ — الموظف يسجّل من رابط الدعوة في الموقع' : 'تم الحفظ ✓');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = 'تعذر الحفظ — راجع قواعد Firestore';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(isNew ? 'إضافة حساب' : 'تعديل الحساب', style: T(20, w: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(
                controller: _name,
                style: T(15),
                decoration: const InputDecoration(labelText: 'الاسم')),
            const SizedBox(height: 10),
            TextField(
              controller: _email,
              enabled: isNew,
              style: T(15),
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
            ),
            const SizedBox(height: 16),
            Text('الوظيفة', style: T(15, w: FontWeight.w800)),
            Text('اختار الوظيفة وهتتحدد صلاحياتها الافتراضية تلقائيًا',
                style: T(12, c: kMute, w: FontWeight.w500)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in roles.entries.where((e) => e.key != 'owner'))
                GestureDetector(
                  onTap: () {
                    tap();
                    setState(() => _setRole(e.key));
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: (MediaQuery.of(context).size.width - 40 - 8) / 2,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: role == e.key ? e.value.color.withValues(alpha: .1) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: role == e.key ? e.value.color : kLine,
                          width: role == e.key ? 1.8 : 1),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.value.name, style: T(14, w: FontWeight.w800, c: e.value.color)),
                      Text(e.value.desc,
                          style: T(11, c: kMute, w: FontWeight.w500),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text('الفروع المسموح بها', style: T(15, w: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _bch('كل الفروع', null, allB, () => setState(() {
                    brs = allB ? {} : {'*'};
                  })),
              for (final b in branches)
                _bch(b.name, b.id, allB || brs.contains(b.id), () {
                  if (allB) return;
                  setState(() => brs.contains(b.id) ? brs.remove(b.id) : brs.add(b.id));
                }),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text('الصلاحيات', style: T(15, w: FontWeight.w800))),
              if (role.isNotEmpty)
                TextButton(
                    onPressed: () => setState(() => _setRole(role)),
                    child: Text('الافتراضي', style: T(13, c: kRed, w: FontWeight.w800))),
            ]),
            for (final p in permList)
              SwitchTile(p[1], p[2], perms[p[0]] == true,
                  (v) => setState(() => perms[p[0]] = v)),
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
            const SizedBox(height: 16),
            GradButton(isNew ? 'إضافة' : 'حفظ',
                icon: Icons.check_rounded, busy: _busy, onTap: _save),
          ],
        ),
      ),
    );
  }

  Widget _bch(String t, String? logo, bool on, VoidCallback f) => GestureDetector(
        onTap: () {
          tap();
          f();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: on ? kRed : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? kRed : kLine),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (logo != null) ...[
              branchLogo(logo, size: 24),
              const SizedBox(width: 6),
            ] else if (on) ...[
              const Icon(Icons.check_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 4),
            ],
            Text(t, style: T(13, w: FontWeight.w700, c: on ? Colors.white : kInk)),
          ]),
        ),
      );
}
