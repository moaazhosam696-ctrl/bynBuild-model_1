import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth.dart';
import 'library.dart';
import 'theme.dart';
import 'update.dart';

const adminEmail = 'moaazhosam6@gmail.com';
const _passHash = 'db0b5c367ee0929c0a57121c2c85bcc4efd8aeb1245c29d22144273ea7433484';
bool _unlocked = false;

class AdminPage extends StatefulWidget {
  final Widget? next;
  const AdminPage({super.key, this.next});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final pass = TextEditingController();
  bool hide = true, loading = false;
  String? passErr, relErr;
  PackageInfo? info;
  List<Map<String, dynamic>> releases = [];
  int updBytes = 0;

  @override
  void initState() {
    super.initState();
    if (_unlocked) _load();
  }

  @override
  void dispose() {
    pass.dispose();
    super.dispose();
  }

  void _unlock() {
    final h = sha256.convert(utf8.encode(pass.text)).toString();
    if (h == _passHash) {
      setState(() {
        _unlocked = true;
        passErr = null;
      });
      _load();
    } else {
      setState(() => passErr = 'كلمة المرور غير صحيحة.');
    }
  }

  Future<Directory> _updDir() async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    return Directory('${base.path}/updates');
  }

  Future<int> _updSize() async {
    try {
      final d = await _updDir();
      if (!d.existsSync()) return 0;
      var t = 0;
      for (final f in d.listSync()) {
        if (f is File) t += f.lengthSync();
      }
      return t;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      relErr = null;
    });
    try {
      info = await PackageInfo.fromPlatform();
    } catch (_) {}
    try {
      if (kRepo.isEmpty) {
        relErr = 'غير مفعّل في هذا البناء.';
      } else {
        final r = await http
            .get(Uri.parse('https://api.github.com/repos/$kRepo/releases?per_page=5'),
                headers: {'Accept': 'application/vnd.github+json'})
            .timeout(const Duration(seconds: 15));
        if (r.statusCode == 200) {
          releases = (jsonDecode(utf8.decode(r.bodyBytes)) as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          if (releases.isEmpty) relErr = 'لا توجد إصدارات منشورة بعد.';
        } else {
          relErr = 'تعذّر جلب الإصدارات (${r.statusCode}). تأكد أن المستودع عام.';
        }
      }
    } catch (_) {
      relErr = 'تعذّر جلب الإصدارات، تحقق من الإنترنت.';
    }
    updBytes = await _updSize();
    if (mounted) setState(() => loading = false);
  }

  void _msg(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<bool> _confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('تأكيد'),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد')),
          ],
        ),
      ) ??
      false;

  Future<void> _deleteBooks() async {
    if (!await _confirm('سيتم حذف جميع الكتب المحفوظة في المكتبة من الجهاز.')) return;
    await Library.i.removeAll();
    _msg('تم حذف الكتب');
  }

  Future<void> _clearUpdates() async {
    try {
      final d = await _updDir();
      if (d.existsSync()) d.deleteSync(recursive: true);
    } catch (_) {}
    updBytes = await _updSize();
    if (mounted) setState(() {});
    _msg('تم مسح ملفات التحديثات');
  }

  Future<void> _resetReading() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove('last_surah');
      await p.remove('quran_font');
      _msg('تمت إعادة ضبط موضع القراءة وحجم الخط');
    } catch (_) {
      _msg('تعذّرت إعادة الضبط');
    }
  }

  void _enter() {
    if (widget.next != null) goNext(context, widget.next!);
  }

  Widget _card(String title, List<Widget> children) => Card(
        color: paper,
        shape: cardShape(),
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: amiri(20, weight: FontWeight.bold, color: deepGreen, height: 1.4)),
            const Divider(color: goldSoft),
            ...children,
          ]),
        ),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$k: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(v)),
        ]),
      );

  Widget _lock() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock, size: 48, color: green),
            const SizedBox(height: 12),
            const Text('أدخل كلمة مرور المسؤول', style: TextStyle(fontSize: 17)),
            const SizedBox(height: 16),
            TextField(
              controller: pass,
              obscureText: hide,
              onSubmitted: (_) => _unlock(),
              decoration: InputDecoration(
                labelText: 'كلمة المرور',
                errorText: passErr,
                filled: true,
                fillColor: paper,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                suffixIcon: IconButton(
                  icon: Icon(hide ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => hide = !hide),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: green),
                onPressed: _unlock,
                child: const Text('دخول'),
              ),
            ),
            if (widget.next != null)
              TextButton(onPressed: _enter, child: const Text('الانتقال إلى التطبيق')),
          ]),
        ),
      );

  Widget _panel() {
    final u = Auth.user;
    return ListView(padding: const EdgeInsets.all(12), children: [
      _card('الحساب', [
        _row('الاسم', u?.displayName ?? '-'),
        _row('البريد', u?.email ?? '-'),
        _row('الصلاحية', 'مسؤول'),
      ]),
      _card('التطبيق', [
        _row('الإصدار', info == null ? '-' : '${info!.version} (بناء ${info!.buildNumber})'),
        _row('المستودع', kRepo.isEmpty ? 'غير محدد' : kRepo),
      ]),
      _card('التحديثات', [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: green),
            onPressed: () => Updater.check(context, manual: true),
            icon: const Icon(Icons.system_update),
            label: const Text('فحص التحديثات الآن'),
          ),
        ),
        const SizedBox(height: 10),
        if (loading)
          const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator()))
        else if (relErr != null)
          Text(relErr!, style: const TextStyle(color: Colors.black54))
        else
          for (final r in releases)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.new_releases, color: gold),
              title: Text((r['tag_name'] ?? '').toString()),
              subtitle: Text([
                (r['published_at'] ?? '').toString().split('T').first,
                if ((r['assets'] as List?)?.isNotEmpty ?? false)
                  fmtSize(int.tryParse('${(r['assets'] as List).first['size']}') ?? 0),
              ].where((e) => e.isNotEmpty).join(' • ')),
            ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
        ),
      ]),
      ListenableBuilder(
        listenable: Library.i,
        builder: (c, _) {
          final total = Library.i.books.fold<int>(0, (a, b) => a + b.size);
          return _card('التخزين والبيانات', [
            _row('الكتب المحفوظة', '${Library.i.books.length} (${fmtSize(total).isEmpty ? '0' : fmtSize(total)})'),
            _row('ملفات التحديثات', updBytes == 0 ? '0' : fmtSize(updBytes)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(onPressed: _deleteBooks, icon: const Icon(Icons.delete_sweep), label: const Text('حذف كل الكتب')),
              OutlinedButton.icon(onPressed: _clearUpdates, icon: const Icon(Icons.cleaning_services), label: const Text('مسح ملفات التحديثات')),
              OutlinedButton.icon(onPressed: _resetReading, icon: const Icon(Icons.restart_alt), label: const Text('إعادة ضبط القراءة')),
            ]),
          ]);
        },
      ),
      if (widget.next != null)
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: deepGreen),
            onPressed: _enter,
            icon: const Icon(Icons.arrow_back),
            label: const Text('الانتقال إلى التطبيق'),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.next == null ? AppBar(title: const Text('لوحة التحكم')) : null,
      body: Column(children: [
        if (widget.next != null) const Header('لوحة التحكم', 'مرحبًا أيها المسؤول'),
        Expanded(child: _unlocked ? _panel() : _lock()),
      ]),
    );
  }
}
