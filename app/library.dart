import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';

class LibBook {
  final String id, title, author, year, path;
  final int size, ts;
  LibBook(this.id, this.title, this.author, this.year, this.path, this.size, this.ts);

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'author': author, 'year': year, 'path': path, 'size': size, 'ts': ts};

  factory LibBook.fromJson(Map<String, dynamic> j) => LibBook(
        j['id'] as String,
        j['title'] as String,
        (j['author'] ?? '') as String,
        (j['year'] ?? '') as String,
        j['path'] as String,
        (j['size'] ?? 0) as int,
        (j['ts'] ?? 0) as int,
      );

  bool get exists => File(path).existsSync();
}

class Library extends ChangeNotifier {
  Library._();
  static final Library i = Library._();
  List<LibBook> books = [];

  Future<void> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString('library');
      if (raw != null) {
        books = (jsonDecode(raw) as List).map((e) => LibBook.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance())
          .setString('library', jsonEncode(books.map((b) => b.toJson()).toList()));
    } catch (_) {}
  }

  LibBook? get(String id) {
    for (final b in books) {
      if (b.id == id && b.exists) return b;
    }
    return null;
  }

  Future<void> add(LibBook b) async {
    books.removeWhere((x) => x.id == b.id);
    books.insert(0, b);
    notifyListeners();
    await _save();
  }

  Future<void> remove(LibBook b) async {
    try {
      final f = File(b.path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
    books.removeWhere((x) => x.id == b.id);
    notifyListeners();
    await _save();
  }

  Future<void> removeAll() async {
    for (final b in books) {
      try {
        final f = File(b.path);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    books = [];
    notifyListeners();
    await _save();
  }
}

String fmtSize(int bytes) {
  if (bytes <= 0) return '';
  final mb = bytes / 1048576;
  return mb >= 1 ? '${mb.toStringAsFixed(1)} م.ب' : '${(bytes / 1024).toStringAsFixed(0)} ك.ب';
}

Future<void> openBook(BuildContext context, LibBook b) async {
  if (!b.exists) {
    await Library.i.remove(b);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('الملف غير موجود، تم حذفه من المكتبة')));
    }
    return;
  }
  final r = await OpenFilex.open(b.path);
  if (r.type != ResultType.done && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('لا يوجد تطبيق لفتح ملفات PDF على جهازك')));
  }
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String q = '';

  Future<void> _confirmDelete(LibBook b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف الكتاب'),
        content: Text('سيتم حذف «${b.title}» من المكتبة ومن جهازك.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) await Library.i.remove(b);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const Header('مكتبتي', 'كتبك المحفوظة على جهازك'),
        Expanded(
          child: ListenableBuilder(
            listenable: Library.i,
            builder: (c, _) {
              final all = Library.i.books;
              if (all.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('مكتبتك فارغة.\nحمّل كتابًا من تبويب «الكتب» وسيُحفظ هنا تلقائيًا.',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
                  ),
                );
              }
              final nq = q.trim().toLowerCase();
              final list = nq.isEmpty
                  ? all
                  : all.where((b) => '${b.title} ${b.author}'.toLowerCase().contains(nq)).toList();
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  TextField(
                    onChanged: (v) => setState(() => q = v),
                    decoration: InputDecoration(
                      hintText: 'ابحث في مكتبتك',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: paper,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: goldSoft),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final b in list)
                    Card(
                      color: paper,
                      shape: cardShape(),
                      child: ListTile(
                        leading: const Icon(Icons.picture_as_pdf, color: green, size: 32),
                        title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          [b.author, b.year, fmtSize(b.size)].where((e) => e.isNotEmpty).join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          tooltip: 'حذف',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmDelete(b),
                        ),
                        onTap: () => openBook(context, b),
                      ),
                    ),
                  if (list.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد نتائج'))),
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}
