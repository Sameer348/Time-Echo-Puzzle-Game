import 'dart:math';
import 'dart:ui';

import '../../app/theme.dart';
import '../../models/level_data.dart';
import '../systems/simulation.dart';

/// Draws a level in world units (1 = one tile). Static tiles are recorded
/// into a Picture once; moving parts are drawn each frame from [Sim].
class LevelPainter {
  LevelPainter(this.level) : accent = EchoColors.worlds[level.world - 1] {
    tiles = _recordTiles();
  }

  final LevelData level;
  final Color accent;
  late final Picture tiles;

  final _p = Paint();
  final _s = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.18);
  final _add = Paint()..blendMode = BlendMode.plus;

  static const _rock = Color(0xFF141A40);
  static const _rockDeep = Color(0xFF0C1030);

  void dispose() => tiles.dispose();

  bool _solidAt(int x, int y) =>
      x < 0 || y < 0 || x >= level.width || y >= level.height || level.rows[y][x] == '#';

  Picture _recordTiles() {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    final edge = Paint()
      ..color = accent.withValues(alpha: 0.85)
      ..strokeWidth = 0.06
      ..strokeCap = StrokeCap.round;
    final edgeGlow = Paint()
      ..color = accent.withValues(alpha: 0.35)
      ..strokeWidth = 0.22
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.12);
    final side = Paint()
      ..color = accent.withValues(alpha: 0.25)
      ..strokeWidth = 0.03;
    final detail = Paint()
      ..color = accent.withValues(alpha: 0.08)
      ..strokeWidth = 0.03;
    for (var y = 0; y < level.height; y++) {
      for (var x = 0; x < level.width; x++) {
        final ch = level.rows[y][x];
        if (ch == '#') {
          final deep = _solidAt(x, y - 1) && _solidAt(x, y + 1) && _solidAt(x - 1, y) && _solidAt(x + 1, y);
          c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1.02, 1.02), Paint()..color = deep ? _rockDeep : _rock);
          final hsh = (x * 73856093 ^ y * 19349663) & 7;
          if (hsh == 0) c.drawLine(Offset(x + 0.2, y + 0.5), Offset(x + 0.8, y + 0.5), detail);
          if (hsh == 1) c.drawCircle(Offset(x + 0.5, y + 0.5), 0.12, detail..style = PaintingStyle.stroke);
          detail.style = PaintingStyle.fill;
          if (!_solidAt(x, y - 1)) {
            c.drawLine(Offset(x.toDouble(), y + 0.03), Offset(x + 1.0, y + 0.03), edgeGlow);
            c.drawLine(Offset(x.toDouble(), y + 0.03), Offset(x + 1.0, y + 0.03), edge);
          }
          if (!_solidAt(x, y + 1)) c.drawLine(Offset(x.toDouble(), y + 0.98), Offset(x + 1.0, y + 0.98), side);
          if (!_solidAt(x - 1, y)) c.drawLine(Offset(x + 0.02, y.toDouble()), Offset(x + 0.02, y + 1.0), side);
          if (!_solidAt(x + 1, y)) c.drawLine(Offset(x + 0.98, y.toDouble()), Offset(x + 0.98, y + 1.0), side);
        } else if (ch == '^') {
          final path = Path();
          for (var k = 0; k < 3; k++) {
            final x0 = x + k / 3;
            path
              ..moveTo(x0 + 0.02, y + 1.0)
              ..lineTo(x0 + 1 / 6, y + 0.45)
              ..lineTo(x0 + 1 / 3 - 0.02, y + 1.0)
              ..close();
          }
          c.drawPath(path, Paint()..color = EchoColors.magenta.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.08));
          c.drawPath(path, Paint()..color = EchoColors.magenta);
        } else if (ch == '=') {
          final r = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 0.2);
          c.drawRect(r, Paint()..color = const Color(0xFF2A2468));
          c.drawLine(Offset(x.toDouble(), y + 0.02), Offset(x + 1.0, y + 0.02),
              Paint()
                ..color = EchoColors.violet
                ..strokeWidth = 0.05);
        }
      }
    }
    return rec.endRecording();
  }

  /// Parallax backdrop in screen pixels.
  void drawBackground(Canvas c, Size size, double camX, double scale, double t) {
    final rect = Offset.zero & size;
    c.drawRect(
      rect,
      _p
        ..shader = Gradient.linear(Offset.zero, Offset(0, size.height), [
          const Color(0xFF070A22),
          Color.lerp(const Color(0xFF1C1250), accent, 0.12)!,
          const Color(0xFF120A2C),
        ], [0, 0.6, 1]),
    );
    _p.shader = null;
    // Far rings drifting slower than the level.
    final base = size.height;
    for (var i = 0; i < 5; i++) {
      final cx = (i * 0.9 * base - camX * scale * 0.15) % (size.width + base) - base * 0.3;
      final r = base * (0.18 + (i % 3) * 0.1);
      _s
        ..color = accent.withValues(alpha: 0.06)
        ..strokeWidth = 1.5;
      c.drawCircle(Offset(cx, base * (0.3 + (i % 2) * 0.25)), r, _s);
      final a = t * (i.isEven ? 0.3 : -0.2) + i;
      c.drawLine(Offset(cx, base * (0.3 + (i % 2) * 0.25)),
          Offset(cx, base * (0.3 + (i % 2) * 0.25)) + Offset(cos(a), sin(a)) * r * 0.8, _s);
    }
    for (var i = 0; i < 40; i++) {
      final sx = ((i * 97.0 + 13) * 7.3 - camX * scale * 0.3) % size.width;
      final sy = (i * 53.0 % 100) / 100 * size.height;
      final tw = 0.5 + 0.5 * sin(t * 2 + i);
      _p.color = const Color(0xFFFFFFFF).withValues(alpha: 0.08 + 0.18 * tw);
      c.drawCircle(Offset(sx < 0 ? sx + size.width : sx, sy), 1 + (i % 3) * 0.5, _p);
    }
  }

  void drawStatic(Canvas c) => c.drawPicture(tiles);

  /// Everything that moves or changes. [doorOpen] are eased 0..1 values.
  void drawDynamic(Canvas c, Sim sim, List<double> doorOpen, double t) {
    final l = level;
    _exit(c, l.exitX.toDouble(), l.exitY.toDouble(), t, sim.status == SimStatus.won);

    // Hidden passages: solid-looking until you are near.
    for (var y = 0; y < l.height; y++) {
      for (var x = 0; x < l.width; x++) {
        if (l.rows[y][x] != '%') continue;
        final d = (Offset(sim.player.x, sim.player.y - 0.45) - Offset(x + 0.5, y + 0.5)).distance;
        final a = (0.25 + (d - 0.8) / 1.6).clamp(0.25, 1.0);
        _p.color = _rock.withValues(alpha: a);
        c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1.02, 1.02), _p);
        if (a < 1) {
          _p.color = accent.withValues(alpha: (1 - a) * 0.5 * (0.6 + 0.4 * sin(t * 8 + x)));
          c.drawRect(Rect.fromLTWH(x + 0.05, y + 0.05, 0.9, 0.9), _p..style = PaintingStyle.stroke..strokeWidth = 0.03);
          _p.style = PaintingStyle.fill;
        }
      }
    }

    for (var i = 0; i < l.portals.length; i++) {
      final p = l.portals[i];
      _portal(c, p.x + 0.5, p.y + 0.5, t, 1);
      _portal(c, p.tx + 0.5, p.ty + 0.5, -t, 0.55);
    }

    for (var i = 0; i < l.plates.length; i++) {
      final p = l.plates[i];
      final col = EchoColors.channel(p.ch);
      final on = sim.plateActive(i);
      final r = Rect.fromLTRB(p.x + 0.12, p.y + (on ? 0.9 : 0.84), p.x + 0.88, p.y + 1.0);
      _p.color = const Color(0xFF2B3160);
      c.drawRect(Rect.fromLTRB(p.x + 0.06, p.y + 0.94, p.x + 0.94, p.y + 1.0), _p);
      if (on) {
        _glow.color = col.withValues(alpha: 0.7);
        c.drawRect(r.inflate(0.06), _glow);
      }
      _p.color = on ? col : col.withValues(alpha: 0.45);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(0.04)), _p);
      if (p.hold > 0) {
        // Timer ring: how long the gate stays open.
        final k = sim.platePressed[i] ? 1.0 : sim.plateTimer[i] / p.hold;
        _s
          ..color = col
          ..strokeWidth = 0.05;
        c.drawArc(Rect.fromCircle(center: Offset(p.x + 0.5, p.y + 0.45), radius: 0.22), -pi / 2, 2 * pi * k, false, _s);
        _s.color = col.withValues(alpha: 0.2);
        c.drawCircle(Offset(p.x + 0.5, p.y + 0.45), 0.22, _s);
      }
    }

    for (var i = 0; i < l.levers.length; i++) {
      final v = l.levers[i];
      final on = sim.leverOn[i];
      final col = EchoColors.channel(v.ch);
      final base = Offset(v.x + 0.5, v.y + 0.92);
      _p.color = const Color(0xFF2B3160);
      c.drawRRect(RRect.fromLTRBR(v.x + 0.25, v.y + 0.82, v.x + 0.75, v.y + 1.0, const Radius.circular(0.06)), _p);
      final tip = base + Offset(on ? 0.3 : -0.3, -0.45);
      _s
        ..color = const Color(0xFFB8C2EA)
        ..strokeWidth = 0.07;
      c.drawLine(base, tip, _s);
      if (on) {
        _glow.color = col;
        c.drawCircle(tip, 0.14, _glow);
      }
      _p.color = on ? col : col.withValues(alpha: 0.5);
      c.drawCircle(tip, 0.09, _p);
    }

    for (var i = 0; i < l.doors.length; i++) {
      _door(c, l.doors[i], doorOpen[i], t);
    }

    for (var i = 0; i < l.lasers.length; i++) {
      _laser(c, sim, i, t);
    }

    for (var i = 0; i < l.movers.length; i++) {
      final m = l.movers[i];
      final x = sim.moverX[i], y = sim.moverY[i];
      if (m.ch != null) {
        // Lift rails.
        _s
          ..color = EchoColors.channel(m.ch!).withValues(alpha: 0.25)
          ..strokeWidth = 0.04;
        c.drawLine(Offset(m.x1 + 0.1, m.y1 + 0.3), Offset(m.x2 + 0.1, m.y2), _s);
        c.drawLine(Offset(m.x1 + m.w - 0.1, m.y1 + 0.3), Offset(m.x2 + m.w - 0.1, m.y2), _s);
      }
      final col = m.ch == null ? EchoColors.violet : EchoColors.channel(m.ch!);
      final r = Rect.fromLTWH(x, y, m.w, 0.32);
      _glow.color = col.withValues(alpha: 0.4);
      c.drawRect(Rect.fromLTWH(x + 0.1, y + 0.25, m.w - 0.2, 0.15), _glow);
      _p.color = const Color(0xFF2A2F66);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(0.08)), _p);
      _s
        ..color = col
        ..strokeWidth = 0.05;
      c.drawLine(Offset(x + 0.05, y + 0.03), Offset(x + m.w - 0.05, y + 0.03), _s);
    }

    for (final b in sim.boxes) {
      final r = Rect.fromLTRB(b.left, b.top, b.right, b.y);
      _p.color = const Color(0xFF3B3470);
      c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(0.08)), _p);
      _s
        ..color = EchoColors.amber.withValues(alpha: 0.8)
        ..strokeWidth = 0.05;
      c.drawRRect(RRect.fromRectAndRadius(r.deflate(0.08), const Radius.circular(0.05)), _s);
      c.drawLine(r.topLeft + const Offset(0.16, 0.16), r.bottomRight - const Offset(0.16, 0.16), _s);
      c.drawLine(r.topRight + const Offset(-0.16, 0.16), r.bottomLeft + const Offset(0.16, -0.16), _s);
    }
  }

  void _exit(Canvas c, double x, double y, double t, bool won) {
    final cx = x + 0.5;
    final pulse = 0.5 + 0.5 * sin(t * 3);
    final arch = RRect.fromLTRBAndCorners(x + 0.08, y - 0.9, x + 0.92, y + 1.0,
        topLeft: const Radius.circular(0.42), topRight: const Radius.circular(0.42));
    _glow.color = EchoColors.amber.withValues(alpha: 0.35 + 0.25 * pulse + (won ? 0.4 : 0));
    c.drawRRect(arch.inflate(0.1), _glow);
    _p.color = const Color(0xFF1B1440);
    c.drawRRect(arch, _p);
    _add.color = EchoColors.amber.withValues(alpha: 0.25 + 0.2 * pulse);
    c.drawRRect(arch.deflate(0.12), _add);
    _s
      ..color = EchoColors.amber
      ..strokeWidth = 0.06;
    c.drawRRect(arch, _s);
    for (var k = 0; k < 4; k++) {
      final f = (t * 0.6 + k / 4) % 1;
      _add.color = EchoColors.amber.withValues(alpha: (1 - f) * 0.8);
      c.drawCircle(Offset(cx + sin(k * 2.1 + t) * 0.2, y + 0.9 - f * 1.6), 0.04, _add);
    }
  }

  void _portal(Canvas c, double x, double y, double t, double strength) {
    for (var k = 0; k < 3; k++) {
      _s
        ..color = (k.isEven ? EchoColors.violet : EchoColors.cyan).withValues(alpha: 0.7 * strength)
        ..strokeWidth = 0.05;
      c.save();
      c.translate(x, y);
      c.rotate(t * (1.5 + k * 0.7) * (k.isEven ? 1 : -1));
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: 0.8 - k * 0.15, height: 0.5 - k * 0.08), _s);
      c.restore();
    }
    _glow.color = EchoColors.violet.withValues(alpha: 0.45 * strength);
    c.drawCircle(Offset(x, y), 0.3, _glow);
  }

  void _door(Canvas c, DoorSpec d, double open, double t) {
    final x = d.x.toDouble(), top = d.y.toDouble(), h = d.h.toDouble();
    final col = EchoColors.channel(d.needs.first);
    if (d.inverse) {
      // Energy barrier: a flickering hex-like field that fades when open.
      final a = (1 - open);
      if (a <= 0.01) return;
      final r = Rect.fromLTWH(x + 0.2, top, 0.6, h);
      _glow.color = EchoColors.violet.withValues(alpha: 0.5 * a);
      c.drawRect(r, _glow);
      _s
        ..color = EchoColors.violet.withValues(alpha: 0.8 * a)
        ..strokeWidth = 0.03;
      for (var k = 0; k < 8; k++) {
        final yy = top + ((k / 8 + t * 0.25) % 1) * h;
        c.drawLine(Offset(x + 0.22, yy), Offset(x + 0.78, yy + 0.12), _s);
      }
      _s.strokeWidth = 0.05;
      c.drawLine(Offset(x + 0.2, top), Offset(x + 0.2, top + h), _s);
      c.drawLine(Offset(x + 0.8, top), Offset(x + 0.8, top + h), _s);
      return;
    }
    // Slides up into the frame.
    final vis = h * (1 - open);
    _p.color = const Color(0xFF0A0D28);
    c.drawRect(Rect.fromLTWH(x + 0.08, top, 0.84, h), _p);
    if (vis > 0.01) {
      final r = Rect.fromLTWH(x + 0.12, top, 0.76, vis);
      _p.color = const Color(0xFF2B3268);
      c.drawRect(r, _p);
      for (var k = 0; k < d.needs.length; k++) {
        final cc = EchoColors.channel(d.needs[k]);
        final sx = d.needs.length == 1 ? x + 0.5 : x + 0.32 + k * 0.36 / (d.needs.length - 1);
        _s
          ..color = cc
          ..strokeWidth = 0.07;
        c.drawLine(Offset(sx, top + 0.15), Offset(sx, top + max(0.2, vis - 0.15)), _s);
      }
      _s
        ..color = col.withValues(alpha: 0.6)
        ..strokeWidth = 0.04;
      c.drawLine(Offset(x + 0.12, top + vis), Offset(x + 0.88, top + vis), _s);
    } else {
      _add.color = col.withValues(alpha: 0.12);
      c.drawRect(Rect.fromLTWH(x + 0.12, top, 0.76, h), _add);
    }
  }

  void _laser(Canvas c, Sim sim, int i, double t) {
    final z = level.lasers[i];
    final on = sim.laserOn[i];
    final flick = 0.8 + 0.2 * sin(t * 40 + i);
    late Offset a, b;
    if (z.vertical) {
      a = Offset(z.x + 0.5, z.y.toDouble());
      b = Offset(z.x + 0.5, (z.y + z.len).toDouble());
      _p.color = const Color(0xFF3A2B60);
      c.drawRRect(RRect.fromLTRBR(z.x + 0.25, z.y - 0.2, z.x + 0.75, z.y + 0.08, const Radius.circular(0.05)), _p);
    } else {
      final y = z.y + 0.5;
      a = Offset(z.dir < 0 ? z.x.toDouble() : z.x + 1.0, y);
      b = Offset(sim.laserEnd[i], y);
      _p.color = const Color(0xFF3A2B60);
      c.drawRRect(RRect.fromLTRBR(a.dx - 0.12, y - 0.2, a.dx + 0.12, y + 0.2, const Radius.circular(0.05)), _p);
    }
    if (!on) {
      _s
        ..color = EchoColors.magenta.withValues(alpha: 0.18)
        ..strokeWidth = 0.03;
      c.drawLine(a, b, _s);
      _p.color = EchoColors.magenta.withValues(alpha: 0.35);
      c.drawCircle(a, 0.07, _p);
      return;
    }
    _s
      ..color = EchoColors.magenta.withValues(alpha: 0.35 * flick)
      ..strokeWidth = 0.3
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.1);
    c.drawLine(a, b, _s);
    _s
      ..maskFilter = null
      ..color = const Color(0xFFFFB3D6)
      ..strokeWidth = 0.07;
    c.drawLine(a, b, _s);
    _glow.color = EchoColors.magenta;
    c.drawCircle(a, 0.12, _glow);
    if (b != a) c.drawCircle(b, 0.08 * flick, _glow);
  }
}
