import 'dart:math';
import 'dart:typed_data';

import '../../models/echo_recording.dart';
import '../../models/level_data.dart';

/// Buttons held during one tick.
class SimInput {
  bool left = false, right = false, jump = false, interact = false;
  void clear() => left = right = jump = interact = false;
}

enum SimStatus { playing, dead, won, timeout }

enum SimEvent { step, jump, land, plateOn, plateOff, doorOpen, lever, portal, death, win }

/// Axis-aligned body; (x, y) is the centre of its feet.
class Body {
  Body(this.x, this.y, this.w, this.h);
  double x, y, w, h, vx = 0, vy = 0;
  bool grounded = false;
  int groundKind = 0, groundIndex = -1; // 1 mover, 2 echo
  // Bounds at the start of the tick: a door never closes onto a body.
  double sl = 0, sr = 0, st = 0, sb = 0;

  double get left => x - w / 2;
  double get right => x + w / 2;
  double get top => y - h;
  void capture() {
    sl = left;
    sr = right;
    st = top;
    sb = y;
  }
}

/// Deterministic fixed-step world (60 ticks/s). Pure Dart: no Flutter, so the
/// whole game logic is unit-testable. Holds the time loop too: the current
/// take is recorded every tick, and every committed take replays as an Echo.
class Sim {
  Sim(this.level) {
    w = level.width;
    h = level.height;
    cells = Uint8List(w * h);
    doorAt = Int16List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        cells[y * w + x] = switch (level.rows[y][x]) {
          '#' => cSolid,
          '^' => cSpikes,
          '%' => cFake,
          '=' => cOneWay,
          _ => cEmpty,
        };
      }
    }
    for (var i = 0; i < level.doors.length; i++) {
      final d = level.doors[i];
      for (var y = d.y; y < d.y + d.h; y++) {
        doorAt[y * w + d.x] = i + 1;
      }
    }
    _resetTake();
  }

  static const dt = 1 / 60;
  static const maxTicks = 90 * 60;
  static const gravity = 40.0, jumpSpeed = 14.0, runSpeed = 6.0, maxFall = 18.0;
  static const accelGround = 50.0, accelAir = 35.0, decelGround = 60.0;
  static const pw = 0.6, ph = 0.9, boxSize = 0.9;
  static const cEmpty = 0, cSolid = 1, cSpikes = 2, cFake = 3, cOneWay = 4;
  static const _e = 1e-6;

  final LevelData level;
  late final int w, h;
  late final Uint8List cells;
  late final Int16List doorAt;

  /// Committed takes, oldest first.
  final List<EchoRecording> echoes = [];
  late EchoRecording recording;

  late Body player;
  int facing = 1;
  Anim anim = Anim.idle;
  late List<Body> boxes;
  late Float64List echoX, echoY, echoDx, echoDy;
  late Float64List moverX, moverY, moverDx, moverDy, moverS;
  late List<bool> platePressed, leverOn, doorOpen, laserOn;
  late Int32List plateTimer;
  late Float64List laserEnd; // horizontal beams: x where the beam stops
  final List<bool> active = List.filled(26, false);

  int tick = 0;
  int deaths = 0; // over the whole attempt, for stars
  SimStatus status = SimStatus.playing;
  final List<SimEvent> events = [];

  int _coyote = 0, _jumpBuf = 0, _landTimer = 0, _useTimer = 0, _stepTimer = 0;
  bool _prevJump = false, _prevUse = false, _inPortal = false;

  int get slotsLeft => level.echoes - echoes.length;

  // ---------------------------------------------------------------- time loop

  /// Ends the take: it becomes an Echo and the level restarts with it.
  /// False when no Echo slot is left.
  bool rewind() {
    if (slotsLeft <= 0 || recording.length == 0) return false;
    echoes.add(recording);
    _resetTake();
    return true;
  }

  /// Restarts the current take, keeping every Echo.
  void retryTake() => _resetTake();

  void undoEcho() {
    if (echoes.isNotEmpty) echoes.removeLast();
    _resetTake();
  }

  void restartLevel() {
    echoes.clear();
    deaths = 0;
    _resetTake();
  }

  void _resetTake() {
    final l = level;
    recording = EchoRecording(maxTicks);
    tick = 0;
    status = SimStatus.playing;
    player = Body(l.startX, l.startY, pw, ph);
    facing = 1;
    anim = Anim.idle;
    _coyote = _jumpBuf = _landTimer = _useTimer = _stepTimer = 0;
    _prevJump = _prevUse = _inPortal = false;
    boxes = [for (final b in l.boxes) Body(b.x, b.y, boxSize, boxSize)];
    final n = echoes.length;
    echoX = Float64List(n)..fillRange(0, n, l.startX);
    echoY = Float64List(n)..fillRange(0, n, l.startY);
    echoDx = Float64List(n);
    echoDy = Float64List(n);
    final m = l.movers.length;
    moverX = Float64List.fromList([for (final s in l.movers) s.x1]);
    moverY = Float64List.fromList([for (final s in l.movers) s.y1]);
    moverDx = Float64List(m);
    moverDy = Float64List(m);
    moverS = Float64List(m);
    platePressed = List.filled(l.plates.length, false);
    plateTimer = Int32List(l.plates.length);
    leverOn = List.filled(l.levers.length, false);
    doorOpen = List.filled(l.doors.length, false);
    laserOn = List.filled(l.lasers.length, false);
    laserEnd = Float64List(l.lasers.length);
    _pressPlates(silent: true);
    _updateChannels(silent: true);
    _updateLasers();
    events.clear();
  }

  // --------------------------------------------------------------- main step

  void step(SimInput input) {
    if (status != SimStatus.playing) return;
    events.clear();
    _updateChannels();
    _moveMovers();
    _moveEchoes();
    final used = _player(input);
    _moveBoxes();
    _updateLasers();
    _portals();
    _hazards();
    recording.add(player.x, player.y, facing, anim, used);
    _pressPlates();
    tick++;
    if (status == SimStatus.playing && tick >= maxTicks) status = SimStatus.timeout;
  }

  // ---------------------------------------------------------------- puzzles

  static int chIndex(String c) => c.codeUnitAt(0) - 97;

  bool channelOn(String c) => active[chIndex(c)];

  bool plateActive(int i) => platePressed[i] || plateTimer[i] > 0;

  void _updateChannels({bool silent = false}) {
    active.fillRange(0, 26, false);
    for (var i = 0; i < level.plates.length; i++) {
      if (plateActive(i)) active[chIndex(level.plates[i].ch)] = true;
    }
    for (var i = 0; i < level.levers.length; i++) {
      if (leverOn[i]) active[chIndex(level.levers[i].ch)] = true;
    }
    for (var i = 0; i < level.doors.length; i++) {
      final d = level.doors[i];
      final all = d.needs.every(channelOn);
      final open = d.inverse ? !all : all;
      if (open && !doorOpen[i] && !silent) events.add(SimEvent.doorOpen);
      doorOpen[i] = open;
    }
  }

  void _pressPlates({bool silent = false}) {
    for (var i = 0; i < level.plates.length; i++) {
      final p = level.plates[i];
      final l = p.x + 0.12, r = p.x + 0.88, t = p.y + 0.7, b = p.y + 1.0;
      bool hit(double bl, double br, double bt, double bb) =>
          bl < r && br > l && bt < b && bb > t;
      var on = status != SimStatus.dead &&
          hit(player.left, player.right, player.top, player.y);
      for (var k = 0; !on && k < echoes.length; k++) {
        on = hit(echoX[k] - pw / 2, echoX[k] + pw / 2, echoY[k] - ph, echoY[k]);
      }
      for (var k = 0; !on && k < boxes.length; k++) {
        final bx = boxes[k];
        on = hit(bx.left, bx.right, bx.top, bx.y);
      }
      final was = plateActive(i);
      platePressed[i] = on;
      if (on) {
        plateTimer[i] = p.hold;
      } else if (plateTimer[i] > 0) {
        plateTimer[i]--;
      }
      if (!silent && plateActive(i) != was) {
        events.add(plateActive(i) ? SimEvent.plateOn : SimEvent.plateOff);
      }
    }
  }

  void _moveMovers() {
    for (var i = 0; i < level.movers.length; i++) {
      final m = level.movers[i];
      final len = sqrt(pow(m.x2 - m.x1, 2) + pow(m.y2 - m.y1, 2));
      double s;
      if (m.ch == null) {
        final travel = max(1, (len / m.speed * 60).round());
        final cycle = 2 * (m.dwell + travel);
        final t = tick % cycle;
        if (t < m.dwell) {
          s = 0;
        } else if (t < m.dwell + travel) {
          s = (t - m.dwell) / travel;
        } else if (t < 2 * m.dwell + travel) {
          s = 1;
        } else {
          s = 1 - (t - 2 * m.dwell - travel) / travel;
        }
      } else {
        final ds = m.speed / 60 / max(len, 0.01);
        s = (moverS[i] + (channelOn(m.ch!) ? ds : -ds)).clamp(0.0, 1.0);
      }
      moverS[i] = s;
      final nx = m.x1 + (m.x2 - m.x1) * s, ny = m.y1 + (m.y2 - m.y1) * s;
      moverDx[i] = nx - moverX[i];
      moverDy[i] = ny - moverY[i];
      moverX[i] = nx;
      moverY[i] = ny;
    }
  }

  void _moveEchoes() {
    for (var i = 0; i < echoes.length; i++) {
      final rec = echoes[i];
      final f = rec.frame(tick);
      final nx = rec.x(f), ny = rec.y(f);
      echoDx[i] = nx - echoX[i];
      echoDy[i] = ny - echoY[i];
      echoX[i] = nx;
      echoY[i] = ny;
      if (tick < rec.length && rec.interact(f)) _use(nx, ny);
      final dx = echoDx[i];
      if (dx == 0 || dx.abs() > 1) continue; // still, or teleported
      for (final b in boxes) {
        if (ny - ph < b.y - 0.05 && ny > b.top + 0.05 && nx - pw / 2 < b.right && nx + pw / 2 > b.left) {
          final need = dx > 0 ? (nx + pw / 2) - b.left : (nx - pw / 2) - b.right;
          if (need.sign == dx.sign) {
            b.capture();
            _moveX(b, need);
          }
        }
      }
    }
  }

  /// Toggles a lever under feet (x, y). True if one toggled.
  bool _use(double x, double y) {
    for (var i = 0; i < level.levers.length; i++) {
      final l = level.levers[i];
      if (x >= l.x - 0.1 && x <= l.x + 1.1 && y > l.y && y <= l.y + 1.05) {
        leverOn[i] = !leverOn[i];
        events.add(SimEvent.lever);
        return true;
      }
    }
    return false;
  }

  void _updateLasers() {
    for (var i = 0; i < level.lasers.length; i++) {
      final l = level.lasers[i];
      var on = l.period == 0 || (tick + l.phase) % l.period < l.onTicks;
      if (l.offCh != null && channelOn(l.offCh!)) on = false;
      laserOn[i] = on;
      if (l.vertical) continue;
      // Horizontal beam: travel until a wall, then let boxes/Echoes block it.
      final bt = l.y + 0.38, bb = l.y + 0.62;
      var cx = l.x + l.dir;
      while (cx >= 0 && cx < w && !_wallOrDoor(cx, l.y)) {
        cx += l.dir;
      }
      var end = l.dir < 0 ? (cx + 1).toDouble() : cx.toDouble();
      final start = l.dir < 0 ? l.x.toDouble() : l.x + 1.0;
      void block(double bl, double br, double btop, double bbot) {
        if (btop >= bb || bbot <= bt) return;
        if (l.dir < 0 && br > end && bl < start) end = min(start, br);
        if (l.dir > 0 && bl < end && br > start) end = max(start, bl);
      }

      for (final b in boxes) {
        block(b.left, b.right, b.top, b.y);
      }
      for (var k = 0; k < echoes.length; k++) {
        block(echoX[k] - pw / 2, echoX[k] + pw / 2, echoY[k] - ph, echoY[k]);
      }
      laserEnd[i] = end;
    }
  }

  bool _wallOrDoor(int x, int y) {
    if (cells[y * w + x] == cSolid) return true;
    final d = doorAt[y * w + x];
    return d > 0 && !doorOpen[d - 1];
  }

  // ---------------------------------------------------------------- physics

  bool _solid(int cx, int cy, Body b) {
    if (cx < 0 || cx >= w || cy < 0) return true;
    if (cy >= h) return false;
    if (cells[cy * w + cx] == cSolid) return true;
    final d = doorAt[cy * w + cx];
    if (d > 0 && !doorOpen[d - 1]) {
      final inside = b.sl < cx + 1 && b.sr > cx && b.st < cy + 1 && b.sb > cy;
      return !inside;
    }
    return false;
  }

  /// Moves [b] horizontally against tiles. True if it hit something.
  bool _moveX(Body b, double dx) {
    if (dx == 0) return false;
    b.x += dx;
    final y0 = (b.top + _e).floor(), y1 = (b.y - _e).floor();
    if (dx > 0) {
      final c = (b.right - _e).floor();
      for (var y = y0; y <= y1; y++) {
        if (_solid(c, y, b)) {
          b.x = c - b.w / 2;
          return true;
        }
      }
    } else {
      final c = (b.left + _e).floor();
      for (var y = y0; y <= y1; y++) {
        if (_solid(c, y, b)) {
          b.x = c + 1 + b.w / 2;
          return true;
        }
      }
    }
    return false;
  }

  /// Moves [b] vertically. Lands on tiles, ledges and, when [isPlayer],
  /// on movers, boxes and Echo heads. Returns true on landing.
  bool _moveY(Body b, double dy, {required bool isPlayer}) {
    if (dy == 0) return false;
    final prev = b.y;
    b.y += dy;
    final x0 = (b.left + _e).floor(), x1 = (b.right - _e).floor();
    if (dy < 0) {
      final r = (b.top + _e).floor();
      for (var x = x0; x <= x1; x++) {
        if (_solid(x, r, b)) {
          b.y = r + 1 + b.h;
          b.vy = 0;
          return false;
        }
      }
      return false;
    }
    var land = double.infinity;
    var kind = 0, index = -1;
    final r = (b.y - _e).floor();
    for (var x = x0; x <= x1; x++) {
      final oneWay = r >= 0 && r < h && x >= 0 && x < w && cells[r * w + x] == cOneWay && prev <= r + 0.05;
      if (_solid(x, r, b) || oneWay) {
        land = r.toDouble();
        break;
      }
    }
    void top(double t, double l, double rr, double move, int k, int i) {
      if (b.left < rr - 0.05 && b.right > l + 0.05 && prev <= t + 0.05 + move.abs() && b.y >= t && t < land) {
        land = t;
        kind = k;
        index = i;
      }
    }

    for (var i = 0; i < level.movers.length; i++) {
      top(moverY[i], moverX[i], moverX[i] + level.movers[i].w, moverDy[i], 1, i);
    }
    if (isPlayer) {
      for (final bx in boxes) {
        top(bx.top, bx.left, bx.right, 0, 0, -1);
      }
      for (var i = 0; i < echoes.length; i++) {
        top(echoY[i] - ph, echoX[i] - pw / 2, echoX[i] + pw / 2, echoDy[i], 2, i);
      }
    }
    if (land == double.infinity) return false;
    b.y = land;
    b.vy = 0;
    b.grounded = true;
    b.groundKind = kind;
    b.groundIndex = index;
    return true;
  }

  void _carry(Body b, {required bool isPlayer}) {
    double dx = 0, dy = 0;
    if (b.groundKind == 1) {
      dx = moverDx[b.groundIndex];
      dy = moverDy[b.groundIndex];
    } else if (b.groundKind == 2 && b.groundIndex < echoes.length) {
      dx = echoDx[b.groundIndex];
      dy = echoDy[b.groundIndex];
      if (dx.abs() > 1 || dy.abs() > 1) return; // Echo went through a portal
    }
    _moveX(b, dx);
    _moveY(b, dy, isPlayer: isPlayer);
  }

  /// Returns true if Interact was pressed this tick (recorded for Echoes).
  bool _player(SimInput inp) {
    final p = player..capture();
    _carry(p, isPlayer: true);
    final dir = (inp.right ? 1 : 0) - (inp.left ? 1 : 0);
    if (dir != 0) facing = dir;
    final target = dir * runSpeed;
    final a = p.grounded ? (dir == 0 ? decelGround : accelGround) : accelAir;
    final dv = a * dt;
    p.vx = (target - p.vx).abs() <= dv ? target : p.vx + dv * (target - p.vx).sign;

    if (inp.jump && !_prevJump) {
      _jumpBuf = 6;
    } else if (_jumpBuf > 0) {
      _jumpBuf--;
    }
    if (p.grounded) {
      _coyote = 6;
    } else if (_coyote > 0) {
      _coyote--;
    }
    if (_jumpBuf > 0 && _coyote > 0) {
      p.vy = -jumpSpeed;
      _jumpBuf = _coyote = 0;
      events.add(SimEvent.jump);
    }
    if (!inp.jump && _prevJump && p.vy < -5) p.vy = -5; // short hop on release
    _prevJump = inp.jump;
    p.vy = min(p.vy + gravity * dt, maxFall);

    final used = inp.interact && !_prevUse;
    _prevUse = inp.interact;
    if (used && _use(p.x, p.y)) _useTimer = 14;

    final wasGrounded = p.grounded;
    final fallSpeed = p.vy;
    p.grounded = false;
    p.groundKind = 0;
    _movePlayerX(p, p.vx * dt);
    if (_moveY(p, p.vy * dt, isPlayer: true) && !wasGrounded && fallSpeed > 6) {
      _landTimer = 8;
      events.add(SimEvent.land);
    }

    if (_useTimer > 0) _useTimer--;
    if (_landTimer > 0) _landTimer--;
    if (_useTimer > 0) {
      anim = Anim.interact;
    } else if (!p.grounded) {
      anim = p.vy < 0 ? Anim.jump : Anim.fall;
    } else if (_landTimer > 0) {
      anim = Anim.land;
    } else {
      final s = p.vx.abs();
      anim = s > 3.8 ? Anim.run : (s > 0.4 ? Anim.walk : Anim.idle);
    }
    if (p.grounded && p.vx.abs() > 0.4) {
      if (++_stepTimer >= 16) {
        _stepTimer = 0;
        events.add(SimEvent.step);
      }
    } else {
      _stepTimer = 12;
    }
    return used;
  }

  void _movePlayerX(Body p, double dx) {
    if (_moveX(p, dx)) p.vx = 0;
    if (dx == 0) return;
    for (final b in boxes) {
      final overlapY = p.top < b.y - 0.05 && p.y > b.top + 0.05;
      if (!overlapY || p.left >= b.right || p.right <= b.left) continue;
      b.capture();
      if (dx > 0) {
        _moveX(b, p.right - b.left);
        if (b.left < p.right) p.x = b.left - p.w / 2;
      } else {
        _moveX(b, p.left - b.right);
        if (b.right > p.left) p.x = b.right + p.w / 2;
      }
    }
  }

  void _moveBoxes() {
    for (final b in boxes) {
      b.capture();
      _carry(b, isPlayer: false);
      b.vy = min(b.vy + gravity * dt, maxFall);
      b.grounded = false;
      b.groundKind = 0;
      _moveY(b, b.vy * dt, isPlayer: false);
    }
  }

  void _portals() {
    final p = player, cy = p.y - ph / 2;
    var inside = false;
    for (final pt in level.portals) {
      if (p.x >= pt.x && p.x <= pt.x + 1 && cy >= pt.y && cy <= pt.y + 1) {
        inside = true;
        if (!_inPortal) {
          p.x = pt.tx + 0.5;
          p.y = pt.ty + 1.0;
          p.vy = 0;
          p.groundKind = 0;
          events.add(SimEvent.portal);
        }
        break;
      }
    }
    _inPortal = inside;
  }

  void _hazards() {
    final p = player;
    final l = p.x - 0.22, r = p.x + 0.22, t = p.y - 0.8, b = p.y - 0.04;
    bool hit(double rl, double rr, double rt, double rb) => l < rr && r > rl && t < rb && b > rt;
    var dead = p.y > h + 1;
    for (var y = max(0, t.floor()); !dead && y <= min(h - 1, b.floor()); y++) {
      for (var x = max(0, l.floor()); x <= min(w - 1, r.floor()); x++) {
        if (cells[y * w + x] == cSpikes && hit(x + 0.1, x + 0.9, y + 0.45, y + 1.0)) dead = true;
      }
    }
    for (var i = 0; !dead && i < level.lasers.length; i++) {
      if (!laserOn[i]) continue;
      final z = level.lasers[i];
      if (z.vertical) {
        dead = hit(z.x + 0.38, z.x + 0.62, z.y.toDouble(), (z.y + z.len).toDouble());
      } else {
        final a = z.dir < 0 ? laserEnd[i] : z.x + 1.0, c = z.dir < 0 ? z.x.toDouble() : laserEnd[i];
        dead = hit(a, c, z.y + 0.38, z.y + 0.62);
      }
    }
    if (dead) {
      status = SimStatus.dead;
      deaths++;
      events.add(SimEvent.death);
      return;
    }
    final ex = level.exitX, ey = level.exitY;
    if (p.x >= ex + 0.1 && p.x <= ex + 0.9 && p.y > ey + 0.4 && p.y <= ey + 1.05) {
      status = SimStatus.won;
      events.add(SimEvent.win);
    }
  }

  /// Stars for a win: fewer deaths, more stars.
  int get stars => deaths == 0 ? 3 : (deaths <= 3 ? 2 : 1);
}
