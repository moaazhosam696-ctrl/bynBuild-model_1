import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';

class Ayah {
  final int n, page;
  final String text;
  Ayah(this.n, this.text, this.page);
}

class Surah {
  final int number;
  final String name, type;
  final List<Ayah> ayahs;
  Surah(this.number, this.name, this.type, this.ayahs);
}

List<Surah> parseQuran(String raw) {
  final list = jsonDecode(raw)['data']['surahs'] as List;
  return list
      .map((s) => Surah(
            s['number'] as int,
            s['name'] as String,
            s['revelationType'] == 'Meccan' ? 'مكية' : 'مدنية',
            (s['ayahs'] as List)
                .map((a) => Ayah(a['numberInSurah'] as int, a['text'] as String, a['page'] as int))
                .toList(),
          ))
      .toList();
}

String norm(String s) => s
    .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[ٱأإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');

String ayahText(Surah s, Ayah a) {
  if (a.n == 1 && s.number != 1 && s.number != 9) {
    final w = a.text.trim().split(RegExp(r'\s+'));
    if (w.length > 4 && norm(w.first) == 'بسم') return w.skip(4).join(' ');
  }
  return a.text.trim();
}

class QuranPage extends StatefulWidget {
  const QuranPage({super.key});
  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  late final Future<List<Surah>> fut =
      rootBundle.loadString('assets/quran.json').then((s) => compute(parseQuran, s));
  String q = '';
  int? last;

  @override
  void initState() {
    super.initState();
    _loadLast();
  }

  Future<void> _loadLast() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (mounted) setState(() => last = p.getInt('last_surah'));
    } catch (_) {}
  }

  void _open(Surah s) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => SurahPage(s: s))).then((_) => _loadLast());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const Header('القرآن الكريم', 'رواية حفص عن عاصم · الرسم العثماني (مصحف المدينة)'),
        Expanded(
          child: FutureBuilder<List<Surah>>(
            future: fut,
            builder: (c, snap) {
              if (snap.hasError) {
                return const Center(child: Text('تعذّر تحميل المصحف'));
              }
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final all = snap.data!;
              final nq = norm(q.trim());
              final list = nq.isEmpty
                  ? all
                  : all.where((s) => norm(s.name).contains(nq) || s.number.toString() == nq).toList();
              final lastSurah = last != null && last! >= 1 && last! <= all.length ? all[last! - 1] : null;
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  TextField(
                    onChanged: (v) => setState(() => q = v),
                    decoration: InputDecoration(
                      hintText: 'ابحث عن سورة بالاسم أو الرقم',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: paper,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: goldSoft),
                      ),
                    ),
                  ),
                  if (lastSurah != null && nq.isEmpty)
                    Card(
                      color: const Color(0xFFE7F2EC),
                      shape: cardShape(),
                      child: ListTile(
                        leading: const Icon(Icons.bookmark, color: green),
                        title: const Text('متابعة القراءة'),
                        subtitle: Text(lastSurah.name, style: amiri(18)),
                        trailing: const Icon(Icons.chevron_left),
                        onTap: () => _open(lastSurah),
                      ),
                    ),
                  const SizedBox(height: 4),
                  for (final s in list)
                    Card(
                      color: paper,
                      shape: cardShape(),
                      child: ListTile(
                        leading: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: gold, width: 1.5),
                            color: const Color(0xFFF3EBD3),
                          ),
                          child: Text(arNum(s.number), style: amiri(16, weight: FontWeight.bold, color: green, height: 1.2)),
                        ),
                        title: Text(s.name, style: amiri(22, weight: FontWeight.bold, color: deepGreen, height: 1.5)),
                        subtitle: Text('${s.type} · ${arNum(s.ayahs.length)} آية'),
                        onTap: () => _open(s),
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

class SurahPage extends StatefulWidget {
  final Surah s;
  const SurahPage({super.key, required this.s});
  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> {
  double size = 26;
  late final List<MapEntry<int, List<Ayah>>> groups;

  @override
  void initState() {
    super.initState();
    final m = <int, List<Ayah>>{};
    for (final a in widget.s.ayahs) {
      m.putIfAbsent(a.page, () => []).add(a);
    }
    groups = m.entries.toList();
    _init();
  }

  Future<void> _init() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('last_surah', widget.s.number);
      final f = p.getDouble('quran_font');
      if (f != null && mounted) setState(() => size = f);
    } catch (_) {}
  }

  Future<void> _setSize(double v) async {
    setState(() => size = v.clamp(18, 44).toDouble());
    try {
      (await SharedPreferences.getInstance()).setDouble('quran_font', size);
    } catch (_) {}
  }

  Widget _banner() {
    final s = widget.s;
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: green,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: gold, width: 2),
        ),
        child: Column(children: [
          Text(s.name, textAlign: TextAlign.center, style: quranStyle(26, color: gold, height: 1.6)),
          Text('${s.type} · ${arNum(s.ayahs.length)} آية',
              style: const TextStyle(color: Color(0xCCFBF6E9), fontSize: 12)),
        ]),
      ),
      if (s.number != 1 && s.number != 9)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(bismillah, textAlign: TextAlign.center, style: quranStyle(size, color: deepGreen)),
        ),
      const SizedBox(height: 6),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.name, style: quranStyle(22, color: cream, height: 1.6)),
        actions: [
          IconButton(tooltip: 'تصغير الخط', icon: const Icon(Icons.text_decrease), onPressed: () => _setSize(size - 2)),
          IconButton(tooltip: 'تكبير الخط', icon: const Icon(Icons.text_increase), onPressed: () => _setSize(size + 2)),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: groups.length,
        itemBuilder: (c, i) {
          final g = groups[i];
          final spans = <InlineSpan>[];
          for (final a in g.value) {
            spans.add(TextSpan(text: '${ayahText(s, a)} '));
            spans.add(TextSpan(
              text: '\uFD3F${arNum(a.n)}\uFD3E ',
              style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
            ));
          }
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: goldSoft, width: 1.5),
            ),
            child: Column(children: [
              if (g.value.first.n == 1) _banner(),
              Text.rich(
                TextSpan(children: spans),
                textAlign: TextAlign.justify,
                textDirection: TextDirection.rtl,
                style: quranStyle(size),
              ),
              const SizedBox(height: 8),
              Text('صفحة ${arNum(g.key)}', style: const TextStyle(color: gold, fontSize: 12)),
            ]),
          );
        },
      ),
    );
  }
}
