import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'auth.dart';
import 'books.dart';
import 'data.dart';
import 'intro.dart';
import 'library.dart';
import 'quran.dart';
import 'theme.dart';
import 'update.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Library.i.load();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'الأذكار',
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green, surface: cream),
          scaffoldBackgroundColor: cream,
          appBarTheme: const AppBarTheme(
            backgroundColor: green,
            foregroundColor: cream,
            centerTitle: true,
            titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: cream),
          ),
          navigationBarTheme: const NavigationBarThemeData(
            backgroundColor: paper,
            indicatorColor: Color(0x44C9A24B),
          ),
        ),
        home: const IntroPage(next: AuthGate(next: Home())),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Updater.check(context));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: tab, children: const [AdhkarPage(), QuranPage(), BooksPage(), LibraryPage()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'الأذكار'),
            NavigationDestination(icon: Icon(Icons.menu_book), label: 'القرآن'),
            NavigationDestination(icon: Icon(Icons.travel_explore), label: 'الكتب'),
            NavigationDestination(icon: Icon(Icons.collections_bookmark), label: 'مكتبتي'),
          ],
        ),
      );
}

class AdhkarPage extends StatelessWidget {
  const AdhkarPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          Stack(children: [
            const Header('الأذكار والأدعية', 'أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ'),
            Positioned(
              top: 0,
              left: 4,
              child: SafeArea(
                child: profileButton(
                  context,
                  () => Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const AuthGate(next: Home())),
                    (r) => false,
                  ),
                ),
              ),
            ),
          ]),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.15,
              ),
              itemCount: categories.length,
              itemBuilder: (c, i) {
                final cat = categories[i];
                return Card(
                  margin: EdgeInsets.zero,
                  color: paper,
                  shape: cardShape(),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => DhikrPage(cat: cat))),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFE7F2EC),
                          border: Border.all(color: gold, width: 1.5),
                        ),
                        child: Icon(cat.icon, color: green),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(cat.title,
                            textAlign: TextAlign.center,
                            style: amiri(19, weight: FontWeight.bold, color: deepGreen, height: 1.3)),
                      ),
                      Text('${arNum(cat.items.length)} ذكر', style: const TextStyle(color: Colors.black54, fontSize: 12)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}

class DhikrPage extends StatefulWidget {
  final Cat cat;
  const DhikrPage({super.key, required this.cat});
  @override
  State<DhikrPage> createState() => _DhikrPageState();
}

class _DhikrPageState extends State<DhikrPage> {
  late List<int> left = widget.cat.items.map((e) => e.count).toList();

  @override
  Widget build(BuildContext context) {
    final items = widget.cat.items;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.cat.title, style: amiri(22, weight: FontWeight.bold, color: cream, height: 1.5)),
        actions: [
          IconButton(
            tooltip: 'إعادة العدّ',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() => left = items.map((e) => e.count).toList()),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        itemBuilder: (c, i) {
          final d = items[i];
          final done = left[i] == 0;
          return Card(
            color: done ? const Color(0xFFE1F0E8) : paper,
            shape: cardShape(),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: done
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      setState(() => left[i]--);
                    },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.text, textAlign: TextAlign.justify, style: amiri(22, height: 2)),
                    if (d.note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(d.note!, style: const TextStyle(fontSize: 13, color: gold, fontWeight: FontWeight.bold)),
                      ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: done ? green : const Color(0xFFF3EBD3),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: gold),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(done ? Icons.check_circle : Icons.touch_app, size: 18, color: done ? cream : green),
                          const SizedBox(width: 6),
                          Text(done ? 'تم' : '${arNum(left[i])} / ${arNum(d.count)}',
                              style: TextStyle(fontWeight: FontWeight.bold, color: done ? cream : deepGreen)),
                        ]),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'نسخ',
                        icon: const Icon(Icons.copy, color: green),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: d.text));
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(const SnackBar(content: Text('تم النسخ')));
                        },
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
