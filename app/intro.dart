import 'dart:async';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'theme.dart';

const introText = 'أذكار حصنٌ لكل مُسلِم';

class IntroPage extends StatefulWidget {
  final Widget next;
  const IntroPage({super.key, required this.next});
  @override
  State<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends State<IntroPage> with SingleTickerProviderStateMixin {
  late final AnimationController ac =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  late final Animation<double> fade = CurvedAnimation(parent: ac, curve: Curves.easeOut);
  final player = AudioPlayer();
  bool left = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final minWait = Future.delayed(const Duration(milliseconds: 3500));
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      final done = player.onPlayerComplete.first;
      await player.play(AssetSource('intro.mp3'));
      await done.timeout(const Duration(seconds: 20));
    } catch (_) {}
    await minWait;
    _go();
  }

  void _go() {
    if (left || !mounted) return;
    left = true;
    player.stop();
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 600),
      pageBuilder: (_, __, ___) => widget.next,
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    player.dispose();
    ac.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _go,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [green, deepGreen]),
          ),
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: PatternPainter())),
            Center(
              child: FadeTransition(
                opacity: fade,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.85, end: 1).animate(fade),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x22FFFFFF),
                        border: Border.all(color: gold, width: 3),
                      ),
                      child: const Icon(Icons.mosque, size: 90, color: gold),
                    ),
                    const SizedBox(height: 28),
                    Text(bismillah, textAlign: TextAlign.center, style: quranStyle(24, color: gold, height: 1.8)),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(introText,
                          textAlign: TextAlign.center,
                          style: amiri(40, weight: FontWeight.bold, color: cream, height: 1.6)),
                    ),
                  ]),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 36,
              child: SafeArea(
                child: Center(
                  child: TextButton(
                    onPressed: _go,
                    child: const Text('تخطي', style: TextStyle(color: Color(0xCCFBF6E9), fontSize: 16)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
