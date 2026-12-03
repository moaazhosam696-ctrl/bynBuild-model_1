import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

const kRepo = String.fromEnvironment('REPO');

class Updater {
  static bool _checked = false;

  static void _snack(BuildContext c, String t) {
    if (!c.mounted) return;
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(t)));
  }

  static Future<void> check(BuildContext context, {bool manual = false}) async {
    if (!manual && _checked) return;
    if (kRepo.isEmpty) {
      if (manual) _snack(context, 'فحص التحديثات غير مفعّل في هذا البناء');
      return;
    }
    _checked = true;
    try {
      final info = await PackageInfo.fromPlatform();
      final current = int.tryParse(info.buildNumber) ?? 0;
      final r = await http
          .get(Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'),
              headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) {
        if (manual) _snack(context, 'تعذّر فحص التحديثات (${r.statusCode})');
        return;
      }
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final tag = (j['tag_name'] ?? '').toString();
      final latest = int.tryParse(RegExp(r'\d+').stringMatch(tag) ?? '') ?? 0;
      if (latest <= current) {
        if (manual) _snack(context, 'أنت على آخر إصدار (${info.buildNumber})');
        return;
      }
      final assets = (j['assets'] as List?) ?? [];
      String? url;
      for (final a in assets) {
        if (a['name'].toString().toLowerCase().endsWith('.apk')) {
          url = a['browser_download_url'].toString();
          break;
        }
      }
      if (url == null || !context.mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => _UpdateDialog(url: url!, version: latest),
      );
    } catch (_) {
      if (manual) _snack(context, 'تعذّر فحص التحديثات، تحقق من الإنترنت');
    }
  }
}

class _UpdateDialog extends StatefulWidget {
  final String url;
  final int version;
  const _UpdateDialog({required this.url, required this.version});
  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double p = 0;
  String? err;
  bool cancelled = false;
  File? ready;
  http.Client? client;

  @override
  void initState() {
    super.initState();
    _go();
  }

  @override
  void dispose() {
    client?.close();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() {
      err = null;
      p = 0;
    });
    try {
      if (ready == null) {
        client = http.Client();
        final res = await client!.send(http.Request('GET', Uri.parse(widget.url))).timeout(const Duration(seconds: 40));
        if (res.statusCode != 200) throw Exception('فشل تنزيل التحديث (${res.statusCode})');
        final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
        final dir = Directory('${base.path}/updates');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final file = File('${dir.path}/update_${widget.version}.apk');
        final sink = file.openWrite();
        final total = res.contentLength ?? 0;
        var got = 0;
        try {
          await for (final chunk in res.stream) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0 && mounted) setState(() => p = got / total);
          }
        } finally {
          await sink.close();
        }
        ready = file;
      }
      if (!mounted || cancelled) return;
      final r = await OpenFilex.open(ready!.path, type: 'application/vnd.android.package-archive');
      if (!mounted) return;
      if (r.type == ResultType.done) {
        Navigator.pop(context);
      } else if (r.type == ResultType.permissionDenied) {
        setState(() => err = 'اسمح للتطبيق بتثبيت التطبيقات من الإعدادات، ثم ارجع واضغط «إعادة المحاولة».');
      } else {
        setState(() => err = 'تعذّر بدء التثبيت: ${r.message}');
      }
    } catch (e) {
      if (!mounted || cancelled) return;
      final net = e is SocketException || e is http.ClientException || e is TimeoutException;
      setState(() => err = net ? 'تعذّر تنزيل التحديث، تحقق من الإنترنت.' : e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تحديث جديد'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(err ?? (ready != null ? 'جارٍ فتح شاشة التثبيت…' : 'جارٍ تنزيل الإصدار ${widget.version}…')),
        if (err == null) ...[
          const SizedBox(height: 14),
          LinearProgressIndicator(value: ready != null ? null : (p > 0 ? p : null)),
          const SizedBox(height: 10),
          const Text('بعد انتهاء التثبيت اضغط «فتح» في شاشة التثبيت.', style: TextStyle(fontSize: 12)),
        ],
      ]),
      actions: [
        TextButton(
          onPressed: () {
            cancelled = true;
            client?.close();
            Navigator.pop(context);
          },
          child: const Text('لاحقًا'),
        ),
        if (err != null) TextButton(onPressed: _go, child: const Text('إعادة المحاولة')),
      ],
    );
  }
}
