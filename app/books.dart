import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'library.dart';
import 'quran.dart' show norm;
import 'theme.dart';

class Book {
  final String id, title, author, year, subject, desc;
  final int downloads;
  double score = 0;
  Book(this.id, this.title, this.author, this.year, this.subject, this.desc, this.downloads);
}

String _s(dynamic v) {
  if (v == null) return '';
  if (v is List) return v.map((e) => e.toString()).join('، ');
  return v.toString();
}

const _stop = {
  'في', 'من', 'عن', 'على', 'الى', 'إلى', 'او', 'أو', 'ثم', 'هذا', 'هذه', 'كتاب', 'كتب', 'حول', 'ما', 'هو', 'هي',
  'the', 'of', 'and', 'a', 'an', 'in', 'on', 'for', 'to', 'book', 'books'
};

String _clean(String t) => t.replaceAll(RegExp(r'[+\-&|!(){}\[\]^"~*?:\\/]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

List<String> _terms(String clean) {
  final all = clean.split(' ').where((w) => w.isNotEmpty).toList();
  final f = all.where((w) => !_stop.contains(w) && !_stop.contains(w.toLowerCase())).toList();
  return (f.isEmpty ? all : f).take(6).toList();
}

double _score(Book b, String phrase, List<String> terms) {
  final t = norm(b.title).toLowerCase();
  final s = norm(b.subject).toLowerCase();
  final d = norm(b.desc).toLowerCase();
  final a = norm(b.author).toLowerCase();
  final p = norm(phrase).toLowerCase();
  double sc = 0;
  if (t == p) {
    sc += 200;
  } else if (t.contains(p)) {
    sc += 100;
  }
  var tm = 0;
  for (final w in terms) {
    final nw = norm(w).toLowerCase();
    if (t.contains(nw)) {
      sc += 20;
      tm++;
    }
    if (s.contains(nw)) sc += 8;
    if (a.contains(nw)) sc += 6;
    if (d.contains(nw)) sc += 3;
  }
  if (terms.isNotEmpty && tm == terms.length) sc += 40;
  return sc + math.log(b.downloads + 1) * 2;
}

class BooksPage extends StatefulWidget {
  const BooksPage({super.key});
  @override
  State<BooksPage> createState() => _BooksPageState();
}

class _BooksPageState extends State<BooksPage> {
  final ctrl = TextEditingController();
  bool loading = false, arabicOnly = true, byDownloads = false;
  String? error;
  List<Book> raw = [];
  final Map<String, double> progress = {};

  List<Book> get shown {
    final l = [...raw];
    if (byDownloads) {
      l.sort((a, b) => b.downloads.compareTo(a.downloads));
    } else {
      l.sort((a, b) => b.score.compareTo(a.score));
    }
    return l.take(50).toList();
  }

  String _err(Object e) {
    if (e is SocketException || e is http.ClientException) return 'لا يوجد اتصال بالإنترنت، تحقق من الشبكة وحاول مجددًا.';
    if (e is TimeoutException) return 'انتهت مهلة الاتصال، حاول مرة أخرى.';
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<List<Map<String, dynamic>>> _query(String q) async {
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': q,
      'fl[]': ['identifier', 'title', 'creator', 'year', 'downloads', 'subject', 'description'],
      'rows': '50',
      'output': 'json',
    });
    final r = await http.get(uri).timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw Exception('تعذّر البحث حاليًا (${r.statusCode})');
    final docs = (jsonDecode(utf8.decode(r.bodyBytes))['response']['docs'] as List?) ?? [];
    return docs.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, Map<String, dynamic>>> _run(String phrase, List<String> terms, bool pdfOnly) async {
    var tail = ' AND mediatype:texts';
    if (arabicOnly) tail += ' AND language:(Arabic OR ara)';
    if (pdfOnly) tail += ' AND format:(PDF)';
    final and = '(${terms.join(' AND ')})';
    final or = '(${terms.join(' OR ')})';
    final queries = [
      'title:("$phrase")$tail',
      '(title:$and OR subject:$and OR creator:$and)$tail',
      '(title:$or OR subject:$or OR description:$or)$tail',
    ];
    Object? lastErr;
    var failed = 0;
    final results = await Future.wait(queries.map((q) async {
      try {
        return await _query(q);
      } catch (e) {
        failed++;
        lastErr = e;
        return <Map<String, dynamic>>[];
      }
    }));
    if (failed == queries.length && lastErr != null) throw lastErr!;
    final merged = <String, Map<String, dynamic>>{};
    for (final l in results) {
      for (final d in l) {
        final id = _s(d['identifier']);
        if (id.isNotEmpty) merged.putIfAbsent(id, () => d);
      }
    }
    return merged;
  }

  Future<void> search() async {
    final phrase = _clean(ctrl.text);
    if (phrase.isEmpty) return;
    final terms = _terms(phrase);
    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      error = null;
      raw = [];
    });
    try {
      var merged = await _run(phrase, terms, true);
      if (merged.isEmpty) merged = await _run(phrase, terms, false);
      final list = merged.values.map((d) {
        final desc = _s(d['description']);
        final b = Book(
          _s(d['identifier']),
          _s(d['title']).isEmpty ? _s(d['identifier']) : _s(d['title']),
          _s(d['creator']),
          _s(d['year']),
          _s(d['subject']),
          desc.length > 600 ? desc.substring(0, 600) : desc,
          int.tryParse(_s(d['downloads'])) ?? 0,
        );
        b.score = _score(b, phrase, terms);
        return b;
      }).toList();
      if (!mounted) return;
      setState(() {
        raw = list;
        if (list.isEmpty) error = 'لا توجد نتائج. جرّب كلمات أخرى أو ألغِ خيار «عربي فقط».';
      });
    } catch (e) {
      if (mounted) setState(() => error = _err(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _msg(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> download(Book b) async {
    if (progress.containsKey(b.id)) return;
    setState(() => progress[b.id] = 0);
    try {
      final m = await http
          .get(Uri.parse('https://archive.org/metadata/${b.id}'))
          .timeout(const Duration(seconds: 25));
      if (m.statusCode != 200) throw Exception('تعذّر جلب بيانات الكتاب');
      final files = (jsonDecode(utf8.decode(m.bodyBytes))['files'] as List?) ?? [];
      final pdfs = files.where((f) => _s(f['name']).toLowerCase().endsWith('.pdf')).toList();
      if (pdfs.isEmpty) throw Exception('لا يتوفر ملف PDF لهذا الكتاب');
      final pick = pdfs.firstWhere(
        (f) => _s(f['format']).toLowerCase() == 'text pdf',
        orElse: () {
          pdfs.sort((a, b) => (int.tryParse(_s(b['size'])) ?? 0).compareTo(int.tryParse(_s(a['size'])) ?? 0));
          return pdfs.first;
        },
      );
      final url = Uri.https('archive.org', '/download/${b.id}/${_s(pick['name'])}');
      final client = http.Client();
      try {
        final res = await client.send(http.Request('GET', url)).timeout(const Duration(seconds: 40));
        if (res.statusCode != 200) throw Exception('فشل التحميل (${res.statusCode})');
        final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
        final dir = Directory('${base.path}/books');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        var name = b.title.replaceAll(RegExp(r'[\\/:*?"<>|\n\r]'), '_').trim();
        if (name.length > 50) name = name.substring(0, 50);
        final file = File('${dir.path}/${name}_${b.id}.pdf'.replaceAll(RegExp(r'\s+'), '_'));
        final sink = file.openWrite();
        final total = res.contentLength ?? 0;
        var got = 0;
        try {
          await for (final chunk in res.stream) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0 && mounted) setState(() => progress[b.id] = got / total);
          }
        } finally {
          await sink.close();
        }
        final lb = LibBook(b.id, b.title, b.author, b.year, file.path, got, DateTime.now().millisecondsSinceEpoch);
        await Library.i.add(lb);
        if (!mounted) return;
        _msg('تم الحفظ في مكتبتك');
        await openBook(context, lb);
      } finally {
        client.close();
      }
    } catch (e) {
      if (mounted) _msg(_err(e));
    } finally {
      if (mounted) setState(() => progress.remove(b.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = shown;
    return Scaffold(
      body: Column(children: [
        const Header('البحث عن الكتب', 'ابحث بالعنوان أو اسم المؤلف أو الفكرة'),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: ctrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => search(),
            decoration: InputDecoration(
              hintText: 'عنوان الكتاب أو فكرته الرئيسية',
              filled: true,
              fillColor: paper,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: goldSoft),
              ),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(icon: const Icon(Icons.arrow_back), onPressed: search),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(spacing: 8, children: [
              FilterChip(
                label: const Text('عربي فقط'),
                selected: arabicOnly,
                onSelected: (v) => setState(() => arabicOnly = v),
              ),
              ChoiceChip(
                label: const Text('الأنسب'),
                selected: !byDownloads,
                onSelected: (_) => setState(() => byDownloads = false),
              ),
              ChoiceChip(
                label: const Text('الأكثر تحميلًا'),
                selected: byDownloads,
                onSelected: (_) => setState(() => byDownloads = true),
              ),
            ]),
          ),
        ),
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(error!, textAlign: TextAlign.center, style: TextStyle(color: cs.error, fontSize: 16)),
                      ),
                    )
                  : list.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('ابحث عن أي كتاب ثم حمّله، وسيُحفظ في مكتبتك', textAlign: TextAlign.center),
                          ),
                        )
                      : ListenableBuilder(
                          listenable: Library.i,
                          builder: (c, _) => ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: list.length,
                            itemBuilder: (c, i) {
                              final b = list[i];
                              final p = progress[b.id];
                              final lib = Library.i.get(b.id);
                              final sub = [b.author, b.year].where((e) => e.isNotEmpty).join(' • ');
                              return Card(
                                color: paper,
                                shape: cardShape(),
                                child: ListTile(
                                  title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                                  subtitle: p != null
                                      ? Padding(
                                          padding: const EdgeInsets.only(top: 6),
                                          child: LinearProgressIndicator(value: p > 0 ? p : null),
                                        )
                                      : (sub.isEmpty ? null : Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  trailing: p != null
                                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                                      : lib != null
                                          ? IconButton(
                                              tooltip: 'محفوظ في مكتبتك، اضغط للفتح',
                                              icon: const Icon(Icons.check_circle, color: green),
                                              onPressed: () => openBook(context, lib),
                                            )
                                          : IconButton(
                                              tooltip: 'تحميل وحفظ في المكتبة',
                                              icon: const Icon(Icons.download),
                                              onPressed: () => download(b),
                                            ),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}
