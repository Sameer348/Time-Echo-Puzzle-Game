import '../../models/level_data.dart';
import '../systems/simulation.dart';
import 'commands.dart';

/// Builds a level left to right from puzzle rooms. Every room writes its
/// geometry and the commands that solve it: [main] is the route of the final
/// take, and a room that needs an Echo adds a take that follows the route so
/// far and then does the Echo's job. test/levels_test.dart runs them all.
class LevelBuilder {
  LevelBuilder(this.number, this.name, this.hint) {
    column(floorRow: 0); // left wall
    flat(2);
  }

  static const h = 12;
  final int number;
  final String name, hint;

  final _cols = <List<String>>[];
  int floor = 10; // first solid row under the walkway
  int get x => _cols.length;

  final _plates = <PlateSpec>[];
  final _doors = <DoorSpec>[];
  final _levers = <LeverSpec>[];
  final _lasers = <LaserSpec>[];
  final _movers = <MoverSpec>[];
  final _boxes = <BoxSpec>[];
  final _portals = <PortalSpec>[];
  final main = <Cmd>[];
  final _takes = <List<Cmd>>[];
  int _ch = 0;

  String _nextCh() => String.fromCharCode(97 + _ch++);

  // ------------------------------------------------------------- geometry

  void column({int? floorRow, int ceil = 0}) {
    final f = floorRow ?? floor;
    assert(floorRow != null || (floor >= 5 && floor <= 10), 'level $number: floor $floor out of range');
    _cols.add([for (var y = 0; y < h; y++) y <= ceil || y >= f ? '#' : '.']);
  }

  void flat(int n) {
    for (var i = 0; i < n; i++) {
      column();
    }
  }

  void set(int cx, int cy, String c) => _cols[cx][cy] = c;

  /// Column whose top is wall down to a 3-tall opening above the floor.
  int _frame() {
    column();
    final c = x - 1;
    for (var y = 1; y <= floor - 4; y++) {
      set(c, y, '#');
    }
    return c;
  }

  int _door(List<String> needs, {bool inverse = false}) {
    final c = _frame();
    _doors.add(DoorSpec(c, floor - 3, 3, needs, inverse: inverse));
    return c;
  }

  int _plate(String ch, {int hold = 0}) {
    column();
    _plates.add(PlateSpec(x - 1, floor - 1, ch, hold: hold));
    return x - 1;
  }

  void _go(double tx) => main.add(Go(tx, stop: false));

  /// Records an Echo take. Its replay pulls every lever on the route so far,
  /// so later takes must not pull them again (that would toggle them back).
  void _echo(List<Cmd> job) {
    _takes.add([...main, ...job, const EndTake()]);
    main.removeWhere((c) => c is Use);
  }

  // ---------------------------------------------------------------- rooms

  void run(int n) {
    flat(n);
    _go(x - 0.5);
  }

  /// Spike pit, [n] <= 3 wide.
  void gap(int n) {
    flat(2);
    final e = x;
    for (var i = 0; i < n; i++) {
      column(floorRow: h - 1);
      set(x - 1, h - 2, '^');
    }
    flat(2);
    _leap(e, n);
  }

  /// Run-up from two tiles back, then jump [n] tiles from edge [e].
  void _leap(int e, int n) => main
    ..add(Go(e - 2.2))
    ..add(Go(e - 0.65, stop: false))
    ..add(Jump(e + n + 0.9));

  /// Spikes on the walkway, jumped over.
  void spikes(int n) {
    flat(2);
    final e = x;
    for (var i = 0; i < n; i++) {
      column();
      set(x - 1, floor - 1, '^');
    }
    flat(2);
    _leap(e, n);
  }

  void up(int d) {
    final c = x;
    floor -= d;
    flat(2);
    main
      ..add(Go(c - 0.6))
      ..add(Jump(c + 1.0));
  }

  void down(int d) {
    floor += d;
    final c = x;
    flat(2);
    main.add(Go(c + 0.6)); // land, then carry on
  }

  /// A plate, then a door it holds open: needs an Echo on the plate.
  void plateDoor({int dist = 3}) {
    final ch = _nextCh();
    final p = _plate(ch);
    flat(dist - 1);
    final d = _door([ch]);
    flat(2);
    _echo([Go(p + 0.5)]);
    _go(d + 1.5);
  }

  /// Same, but the plate switches off a laser curtain.
  void laserPlate({int dist = 3}) {
    final ch = _nextCh();
    final p = _plate(ch);
    flat(dist - 1);
    final c = _frame();
    _lasers.add(LaserSpec(c, floor - 3, len: 3, offCh: ch));
    flat(2);
    _echo([Go(p + 0.5)]);
    _go(c + 1.5);
  }

  /// Three-tall wall: stand on your own Echo's head to climb it.
  void echoStep() {
    flat(2);
    final c = x;
    floor -= 3;
    flat(2);
    _echo([Go(c - 0.31)]);
    main
      ..add(Go(c - 1.4))
      ..add(const Wait(20))
      ..add(Jump(c - 0.32))
      ..add(Jump(c + 1.2));
  }

  /// Four-tall wall: two Echoes stacked.
  void echoTower() {
    flat(2);
    final c = x;
    floor -= 4;
    flat(2);
    _echo([Go(c - 0.31)]);
    _echo([Go(c - 1.4), const Wait(20), Jump(c - 0.32)]);
    main
      ..add(Go(c - 1.4))
      ..add(const Wait(60))
      ..add(Jump(c - 0.32))
      ..add(Jump(c + 1.2));
  }

  /// Push the box onto the plate, hop over it, through the door.
  void boxPlate() {
    flat(1);
    final b = x;
    column();
    _boxes.add(BoxSpec(b + 0.5, floor.toDouble()));
    flat(2);
    final ch = _nextCh();
    final p = _plate(ch);
    flat(2);
    final d = _door([ch]);
    flat(2);
    main
      ..add(Go(p + 0.5 - 0.75))
      ..add(Jump(p + 2.0));
    _go(d + 1.5);
  }

  /// Push the box against a three-tall wall and climb it.
  void boxStep() {
    flat(1);
    final b = x;
    column();
    _boxes.add(BoxSpec(b + 0.5, floor.toDouble()));
    flat(3);
    final c = x;
    floor -= 3;
    flat(2);
    main
      ..add(Go(c - 1.2))
      ..add(Go(c - 2.4))
      ..add(Jump(c - 0.45))
      ..add(Jump(c + 1.2));
  }

  /// Lasers blinking out of step: cross each while it is off.
  void pulseLasers(int count, {int period = 120, int on = 60}) {
    for (var k = 0; k < count; k++) {
      flat(2);
      final c = _frame();
      final i = _lasers.length;
      final phase = k * 37 % period;
      _lasers.add(LaserSpec(c, floor - 3, len: 3, period: period, onTicks: on, phase: phase));
      main
        ..add(Go(c - 0.75))
        ..add(WaitUntil((s) => !s.laserOn[i] && (s.tick - 1 + phase) % period == on))
        ..add(Go(c + 1.5, stop: false));
    }
    flat(2);
  }

  /// A plate holds a gate open for a moment: sprint.
  void timedGate({int dist = 6, bool hazard = false}) {
    final ch = _nextCh();
    final runTicks = (dist / Sim.runSpeed * 60).round();
    _plate(ch, hold: runTicks + (hazard ? 60 : 45));
    if (hazard) {
      flat(1);
      final s = x;
      column();
      set(s, floor - 1, '^');
      flat(dist - 3);
      main
        ..add(Go(s - 0.45, stop: false))
        ..add(Jump(s + 1.6));
    } else {
      flat(dist - 1);
    }
    final d = _door([ch]);
    flat(2);
    _go(d + 1.5);
  }

  /// A platform shuttles over a spike pit.
  void moverGap(int n) {
    final p0 = x;
    for (var i = 0; i < n; i++) {
      column(floorRow: h - 1);
      set(x - 1, h - 2, '^');
    }
    flat(2);
    const speed = 2.5, dwell = 60;
    _movers.add(MoverSpec(p0.toDouble(), floor.toDouble(), (p0 + n - 2).toDouble(), floor.toDouble(), 2,
        speed: speed, dwell: dwell));
    final travel = ((n - 2) / speed * 60).round();
    final cycle = 2 * (dwell + travel);
    main
      ..add(Go(p0 - 0.5))
      ..add(WaitUntil((s) => s.tick % cycle == 1))
      ..add(Go(p0 + 1.0))
      ..add(WaitUntil((s) => s.tick % cycle == dwell + travel + 1))
      ..add(Go(p0 + n + 1.0));
  }

  /// Plate on a jump-through ledge powers a lift to a high floor. The Echo
  /// must wait, so the player is on the lift before it rises.
  void elevator() {
    final ch = _nextCh();
    flat(1);
    final l = x;
    flat(2);
    set(l, floor - 2, '=');
    set(l + 1, floor - 2, '=');
    _plates.add(PlateSpec(l, floor - 3, ch));
    flat(2);
    final e = x;
    flat(2);
    final i = _movers.length;
    _movers.add(MoverSpec(e.toDouble(), floor.toDouble(), e.toDouble(), (floor - 5).toDouble(), 2, ch: ch));
    floor -= 5;
    flat(2);
    _echo([const Wait(90), Go(l + 0.5), Jump(l + 0.5)]);
    main
      ..add(Go(e + 1.0))
      ..add(WaitUntil((s) => s.moverS[i] >= 1))
      ..add(Go(e + 3.2));
  }

  /// Both plates must be held: two Echoes.
  void doublePlate() {
    final a = _nextCh(), b = _nextCh();
    final pa = _plate(a);
    flat(1);
    final pb = _plate(b);
    flat(2);
    final d = _door([a, b]);
    flat(2);
    _echo([Go(pa + 0.5)]);
    _echo([Go(pb + 0.5)]);
    _go(d + 1.5);
  }

  /// One plate held by an Echo, the other by a pushed box.
  void plateAndBox() {
    final a = _nextCh(), b = _nextCh();
    final pa = _plate(a);
    flat(1);
    final bx = x;
    column();
    _boxes.add(BoxSpec(bx + 0.5, floor.toDouble()));
    flat(2);
    final pb = _plate(b);
    flat(2);
    final d = _door([a, b]);
    flat(2);
    _echo([Go(pa + 0.5)]);
    main
      ..add(Go(pb + 0.5 - 0.75))
      ..add(Jump(pb + 2.0));
    _go(d + 1.5);
  }

  void leverDoor() {
    final ch = _nextCh();
    flat(1);
    final l = x;
    column();
    _levers.add(LeverSpec(l, floor - 1, ch));
    flat(1);
    final d = _door([ch]);
    flat(2);
    main
      ..add(Go(l + 0.5))
      ..add(const Use());
    _go(d + 1.5);
  }

  /// The door needs a held plate and a pulled lever.
  void leverPlate() {
    final a = _nextCh(), b = _nextCh();
    final p = _plate(a);
    flat(1);
    final l = x;
    column();
    _levers.add(LeverSpec(l, floor - 1, b));
    flat(1);
    final d = _door([a, b]);
    flat(2);
    _echo([Go(p + 0.5)]);
    main
      ..add(Go(l + 0.5))
      ..add(const Use());
    _go(d + 1.5);
  }

  /// One plate opens a door and closes the barrier before it: the player
  /// must be past the barrier before the (late) Echo presses it.
  void swapBarrier() {
    final ch = _nextCh();
    flat(1);
    final l = x;
    flat(2);
    set(l, floor - 2, '=');
    set(l + 1, floor - 2, '=');
    _plates.add(PlateSpec(l, floor - 3, ch));
    flat(1);
    _door([ch], inverse: true);
    flat(2);
    final a = _door([ch]);
    flat(2);
    _echo([const Wait(100), Go(l + 0.5), Jump(l + 0.5)]);
    _go(a + 1.5);
  }

  /// A hole in the floor hides a portal to a sealed room with the plate.
  void portalRoom() {
    final ch = _nextCh();
    flat(1);
    final hole = x;
    column(floorRow: floor + 1);
    final c0 = x;
    for (var i = 0; i < 5; i++) {
      column();
    }
    final d = _door([ch]);
    flat(2);
    // Ceiling over the corridor, with the sealed room carved into it.
    for (var cx = hole; cx < c0 + 5; cx++) {
      for (var y = 1; y <= floor - 4; y++) {
        set(cx, y, '#');
      }
    }
    for (var cx = c0; cx < c0 + 4; cx++) {
      for (var y = floor - 7; y <= floor - 5; y++) {
        set(cx, y, '.');
      }
    }
    _portals.add(PortalSpec(hole, floor, c0, floor - 5));
    _plates.add(PlateSpec(c0 + 2, floor - 5, ch));
    _echo([Go(hole + 0.3, stop: false), const Wait(40), Go(c0 + 2.5)]);
    main
      ..add(Go(hole - 0.4))
      ..add(Jump(hole + 1.8));
    _go(d + 1.5);
  }

  /// A walkway portal through a sealed wall.
  void portalWall() {
    flat(1);
    final p = x;
    column();
    final w0 = x;
    for (var i = 0; i < 3; i++) {
      column(floorRow: 0);
    }
    flat(2);
    _portals.add(PortalSpec(p, floor - 1, w0 + 3, floor - 1));
    _go(x - 0.5);
  }

  /// What looks like a wall has a hidden way through.
  void hidden() {
    for (var i = 0; i < 2; i++) {
      column(floorRow: 0);
      for (var y = floor - 3; y < floor; y++) {
        set(x - 1, y, '%');
      }
    }
    flat(2);
    _go(x - 0.5);
  }

  /// Push the box ahead of you as a shield against a low laser.
  void boxShield(int len) {
    flat(2);
    final b = x;
    column();
    _boxes.add(BoxSpec(b + 0.5, floor.toDouble()));
    flat(len);
    final e = x;
    floor -= 2;
    flat(2);
    _lasers.add(LaserSpec(e, floor + 1, vertical: false, dir: -1));
    main
      ..add(Go(e - 1.2))
      ..add(Jump(e + 1.0));
  }

  /// Jump-through ledge up to a four-tall wall.
  void ledgeClimb() {
    flat(1);
    final c = x;
    flat(3);
    set(c, floor - 2, '=');
    set(c + 1, floor - 2, '=');
    final w = x;
    floor -= 4;
    flat(2);
    main
      ..add(Go(c + 1.0))
      ..add(Jump(c + 1.0))
      ..add(Jump(w + 1.0));
  }

  // ---------------------------------------------------------------- build

  LevelData build() {
    flat(2);
    final ex = x;
    flat(2);
    column(floorRow: 0); // right wall
    final rows = [
      for (var y = 0; y < h; y++) [for (final c in _cols) c[y]].join(),
    ];
    return LevelData(
      number: number,
      name: name,
      hint: hint,
      rows: rows,
      startX: 1.5,
      startY: 10,
      exitX: ex,
      exitY: floor - 1,
      echoes: _takes.length,
      plates: _plates,
      doors: _doors,
      levers: _levers,
      lasers: _lasers,
      movers: _movers,
      boxes: _boxes,
      portals: _portals,
      solution: [..._takes, [...main, Go(ex + 0.5)]],
    );
  }
}
