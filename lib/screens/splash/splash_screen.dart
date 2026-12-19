import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../widgets/common.dart';
import '../home/home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.duration = const Duration(milliseconds: 1800)});
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration)..forward();

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (_, _, _) => const HomeScreen(),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ));
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TimeBackground(
          child: Center(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = Curves.easeOutCubic.transform((_c.value * 1.6).clamp(0, 1));
                return Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: 0.9 + 0.1 * t,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      // Three offset copies: the logo and two Echoes of it.
                      Stack(alignment: Alignment.center, children: [
                        for (var k = 2; k >= 0; k--)
                          Transform.translate(
                            offset: Offset(-k * 10.0 * t, 0),
                            child: Text('TIME ECHO',
                                style: TextStyle(
                                    fontSize: 52,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 10,
                                    color: k == 0 ? EchoColors.text : EchoColors.cyan.withValues(alpha: 0.25 / k))),
                          ),
                      ]),
                      const SizedBox(height: 8),
                      const Text('PLAY WITH YOUR PAST', style: TextStyle(color: EchoColors.textDim, letterSpacing: 6)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      );
}
