import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const green = Color(0xFF0B5D3B);
const deepGreen = Color(0xFF063D27);
const gold = Color(0xFFC9A24B);
const goldSoft = Color(0x80C9A24B);
const cream = Color(0xFFFBF6E9);
const paper = Color(0xFFFFFDF7);
const bismillah = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';

TextStyle quranStyle(double size, {Color color = const Color(0xFF1B1B1B), double height = 2.2}) =>
    GoogleFonts.amiriQuran(fontSize: size, height: height, color: color);

TextStyle amiri(double size, {FontWeight? weight, Color? color, double height = 1.9}) =>
    GoogleFonts.amiri(fontSize: size, fontWeight: weight, color: color, height: height);

RoundedRectangleBorder cardShape() => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: goldSoft),
    );

String arNum(int n) => n.toString().split('').map((c) => String.fromCharCode(0x0660 + int.parse(c))).join();

class PatternPainter extends CustomPainter {
  const PatternPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x18FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const s = 44.0;
    final r = Rect.fromCenter(center: Offset.zero, width: s * 0.7, height: s * 0.7);
    for (double y = 0; y < size.height + s; y += s) {
      for (double x = 0; x < size.width + s; x += s) {
        canvas.save();
        canvas.translate(x, y);
        canvas.drawRect(r, p);
        canvas.rotate(0.7853981634);
        canvas.drawRect(r, p);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class Header extends StatelessWidget {
  final String title;
  final String? sub;
  const Header(this.title, [this.sub]);

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(bottom: Radius.circular(28));
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [green, deepGreen]),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(children: [
          const Positioned.fill(child: CustomPaint(painter: PatternPainter())),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(bismillah, textAlign: TextAlign.center, style: quranStyle(20, color: gold, height: 1.8)),
                const SizedBox(height: 6),
                Text(title, style: amiri(30, weight: FontWeight.bold, color: cream)),
                if (sub != null)
                  Text(sub!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xCCFBF6E9), fontSize: 13)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
