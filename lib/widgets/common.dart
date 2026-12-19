import 'dart:math';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../services/audio_service.dart';
import '../services/local_storage.dart';

/// Slowly turning clock rings and stars behind every menu.
class TimeBackground extends StatefulWidget {
  const TimeBackground({super.key, required this.child, this.accent = EchoColors.cyan});
  final Widget child;
  final Color accent;

  @override
  State<TimeBackground> createState() => _TimeBackgroundState();
}

class _TimeBackgroundState extends State<TimeBackground> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    if (!LocalStorage.instance.reducedEffects) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: CustomPaint(painter: _RingsPainter(_c, widget.accent)),
      ),
      widget.child,
    ]);
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t, this.accent) : super(repaint: t);
  final Animation<double> t;
  final Color accent;
  static final _stars = List.generate(70, (i) {
    final r = Random(i * 7 + 3);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B0E2A), Color(0xFF160E36), EchoColors.night],
        ).createShader(rect),
    );
    final a = t.value * 2 * pi;
    for (final (x, y, s) in _stars) {
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * sin(a * 6 + s * 20));
      canvas.drawCircle(Offset(x * size.width, y * size.height), 0.6 + s * 1.2,
          Paint()..color = Colors.white.withValues(alpha: 0.12 + 0.35 * tw * s));
    }
    final c = Offset(size.width * 0.78, size.height * 0.5);
    final base = size.shortestSide;
    for (var i = 0; i < 4; i++) {
      final r = base * (0.22 + i * 0.13);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.withValues(alpha: 0.10 - i * 0.018);
      canvas.drawCircle(c, r, p);
      // Clock ticks turning at different speeds.
      final dir = i.isEven ? 1 : -1;
      for (var k = 0; k < 12; k++) {
        final ang = a * dir * (1 + i * 0.5) + k * pi / 6;
        final o = c + Offset(cos(ang), sin(ang)) * r;
        canvas.drawCircle(o, k % 3 == 0 ? 2.2 : 1.1, Paint()..color = accent.withValues(alpha: 0.25 - i * 0.04));
      }
    }
    final hand = a * 4;
    canvas.drawLine(c, c + Offset(cos(hand), sin(hand)) * base * 0.2,
        Paint()
          ..color = accent.withValues(alpha: 0.16)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.accent != accent;
}

/// Neon pill button with a quick press-down scale.
class NeonButton extends StatefulWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = EchoColors.cyan,
    this.filled = true,
    this.width,
  });
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final bool filled;
  final double? width;

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final c = enabled ? widget.color : EchoColors.textDim;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: enabled
            ? () {
                AudioService.instance.play(Sfx.click);
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            width: widget.width,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: widget.filled ? c.withValues(alpha: 0.16) : Colors.transparent,
              border: Border.all(color: c.withValues(alpha: 0.75), width: 1.4),
              boxShadow: enabled && widget.filled
                  ? [BoxShadow(color: c.withValues(alpha: 0.25), blurRadius: 18, spreadRadius: -4)]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: c, size: 20),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    widget.label.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c, fontWeight: FontWeight.w700, letterSpacing: 2, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Translucent rounded panel.
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.border});
  final Widget child;
  final EdgeInsets padding;
  final Color? border;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: EchoColors.panel.withValues(alpha: 0.86),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: (border ?? EchoColors.cyan).withValues(alpha: 0.35)),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 30)],
        ),
        // Own Material so list tiles inside show their ink.
        child: Material(type: MaterialType.transparency, child: child),
      );
}

/// Back button + title row used by every sub-screen.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () {
            AudioService.instance.play(Sfx.click);
            Navigator.of(context).maybePop();
          },
          icon: const Icon(Icons.arrow_back_rounded, color: EchoColors.text),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(title.toUpperCase(),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 3)),
        ),
        ?trailing,
      ]);
}

/// Row of up to three stars.
class Stars extends StatelessWidget {
  const Stars(this.count, {super.key, this.size = 16});
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$count of 3 stars',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Icon(i < count ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size, color: i < count ? EchoColors.amber : EchoColors.textDim.withValues(alpha: 0.5)),
          ],
        ),
      );
}

String formatTicks(int ticks) {
  final s = ticks / 60;
  return s < 60 ? '${s.toStringAsFixed(1)}s' : '${s ~/ 60}:${(s % 60).toStringAsFixed(0).padLeft(2, '0')}';
}
