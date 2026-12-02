import 'package:animations/animations.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'firebase_options.dart';
import 'screens/shell.dart';
import 'theme.dart';
import 'ui.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const TargetAdminApp());
}

class TargetAdminApp extends StatelessWidget {
  const TargetAdminApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'لوحة التحكم',
      theme: buildTheme(),
      scrollBehavior: const _SmoothScroll(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const UpdateGate(child: AuthGate()),
    );
  }
}

/// سكرول ناعم (ارتداد iOS) في كل التطبيق وبدون وميض الحافة.
class _SmoothScroll extends MaterialScrollBehavior {
  const _SmoothScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Splash();
        final u = snap.data;
        return PageTransitionSwitcher(
          duration: const Duration(milliseconds: 550),
          transitionBuilder: (child, a, sa) => FadeThroughTransition(
            animation: a,
            secondaryAnimation: sa,
            fillColor: kBg,
            child: child,
          ),
          child: u == null
              ? const LoginPage(key: ValueKey('login'))
              : StaffGate(key: ValueKey(u.uid), user: u),
        );
      },
    );
  }
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kSide,
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .6, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (_, v, c) => Transform.scale(scale: v, child: c),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Image.asset('assets/icon/icon.png', width: 92, height: 92),
            ),
          ),
        ),
      );
}

// ───────────────────────── تسجيل الدخول ─────────────────────────

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false, _hide = true;
  String? _err;

  Future<void> _login() async {
    final e = _email.text.trim().toLowerCase();
    if (e.isEmpty || _pass.text.isEmpty) {
      setState(() => _err = 'اكتب الإيميل وكلمة المرور');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: e, password: _pass.text);
    } on FirebaseAuthException catch (x) {
      const m = {
        'invalid-credential': 'الإيميل أو كلمة المرور غير صحيحة',
        'wrong-password': 'الإيميل أو كلمة المرور غير صحيحة',
        'user-not-found': 'الإيميل أو كلمة المرور غير صحيحة',
        'invalid-email': 'الإيميل غير صالح',
        'too-many-requests': 'محاولات كتير — استنى شوية وجرّب تاني',
        'network-request-failed': 'مفيش اتصال بالإنترنت',
        'user-disabled': 'الحساب موقوف',
      };
      HapticFeedback.heavyImpact();
      setState(() => _err = m[x.code] ?? 'تعذر تسجيل الدخول (${x.code})');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final e = _email.text.trim().toLowerCase();
    if (e.isEmpty) {
      setState(() => _err = 'اكتب الإيميل الأول وبعدين اضغط «نسيت كلمة المرور»');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: e);
    } catch (_) {}
    if (mounted) toast(context, 'لو الإيميل مسجّل هيوصلك رابط إعادة التعيين');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kSide,
      body: Stack(children: [
        Positioned(
          top: -120,
          left: -80,
          child: Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                kRed.withValues(alpha: .55),
                kRed.withValues(alpha: 0),
              ]),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Reveal(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            boxShadow: [
                              BoxShadow(
                                  color: kRed.withValues(alpha: .45),
                                  blurRadius: 30,
                                  offset: const Offset(0, 10))
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Image.asset('assets/icon/icon.png',
                                width: 88, height: 88),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text('لوحة التحكم',
                          textAlign: TextAlign.center,
                          style: T(28, w: FontWeight.w800, c: Colors.white)),
                      const SizedBox(height: 4),
                      Text('سجّل الدخول بحساب الموظف',
                          textAlign: TextAlign.center,
                          style: T(14, c: Colors.white60, w: FontWeight.w500)),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              style: T(15),
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                  labelText: 'الإيميل',
                                  prefixIcon: Icon(Icons.mail_outline_rounded)),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _pass,
                              obscureText: _hide,
                              textDirection: TextDirection.ltr,
                              style: T(15),
                              onSubmitted: (_) => _login(),
                              decoration: InputDecoration(
                                labelText: 'كلمة المرور',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(_hide
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined),
                                  onPressed: () => setState(() => _hide = !_hide),
                                ),
                              ),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 250),
                              child: _err == null
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                            color: kBadBg,
                                            borderRadius: BorderRadius.circular(12)),
                                        child: Text(_err!, style: T(13, c: kBad)),
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 18),
                            Center(
                                child: SizedBox(
                                    width: double.infinity,
                                    child: GradButton('دخول',
                                        icon: Icons.login_rounded,
                                        busy: _busy,
                                        onTap: _login))),
                            const SizedBox(height: 6),
                            TextButton(
                                onPressed: _reset,
                                child: Text('نسيت كلمة المرور؟',
                                    style: T(13.5, c: kRed, w: FontWeight.w700))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ───────────────────────── بوابة الموظف ─────────────────────────

class StaffGate extends StatelessWidget {
  final User user;
  const StaffGate({super.key, required this.user});

  Widget _msg(String t, String s) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const IconBox(Icons.lock_outline_rounded,
                  fg: kRed, bg: kBadBg, size: 72),
              const SizedBox(height: 16),
              Text(t,
                  textAlign: TextAlign.center, style: T(20, w: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(s, textAlign: TextAlign.center, style: T(14, c: kMute, h: 1.7)),
              const SizedBox(height: 22),
              GhostButton('تسجيل الخروج',
                  icon: Icons.logout_rounded,
                  onTap: () => FirebaseAuth.instance.signOut()),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final em = (user.email ?? '').toLowerCase();
    final ref = FirebaseFirestore.instance.doc('staff/$em');
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return _msg('تعذر قراءة حسابك',
              'اتأكد من الاتصال، ومن إن قواعد Firestore بتسمح بقراءة حسابك.');
        }
        if (!snap.hasData) return const Splash();
        final doc = snap.data!;
        if (!doc.exists) {
          if (em == superEmail) {
            ref.set({
              'email': em,
              'n': 'المالك',
              'role': 'owner',
              'perms': {},
              'branches': ['*'],
              'active': true,
              'status': 'active',
              'createdAt': DateTime.now().millisecondsSinceEpoch,
            });
            return const Splash();
          }
          return _msg('الحساب غير مسجّل كموظف',
              'اطلب من الأدمن يضيف الإيميل $em من لوحة الحسابات.');
        }
        final d = doc.data()!;
        final status = (d['status'] as String?) ?? 'active';
        if (d['active'] == false) {
          return _msg('الحساب موقوف', 'تواصل مع الأدمن لتفعيله.');
        }
        if (em != superEmail && status != 'active') {
          return _msg('الحساب مش مفعّل لسه',
              'لسه في انتظار موافقة الأدمن. هتقدر تدخل أول ما يتفعّل.');
        }
        return Shell(staff: Staff.fromDoc(d, em));
      },
    );
  }
}
