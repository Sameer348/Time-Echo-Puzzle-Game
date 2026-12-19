import 'dart:math';
import 'dart:ui';

import '../../models/echo_recording.dart';

/// Draws the time runner (or its Echo) in world units: feet at (x, y),
/// 0.6 wide, 0.9 tall. All shapes are procedural, nothing is loaded.
class CharacterPainter {
  static const _suit = Color(0xFFE3EAFF);
  static const _trim = Color(0xFF4DF3FF);
  static const _dark = Color(0xFF121637);
  static const _echo = Color(0xFF4DF3FF);

  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.12);

  /// [t] seconds for idle breathing, [landT]/[useT] 0..1 for the
  /// short landing squash and interact reach.
  void draw(
    Canvas c, {
    required double x,
    required double y,
    required int facing,
    required Anim anim,
    required double t,
    bool echo = false,
    double alpha = 1,
  }) {
    final suit = echo ? _echo.withValues(alpha: 0.6 * alpha) : _suit;
    final trim = echo ? _echo.withValues(alpha: 0.9 * alpha) : _trim;
    final dark = echo ? _echo.withValues(alpha: 0.16 * alpha) : _dark;

    // Walk cycle follows distance travelled so feet never slide.
    final phase = x * 2 * pi / (anim == Anim.run ? 1.5 : 1.0);
    var legA = 0.0, legB = 0.0, armA = 0.0, armB = 0.0, bob = 0.0;
    var sx = 1.0, sy = 1.0;
    switch (anim) {
      case Anim.idle:
        bob = sin(t * 3) * 0.012;
        armA = 0.12;
        armB = -0.12;
      case Anim.walk:
        legA = sin(phase) * 0.45;
        legB = -legA;
        armA = -legA * 0.8;
        armB = legA * 0.8;
        bob = (cos(phase * 2) * 0.012).abs();
      case Anim.run:
        legA = sin(phase) * 0.8;
        legB = -legA;
        armA = -legA;
        armB = legA;
        bob = (cos(phase * 2) * 0.025).abs();
      case Anim.jump:
        legA = 0.55;
        legB = -0.25;
        armA = -2.4;
        armB = -2.0;
      case Anim.fall:
        legA = 0.25;
        legB = -0.35;
        armA = -1.2;
        armB = 1.4;
      case Anim.land:
        sx = 1.12;
        sy = 0.84;
        legA = 0.4;
        legB = -0.4;
        armA = 0.6;
        armB = -0.6;
      case Anim.interact:
        armA = -1.45; // reaching forward
        armB = 0.3;
    }

    c.save();
    c.translate(x, y);
    c.scale(facing * sx, sy);
    c.translate(0, -bob);

    if (echo) {
      _glow.color = _echo.withValues(alpha: 0.55 * alpha);
      c.drawRRect(RRect.fromLTRBR(-0.3, -0.92, 0.3, 0.02, const Radius.circular(0.25)), _glow);
    }

    // Back leg and arm.
    _limb(c, const Offset(-0.06, -0.32), legB, 0.32, dark, 0.13);
    _limb(c, const Offset(-0.04, -0.58), armB, 0.26, dark, 0.09);

    // Time core backpack.
    _fill.color = dark;
    c.drawRRect(RRect.fromLTRBR(-0.27, -0.66, -0.13, -0.38, const Radius.circular(0.04)), _fill);
    _fill.color = trim;
    c.drawCircle(const Offset(-0.2, -0.52), 0.035 + 0.01 * sin(t * 6), _fill);

    // Torso.
    _fill.color = suit;
    c.drawRRect(RRect.fromLTRBR(-0.18, -0.68, 0.18, -0.3, const Radius.circular(0.12)), _fill);
    _fill.color = trim;
    c.drawRect(const Rect.fromLTRB(-0.18, -0.42, 0.18, -0.385), _fill);

    // Helmet and glowing visor.
    _fill.color = suit;
    c.drawCircle(const Offset(0, -0.72), 0.19, _fill);
    _fill.color = echo ? trim.withValues(alpha: 0.7 * alpha) : _dark;
    c.drawRRect(RRect.fromLTRBR(-0.02, -0.8, 0.19, -0.66, const Radius.circular(0.06)), _fill);
    _fill.color = trim;
    c.drawRRect(RRect.fromLTRBR(0.04, -0.77, 0.17, -0.74, const Radius.circular(0.02)), _fill);

    // Front leg and arm.
    _limb(c, const Offset(0.06, -0.32), legA, 0.32, echo ? suit : const Color(0xFFC7D2F5), 0.13);
    _limb(c, const Offset(0.04, -0.58), armA, 0.26, echo ? suit : const Color(0xFFC7D2F5), 0.09);
    c.restore();
  }

  void _limb(Canvas c, Offset from, double angle, double len, Color color, double width) {
    _line
      ..color = color
      ..strokeWidth = width;
    c.drawLine(from, from + Offset(sin(angle) * len, cos(angle) * len), _line);
  }
}
