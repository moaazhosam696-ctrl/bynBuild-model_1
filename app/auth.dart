import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin.dart';
import 'theme.dart';

class Auth {
  static final GoogleSignIn g = GoogleSignIn(scopes: ['email']);
  static GoogleSignInAccount? user;
  static bool get isAdmin => (user?.email ?? '').toLowerCase() == adminEmail;

  static Future<void> signOut() async {
    try {
      await g.signOut();
    } catch (_) {}
    user = null;
    try {
      (await SharedPreferences.getInstance()).remove('guest');
    } catch (_) {}
  }
}

void goNext(BuildContext context, Widget next) {
  Navigator.of(context).pushReplacement(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 500),
    pageBuilder: (_, __, ___) => next,
    transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
  ));
}

class AuthGate extends StatefulWidget {
  final Widget next;
  const AuthGate({super.key, required this.next});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool checking = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('guest') == true) {
        _done();
        return;
      }
      final u = await Auth.g.signInSilently().timeout(const Duration(seconds: 8));
      if (u != null) {
        Auth.user = u;
        _done();
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => checking = false);
  }

  void _done() {
    if (mounted) goNext(context, Auth.isAdmin ? AdminPage(next: widget.next) : widget.next);
  }

  @override
  Widget build(BuildContext context) {
    if (checking) {
      return const Scaffold(
        backgroundColor: green,
        body: Center(child: CircularProgressIndicator(color: gold)),
      );
    }
    return LoginPage(onDone: _done);
  }
}

class LoginPage extends StatefulWidget {
  final VoidCallback onDone;
  const LoginPage({super.key, required this.onDone});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool busy = false;
  String? error;

  Future<void> _signIn() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final u = await Auth.g.signIn();
      if (u == null) {
        if (mounted) setState(() => error = 'تم إلغاء تسجيل الدخول.');
      } else {
        Auth.user = u;
        widget.onDone();
        return;
      }
    } on PlatformException catch (e) {
      final c = '${e.code} ${e.message}'.toLowerCase();
      String m;
      if (c.contains('network')) {
        m = 'لا يوجد اتصال بالإنترنت، تحقق من الشبكة وحاول مجددًا.';
      } else if (c.contains('sign_in_failed') || c.contains('10') || c.contains('12500')) {
        m = 'تعذّر تسجيل الدخول: تأكد من ضبط مفتاح OAuth في Google Cloud (اسم الحزمة وبصمة SHA-1).';
      } else {
        m = 'تعذّر تسجيل الدخول، حاول مرة أخرى.';
      }
      if (mounted) setState(() => error = m);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر تسجيل الدخول، حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _guest() async {
    try {
      (await SharedPreferences.getInstance()).setBool('guest', true);
    } catch (_) {}
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [green, deepGreen]),
        ),
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: PatternPainter())),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x22FFFFFF),
                      border: Border.all(color: gold, width: 3),
                    ),
                    child: const Icon(Icons.mosque, size: 70, color: gold),
                  ),
                  const SizedBox(height: 24),
                  Text(bismillah, textAlign: TextAlign.center, style: quranStyle(22, color: gold, height: 1.8)),
                  const SizedBox(height: 8),
                  Text('مرحبًا بك', style: amiri(36, weight: FontWeight.bold, color: cream)),
                  const SizedBox(height: 4),
                  const Text('سجّل الدخول للمتابعة',
                      style: TextStyle(color: Color(0xCCFBF6E9), fontSize: 15)),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: paper,
                        foregroundColor: deepGreen,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                          side: const BorderSide(color: gold, width: 1.5),
                        ),
                      ),
                      onPressed: busy ? null : _signIn,
                      icon: busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('G', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF4285F4))),
                      label: const Text('تسجيل الدخول بحساب جوجل',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 14)),
                    ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: busy ? null : _guest,
                    child: const Text('المتابعة بدون تسجيل',
                        style: TextStyle(color: Color(0xCCFBF6E9), fontSize: 15)),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

Widget profileButton(BuildContext context, VoidCallback onLogout) {
  final u = Auth.user;
  return IconButton(
    tooltip: 'حسابي',
    onPressed: () => showModalBottomSheet(
      context: context,
      backgroundColor: paper,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: gold,
              foregroundImage: u?.photoUrl != null ? NetworkImage(u!.photoUrl!) : null,
              onForegroundImageError: (_, __) {},
              child: const Icon(Icons.person, size: 38, color: deepGreen),
            ),
            const SizedBox(height: 10),
            Text(u?.displayName ?? 'زائر', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            if (u != null) Text(u.email, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 16),
            if (Auth.isAdmin)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(c);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminPage()));
                    },
                    icon: const Icon(Icons.admin_panel_settings),
                    label: const Text('لوحة التحكم'),
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: green),
                onPressed: () async {
                  Navigator.pop(c);
                  await Auth.signOut();
                  onLogout();
                },
                icon: Icon(u != null ? Icons.logout : Icons.login),
                label: Text(u != null ? 'تسجيل الخروج' : 'تسجيل الدخول بجوجل'),
              ),
            ),
          ]),
        ),
      ),
    ),
    icon: CircleAvatar(
      radius: 16,
      backgroundColor: gold,
      foregroundImage: u?.photoUrl != null ? NetworkImage(u!.photoUrl!) : null,
      onForegroundImageError: (_, __) {},
      child: const Icon(Icons.person, size: 20, color: deepGreen),
    ),
  );
}
