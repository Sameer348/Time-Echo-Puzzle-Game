import 'package:flutter_test/flutter_test.dart';
import 'package:time_echo/game/levels/level_builder.dart';
import 'package:time_echo/game/systems/simulation.dart';
import 'package:time_echo/models/echo_recording.dart';
import 'package:time_echo/models/level_data.dart';

/// 14x12 box: floor at row 10, a wall at column 9.
LevelData room({
  List<String>? rows,
  int echoes = 1,
  List<PlateSpec> plates = const [],
  List<DoorSpec> doors = const [],
  List<LaserSpec> lasers = const [],
  List<MoverSpec> movers = const [],
  List<BoxSpec> boxes = const [],
  List<PortalSpec> portals = const [],
  List<LeverSpec> levers = const [],
}) =>
    LevelData(
      number: 1,
      name: 't',
      hint: '',
      rows: rows ??
          [
            '##############',
            for (var i = 0; i < 9; i++) '#........#...#',
            '##############',
            '##############',
          ],
      startX: 1.5,
      startY: 10,
      exitX: 12,
      exitY: 9,
      echoes: echoes,
      plates: plates,
      doors: doors,
      lasers: lasers,
      movers: movers,
      boxes: boxes,
      portals: portals,
      levers: levers,
    );

void run(Sim s, int ticks, {bool left = false, bool right = false, bool jump = false, bool use = false}) {
  final i = SimInput()
    ..left = left
    ..right = right
    ..jump = jump
    ..interact = use;
  for (var k = 0; k < ticks; k++) {
    s.step(i);
  }
}

void main() {
  group('movement and collision', () {
    test('walks right and stops at a wall', () {
      final s = Sim(room());
      run(s, 120, right: true);
      expect(s.player.x, closeTo(9 - Sim.pw / 2, 1e-6));
      expect(s.player.grounded, isTrue);
      expect(s.anim, Anim.idle); // blocked: no speed
    });

    test('accelerates to run speed and shows run animation', () {
      final s = Sim(room());
      run(s, 12, right: true);
      expect(s.player.vx, Sim.runSpeed);
      expect(s.anim, Anim.run);
      expect(s.facing, 1);
      run(s, 3, left: true);
      expect(s.facing, -1);
    });

    test('jump reaches about 2.45 tiles and lands again', () {
      final s = Sim(room());
      var top = 10.0;
      final i = SimInput()..jump = true;
      for (var k = 0; k < 60; k++) {
        s.step(i);
        top = top < s.player.y ? top : s.player.y;
        if (k == 1) expect(s.anim, Anim.jump);
      }
      expect(10 - top, inInclusiveRange(2.3, 2.5));
      expect(s.player.y, 10);
      expect(s.player.grounded, isTrue);
    });

    test('releasing jump early gives a lower hop', () {
      final s = Sim(room());
      run(s, 3, jump: true);
      var top = 10.0;
      for (var k = 0; k < 40; k++) {
        run(s, 1);
        top = top < s.player.y ? top : s.player.y;
      }
      expect(10 - top, lessThan(1.5));
    });

    test('ceiling stops a jump', () {
      final s = Sim(room(rows: [
        '##############',
        for (var i = 0; i < 7; i++) '#............#',
        '##############',
        '#............#',
        '##############',
        '##############',
      ]));
      // Row 8 is solid: only one tile of headroom above the floor at 10.
      s.player.y = 10;
      run(s, 30, jump: true);
      expect(s.player.top, greaterThanOrEqualTo(9 - 1e-6));
    });

    test('falling into spikes kills and counts a death', () {
      final b = LevelBuilder(1, 't', '')..gap(2);
      final s = Sim(b.build());
      run(s, 200, right: true);
      expect(s.status, SimStatus.dead);
      expect(s.deaths, 1);
      expect(s.events, contains(SimEvent.death));
    });

    test('reaching the exit wins', () {
      final s = Sim(room(rows: [
        '##############',
        for (var i = 0; i < 9; i++) '#............#',
        '##############',
        '##############',
      ]));
      run(s, 200, right: true);
      expect(s.status, SimStatus.won);
    });
  });

  group('time loop', () {
    test('every tick is recorded', () {
      final s = Sim(room());
      run(s, 50, right: true);
      expect(s.recording.length, 50);
      expect(s.recording.x(49), s.player.x);
    });

    test('rewind turns the take into an Echo that replays it exactly', () {
      final s = Sim(room());
      final path = <double>[];
      final i = SimInput()..right = true;
      for (var k = 0; k < 40; k++) {
        if (k == 10) i.jump = true;
        if (k == 30) i.jump = false;
        s.step(i);
        path.add(s.player.y);
      }
      expect(s.rewind(), isTrue);
      expect(s.echoes.length, 1);
      expect(s.tick, 0);
      expect(s.player.x, 1.5);
      for (var k = 0; k < 40; k++) {
        run(s, 1);
        expect(s.echoY[0], path[k]);
      }
      // After its take ends the Echo keeps its last pose.
      run(s, 30);
      expect(s.echoY[0], path.last);
      expect(s.player.x, 1.5); // the new take was idle
    });

    test('rewind is refused without free slots, undo frees one', () {
      final s = Sim(room(echoes: 1));
      run(s, 30, right: true);
      expect(s.rewind(), isTrue);
      run(s, 30, right: true);
      expect(s.slotsLeft, 0);
      expect(s.rewind(), isFalse);
      s.undoEcho();
      expect(s.echoes, isEmpty);
      expect(s.slotsLeft, 1);
    });

    test('retry keeps Echoes, restart clears them and the death count', () {
      final s = Sim(room(echoes: 2));
      run(s, 30, right: true);
      s.rewind();
      s.deaths = 2;
      run(s, 20, right: true);
      s.retryTake();
      expect(s.echoes.length, 1);
      expect(s.tick, 0);
      s.restartLevel();
      expect(s.echoes, isEmpty);
      expect(s.deaths, 0);
    });

    test('player can stand on an Echo\'s head', () {
      final s = Sim(room());
      run(s, 120, right: true); // ends at the wall
      s.rewind();
      run(s, 60, right: true); // walk next to the Echo
      final i = SimInput()
        ..right = true
        ..jump = true;
      for (var k = 0; k < 20; k++) {
        s.step(i);
      }
      run(s, 60);
      expect(s.player.y, closeTo(10 - Sim.ph, 1e-6));
      expect(s.player.groundKind, 2);
    });

    test('takes longer than the limit time out', () {
      final s = Sim(room());
      run(s, Sim.maxTicks);
      expect(s.status, SimStatus.timeout);
    });
  });

  group('puzzle objects', () {
    final plate = [const PlateSpec(3, 9, 'a')];
    final door = [const DoorSpec(6, 7, 3, ['a'])];

    test('a plate opens its door only while pressed', () {
      final s = Sim(room(plates: plate, doors: door));
      expect(s.doorOpen[0], isFalse);
      run(s, 200, right: true);
      expect(s.player.x, lessThan(6)); // blocked once off the plate
      expect(s.doorOpen[0], isFalse);
    });

    test('an Echo on the plate holds the door for the player', () {
      final s = Sim(room(plates: plate, doors: door));
      final i = SimInput()..right = true;
      while (s.player.x < 3.5) {
        s.step(i);
      }
      run(s, 30); // stop on the plate
      expect(s.plateActive(0), isTrue);
      s.rewind();
      run(s, 120, right: true);
      expect(s.doorOpen[0], isTrue);
      expect(s.player.x, greaterThan(7));
    });

    test('a door never closes onto a body inside it', () {
      final s = Sim(room(plates: plate, doors: door));
      s.player.x = 6.5;
      run(s, 1);
      run(s, 20, right: true);
      expect(s.player.x, greaterThan(7));
    });

    test('inverse barriers close when their channel turns on', () {
      final s = Sim(room(plates: plate, doors: [const DoorSpec(6, 7, 3, ['a'], inverse: true)]));
      expect(s.doorOpen[0], isTrue);
      s.player.x = 3.5;
      run(s, 2);
      expect(s.doorOpen[0], isFalse);
    });

    test('timed plates hold their channel for hold ticks', () {
      final s = Sim(room(plates: [const PlateSpec(1, 9, 'a', hold: 30)], doors: door));
      run(s, 1);
      expect(s.plateActive(0), isTrue);
      run(s, 15, right: true);
      expect(s.platePressed[0], isFalse);
      expect(s.plateActive(0), isTrue);
      run(s, 40);
      expect(s.plateActive(0), isFalse);
    });

    test('pushed box keeps a plate down', () {
      final s = Sim(room(boxes: const [BoxSpec(3.5, 10)], plates: const [PlateSpec(6, 9, 'a')]));
      final i = SimInput()..right = true;
      while (s.boxes[0].x < 6.5) {
        s.step(i);
      }
      run(s, 30);
      expect(s.plateActive(0), isTrue);
      expect(s.boxes[0].y, 10);
    });

    test('boxes stop at walls and block the player', () {
      final s = Sim(room(boxes: const [BoxSpec(5.5, 10)]));
      run(s, 200, right: true);
      expect(s.boxes[0].right, closeTo(9, 1e-6));
      expect(s.player.right, closeTo(s.boxes[0].left, 1e-6));
    });

    test('lasers kill; a plate switches them off', () {
      final s = Sim(room(lasers: const [LaserSpec(6, 7, len: 3)]));
      run(s, 200, right: true);
      expect(s.status, SimStatus.dead);
      final t = Sim(room(lasers: const [LaserSpec(6, 7, len: 3, offCh: 'a')], plates: plate));
      t.player.x = 3.5;
      run(t, 2);
      expect(t.laserOn[0], isFalse);
    });

    test('pulsing lasers follow their period', () {
      final s = Sim(room(lasers: const [LaserSpec(6, 7, len: 3, period: 10, onTicks: 4)]));
      final on = <bool>[];
      for (var k = 0; k < 10; k++) {
        run(s, 1);
        on.add(s.laserOn[0]);
      }
      expect(on.where((v) => v).length, 4);
    });

    test('horizontal beams stop at boxes and Echoes', () {
      final s = Sim(room(lasers: const [LaserSpec(9, 9, vertical: false, dir: -1)], boxes: const [BoxSpec(5.5, 10)]));
      run(s, 1);
      expect(s.laserEnd[0], closeTo(s.boxes[0].right, 1e-6));
      run(s, 100, right: true);
      expect(s.status, SimStatus.playing); // shielded behind the box
    });

    test('levers toggle with Use and Echoes repeat it', () {
      final s = Sim(room(levers: const [LeverSpec(1, 9, 'a')], doors: door));
      run(s, 1, use: true);
      expect(s.leverOn[0], isTrue);
      expect(s.doorOpen[0], isFalse); // channel updates next tick
      run(s, 1);
      expect(s.doorOpen[0], isTrue);
      run(s, 20);
      s.rewind();
      run(s, 2);
      expect(s.leverOn[0], isTrue); // the Echo pulled it again
    });

    test('moving platforms shuttle and carry the player', () {
      final s = Sim(room(movers: const [MoverSpec(1, 8, 6, 8, 2, dwell: 0)]));
      s.player
        ..x = 2
        ..y = 8;
      final x0 = s.player.x;
      run(s, 60);
      expect(s.moverX[0], greaterThan(1));
      expect(s.player.x, greaterThan(x0 + 1));
      expect(s.player.groundKind, 1);
    });

    test('powered lifts rise while their channel is on', () {
      final s = Sim(room(movers: const [MoverSpec(4, 10, 4, 5, 2, ch: 'a')], plates: plate));
      run(s, 60);
      expect(s.moverS[0], 0);
      s.player.x = 3.5;
      run(s, 200);
      expect(s.moverS[0], 1);
    });

    test('portals teleport the player once', () {
      final s = Sim(room(portals: const [PortalSpec(3, 9, 11, 9)]));
      final i = SimInput()..right = true;
      for (var k = 0; k < 40 && s.player.x < 11; k++) {
        s.step(i);
      }
      expect(s.player.x, greaterThanOrEqualTo(11));
      expect(s.events.contains(SimEvent.portal) || s.player.x > 11, isTrue);
    });

    test('stars drop with deaths', () {
      final s = Sim(room());
      expect(s.stars, 3);
      s.deaths = 2;
      expect(s.stars, 2);
      s.deaths = 5;
      expect(s.stars, 1);
    });
  });
}
