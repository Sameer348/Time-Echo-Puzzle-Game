import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// Fixed pool of glowing particles in world units. No allocation per frame.
class Particles {
  Particles({this.capacity = 220});
  final int capacity;
  late final _x = Float32List(capacity), _y = Float32List(capacity);
  late final _vx = Float32List(capacity), _vy = Float32List(capacity);
  late final _life = Float32List(capacity), _max = Float32List(capacity);
  late final _size = Float32List(capacity), _grav = Float32List(capacity);
  late final _color = Int32List(capacity);
  int _next = 0;
  final _rng = Random(3);
  final _paint = Paint()..blendMode = BlendMode.plus;
  bool reduced = false;

  void spawn(double x, double y, Color color,
      {int count = 12, double speed = 3, double life = 0.6, double size = 0.07, double gravity = 0, double spread = 0}) {
    if (reduced) count = (count / 3).ceil();
    for (var k = 0; k < count; k++) {
      final i = _next;
      _next = (_next + 1) % capacity;
      final a = _rng.nextDouble() * 2 * pi;
      final v = speed * (0.3 + 0.7 * _rng.nextDouble());
      _x[i] = x + (_rng.nextDouble() - 0.5) * spread;
      _y[i] = y + (_rng.nextDouble() - 0.5) * spread;
      _vx[i] = cos(a) * v;
      _vy[i] = sin(a) * v;
      _max[i] = _life[i] = life * (0.6 + 0.4 * _rng.nextDouble());
      _size[i] = size * (0.6 + 0.8 * _rng.nextDouble());
      _grav[i] = gravity;
      _color[i] = color.toARGB32();
    }
  }

  void update(double dt) {
    for (var i = 0; i < capacity; i++) {
      if (_life[i] <= 0) continue;
      _life[i] -= dt;
      _vy[i] += _grav[i] * dt;
      _vx[i] *= 0.96;
      _vy[i] *= 0.96;
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
    }
  }

  void render(Canvas c) {
    for (var i = 0; i < capacity; i++) {
      if (_life[i] <= 0) continue;
      final k = _life[i] / _max[i];
      _paint.color = Color(_color[i]).withValues(alpha: k);
      c.drawCircle(Offset(_x[i], _y[i]), _size[i] * (0.4 + 0.6 * k), _paint);
    }
  }

  void clear() => _life.fillRange(0, capacity, 0);
}
