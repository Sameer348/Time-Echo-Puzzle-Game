/// Static description of one level. Coordinates are in tiles, y grows down.
/// Grid chars: '#' wall, '^' spikes, '%' hidden passage (looks solid, is not),
/// '=' jump-through ledge, '.' empty.
library;

class PlateSpec {
  const PlateSpec(this.x, this.y, this.ch, {this.hold = 0});
  final int x, y; // cell the plate sits in (floor is the cell below)
  final String ch;
  final int hold; // ticks the channel stays on after release (timed gates)
}

class DoorSpec {
  const DoorSpec(this.x, this.y, this.h, this.needs, {this.inverse = false});
  final int x, y, h; // top cell and height
  final List<String> needs; // all channels must be on
  final bool inverse; // energy barrier: open unless all needs are on
}

class LeverSpec {
  const LeverSpec(this.x, this.y, this.ch);
  final int x, y;
  final String ch;
}

/// Vertical beams cover cells (x, y..y+len-1). Horizontal beams leave the
/// emitter cell (x, y) towards [dir] until a wall, box or Echo stops them.
class LaserSpec {
  const LaserSpec(
    this.x,
    this.y, {
    this.len = 0,
    this.vertical = true,
    this.dir = -1,
    this.offCh,
    this.period = 0,
    this.onTicks = 0,
    this.phase = 0,
  });
  final int x, y, len, dir;
  final bool vertical;
  final String? offCh; // beam is off while this channel is on
  final int period, onTicks, phase; // period 0 = always on
}

/// Platform of width [w] whose top-left moves between (x1,y1) and (x2,y2).
/// With [ch] null it shuttles forever (pausing [dwell] ticks at each end);
/// otherwise it moves to the end while [ch] is on and back when off.
class MoverSpec {
  const MoverSpec(this.x1, this.y1, this.x2, this.y2, this.w,
      {this.speed = 2.5, this.ch, this.dwell = 40});
  final double x1, y1, x2, y2, w, speed;
  final String? ch;
  final int dwell;
}

class BoxSpec {
  const BoxSpec(this.x, this.y);
  final double x, y; // centre x, feet y
}

/// Walking into cell (x, y) sends the player to cell (tx, ty).
class PortalSpec {
  const PortalSpec(this.x, this.y, this.tx, this.ty);
  final int x, y, tx, ty;
}

class LevelData {
  LevelData({
    required this.number,
    required this.name,
    required this.hint,
    required this.rows,
    required this.startX,
    required this.startY,
    required this.exitX,
    required this.exitY,
    required this.echoes,
    this.plates = const [],
    this.doors = const [],
    this.levers = const [],
    this.lasers = const [],
    this.movers = const [],
    this.boxes = const [],
    this.portals = const [],
    this.solution = const [],
  });

  final int number; // 1..100
  final String name, hint;
  final List<String> rows;
  final double startX, startY;
  final int exitX, exitY;
  final int echoes; // Echo slots the level gives (= Echoes its solution needs)
  final List<PlateSpec> plates;
  final List<DoorSpec> doors;
  final List<LeverSpec> levers;
  final List<LaserSpec> lasers;
  final List<MoverSpec> movers;
  final List<BoxSpec> boxes;
  final List<PortalSpec> portals;

  /// Reference solution: one command list per take, the last one reaches
  /// the exit. Proven by test/levels_test.dart.
  final List<List<Object>> solution;

  int get width => rows.first.length;
  int get height => rows.length;
  int get world => (number - 1) ~/ 20 + 1;
  int get indexInWorld => (number - 1) % 20 + 1;
}
