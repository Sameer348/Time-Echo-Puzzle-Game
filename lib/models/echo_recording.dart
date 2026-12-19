import 'dart:typed_data';

/// Player animation states, stored per frame so an Echo looks identical.
enum Anim { idle, walk, run, jump, fall, land, interact }

/// One recorded take: per tick the player's feet position, facing, animation
/// and whether Interact was pressed. Fixed capacity, no per-tick allocation.
class EchoRecording {
  EchoRecording(this.capacity) : _d = Float64List(capacity * 5);

  static const _stride = 5;
  final int capacity;
  final Float64List _d; // doubles: replay is bit-exact
  int length = 0;

  void add(double x, double y, int facing, Anim anim, bool interact) {
    if (length >= capacity) return;
    final o = length * _stride;
    _d[o] = x;
    _d[o + 1] = y;
    _d[o + 2] = facing.toDouble();
    _d[o + 3] = anim.index.toDouble();
    _d[o + 4] = interact ? 1 : 0;
    length++;
  }

  /// Frame index clamped to the take: an Echo keeps its last pose afterwards.
  int frame(int tick) => tick < length ? tick : length - 1;
  double x(int f) => _d[f * _stride];
  double y(int f) => _d[f * _stride + 1];
  int facing(int f) => _d[f * _stride + 2].toInt();
  Anim anim(int f) => Anim.values[_d[f * _stride + 3].toInt()];
  bool interact(int f) => _d[f * _stride + 4] > 0;
}
