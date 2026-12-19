import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';

import '../app/theme.dart';
import '../models/echo_recording.dart';
import '../models/level_data.dart';
import '../services/audio_service.dart';
import '../services/local_storage.dart';
import 'components/character_painter.dart';
import 'components/effects.dart';
import 'components/level_painter.dart';
import 'systems/simulation.dart';

enum GamePhase { playing, rewinding, paused, dead, won }

/// Renders a [Sim] and runs it at a fixed 60 Hz. The HUD (Flutter widgets)
/// writes [input] and calls the time controls; it listens to the notifiers.
class TimeEchoGame extends FlameGame {
  TimeEchoGame(this.level);

  final LevelData level;
  late final Sim sim = Sim(level);
  late final LevelPainter _painter = LevelPainter(level);
  final _char = CharacterPainter();
  final _fx = Particles();
  final input = SimInput();

  final phase = ValueNotifier(GamePhase.playing);
  late final echoCount = ValueNotifier(sim.echoes.length);
  late final clock = ValueNotifier(sim.tick);
  final toast = ValueNotifier<String?>(null);
  String failReason = '';

  static const rewindTime = 0.9;
  double _acc = 0, _t = 0, _camX = 0, _timer = 0, _toastT = 0;
  bool _ending = false;
  EchoRecording? _ghost; // take being rewound
  late final List<double> _doorAnim = List.filled(level.doors.length, 0);
  final _overlay = Paint();

  AudioService get _audio => AudioService.instance;

  @override
  Color backgroundColor() => EchoColors.night;

  @override
  Future<void> onLoad() async {
    _fx.reduced = LocalStorage.instance.reducedEffects;
    _camX = _targetCam(sim.player.x);
    _startTake(first: true);
  }

  @override
  void onRemove() {
    _painter.dispose();
    super.onRemove();
  }

  double get _scale => size.y / level.height;
  double get _viewW => size.x / _scale;

  double _targetCam(double x) {
    if (!isLoaded && size.x == 0) return 0;
    final w = _viewW;
    if (level.width <= w) return (level.width - w) / 2;
    return (x - w * 0.42).clamp(0.0, level.width - w);
  }

  // ------------------------------------------------------------ controls

  void rewind() {
    if (phase.value != GamePhase.playing || _ending) return;
    if (sim.slotsLeft <= 0) {
      _say(level.echoes == 0 ? 'No Echoes needed here' : 'All Echo slots used — undo one first');
      return;
    }
    if (sim.recording.length < 20) {
      _say('Move first, then rewind');
      return;
    }
    final take = sim.recording;
    if (!sim.rewind()) return;
    _ghost = take;
    _timer = 0;
    input.clear();
    phase.value = GamePhase.rewinding;
    _audio.play(Sfx.rewind);
    _audio.haptic(strong: true);
  }

  void retryTake() {
    sim.retryTake();
    _startTake();
  }

  void undoEcho() {
    sim.undoEcho();
    _startTake();
  }

  void restartLevel() {
    sim.restartLevel();
    _startTake(first: true);
  }

  void pause() {
    if (phase.value == GamePhase.rewinding) _startTake(); // finish the rewind first
    if (phase.value == GamePhase.playing) {
      input.clear();
      phase.value = GamePhase.paused;
    }
  }

  void resume() {
    if (phase.value == GamePhase.paused) phase.value = GamePhase.playing;
  }

  void _say(String s) {
    toast.value = s;
    _toastT = 2.2;
  }

  void _startTake({bool first = false}) {
    _ending = false;
    _ghost = null;
    _acc = 0;
    input.clear();
    echoCount.value = sim.echoes.length;
    clock.value = sim.tick;
    phase.value = GamePhase.playing;
    _fx.clear();
    _fx.spawn(sim.player.x, sim.player.y - 0.45, EchoColors.cyan, count: 16, speed: 2.5, spread: 0.4);
    if (!first) _audio.play(sim.echoes.isEmpty ? Sfx.record : Sfx.echo);
  }

  // -------------------------------------------------------------- update

  @override
  void update(double dt) {
    super.update(dt);
    dt = min(dt, 0.05);
    _t += dt;
    _fx.update(dt);
    if (_toastT > 0 && (_toastT -= dt) <= 0) toast.value = null;
    for (var i = 0; i < _doorAnim.length; i++) {
      final target = sim.doorOpen[i] ? 1.0 : 0.0;
      _doorAnim[i] += (target - _doorAnim[i]) * min(1, dt * 10);
    }

    switch (phase.value) {
      case GamePhase.playing:
        if (_ending) {
          _timer += dt;
          if (_timer > 0.8) {
            _ending = false;
            phase.value = sim.status == SimStatus.won ? GamePhase.won : GamePhase.dead;
          }
        } else {
          _acc += dt;
          while (_acc >= Sim.dt && sim.status == SimStatus.playing) {
            sim.step(input);
            _acc -= Sim.dt;
            _handleEvents();
          }
          if (sim.tick % 6 == 0) clock.value = sim.tick;
          if (sim.status != SimStatus.playing) _end();
        }
      case GamePhase.rewinding:
        _timer += dt;
        final g = _ghost;
        if (g != null && g.length > 0) {
          final f = g.frame(((1 - _timer / rewindTime).clamp(0.0, 1.0) * (g.length - 1)).round());
          _fx.spawn(g.x(f), g.y(f) - 0.45, EchoColors.cyan, count: 2, speed: 1.5, life: 0.5, size: 0.05);
        }
        if (_timer >= rewindTime) _startTake();
      case GamePhase.paused || GamePhase.dead || GamePhase.won:
        break;
    }

    final focus = phase.value == GamePhase.rewinding && _ghost != null && _ghost!.length > 0
        ? _ghost!.x(_ghost!.frame(((1 - _timer / rewindTime).clamp(0.0, 1.0) * (_ghost!.length - 1)).round()))
        : sim.player.x;
    _camX += (_targetCam(focus) - _camX) * min(1, dt * 6);
  }

  void _end() {
    _ending = true;
    _timer = 0;
    input.clear();
    final p = sim.player;
    switch (sim.status) {
      case SimStatus.won:
        _audio.play(Sfx.complete);
        _audio.haptic(strong: true);
        _fx.spawn(p.x, p.y - 0.5, EchoColors.amber, count: 40, speed: 5, life: 1.0, size: 0.08);
      case SimStatus.dead || SimStatus.timeout:
        failReason = sim.status == SimStatus.timeout ? 'The timeline ran out.' : 'Your timeline collapsed.';
        if (sim.status == SimStatus.timeout) _audio.play(Sfx.death);
        _fx.spawn(p.x, p.y - 0.45, EchoColors.magenta, count: 36, speed: 5, life: 0.8, gravity: 6);
      case SimStatus.playing:
        break;
    }
  }

  void _handleEvents() {
    final p = sim.player;
    for (final e in sim.events) {
      switch (e) {
        case SimEvent.step:
          _audio.play(Sfx.step);
        case SimEvent.jump:
          _audio.play(Sfx.jump);
          _fx.spawn(p.x, p.y, const Color(0xFF9AA6D6), count: 6, speed: 1.5, life: 0.35, size: 0.05);
        case SimEvent.land:
          _audio.play(Sfx.land);
          _fx.spawn(p.x, p.y, const Color(0xFF9AA6D6), count: 8, speed: 2, life: 0.35, size: 0.05);
        case SimEvent.plateOn:
          _audio.play(Sfx.plate);
          _audio.haptic();
        case SimEvent.plateOff:
          break;
        case SimEvent.doorOpen:
          _audio.play(Sfx.door);
        case SimEvent.lever:
          _audio.play(Sfx.lever);
          _audio.haptic();
        case SimEvent.portal:
          _audio.play(Sfx.portal);
          _fx.spawn(p.x, p.y - 0.45, EchoColors.violet, count: 24, speed: 3.5, life: 0.6);
        case SimEvent.death:
          _audio.play(Sfx.death);
          _audio.haptic(strong: true);
        case SimEvent.win:
          break;
      }
    }
  }

  // -------------------------------------------------------------- render

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final s = _scale;
    _painter.drawBackground(canvas, Size(size.x, size.y), _camX, s, _t);
    canvas.save();
    canvas.scale(s);
    canvas.translate(-_camX, 0);
    _painter.drawStatic(canvas);
    _painter.drawDynamic(canvas, sim, _doorAnim, _t);
    _drawEchoes(canvas);

    final p = sim.player;
    final hidden = sim.status == SimStatus.dead || sim.status == SimStatus.timeout || phase.value == GamePhase.rewinding;
    if (!hidden && !(sim.status == SimStatus.won && _timer > 0.3)) {
      _char.draw(canvas, x: p.x, y: p.y, facing: sim.facing, anim: sim.anim, t: _t);
    }
    final g = _ghost;
    if (phase.value == GamePhase.rewinding && g != null && g.length > 0) {
      final f = g.frame(((1 - _timer / rewindTime).clamp(0.0, 1.0) * (g.length - 1)).round());
      _char.draw(canvas, x: g.x(f), y: g.y(f), facing: g.facing(f), anim: g.anim(f), t: _t, echo: true);
    }
    _fx.render(canvas);
    canvas.restore();

    if (phase.value == GamePhase.rewinding) _drawRewindOverlay(canvas);
  }

  void _drawEchoes(Canvas c) {
    for (var i = 0; i < sim.echoes.length; i++) {
      final rec = sim.echoes[i];
      final f = rec.frame(max(0, sim.tick - 1));
      final x = sim.echoX[i], y = sim.echoY[i];
      // Ghost trail from the recording itself: no extra state needed.
      if (!LocalStorage.instance.reducedEffects) {
        var px = x, py = y;
        for (var k = 1; k <= 6; k++) {
          final fk = rec.frame(max(0, sim.tick - 1 - k * 3));
          final tx = rec.x(fk), ty = rec.y(fk);
          if ((tx - px).abs() > 1 || (ty - py).abs() > 1) break; // portal jump
          _overlay
            ..blendMode = BlendMode.plus
            ..color = EchoColors.cyan.withValues(alpha: 0.18 * (1 - k / 7));
          c.drawCircle(Offset(tx, ty - 0.45), 0.22 - k * 0.02, _overlay);
          px = tx;
          py = ty;
        }
        _overlay.blendMode = BlendMode.srcOver;
      }
      final done = sim.tick >= rec.length;
      _char.draw(c,
          x: x,
          y: y,
          facing: rec.facing(f),
          anim: done ? Anim.idle : rec.anim(f),
          t: _t + i,
          echo: true,
          alpha: 0.85 + 0.15 * sin(_t * 4 + i));
    }
  }

  void _drawRewindOverlay(Canvas c) {
    final k = (_timer / rewindTime).clamp(0.0, 1.0);
    final a = sin(pi * k);
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    _overlay
      ..blendMode = BlendMode.srcOver
      ..color = const Color(0xFF1A3C8F).withValues(alpha: 0.28 * a);
    c.drawRect(rect, _overlay);
    _overlay.color = EchoColors.cyan.withValues(alpha: 0.08 * a);
    final step = max(4.0, size.y / 90);
    for (var y = (k * 40) % step; y < size.y; y += step * 2) {
      c.drawRect(Rect.fromLTWH(0, y, size.x, step * 0.5), _overlay);
    }
    // Clock hands spinning backwards in the centre.
    final cx = Offset(size.x / 2, size.y / 2);
    final r = size.y * 0.18;
    _overlay
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = EchoColors.cyan.withValues(alpha: 0.5 * a);
    c.drawCircle(cx, r, _overlay);
    final ang = -k * 6 * pi;
    c.drawLine(cx, cx + Offset(cos(ang), sin(ang)) * r * 0.8, _overlay);
    c.drawLine(cx, cx + Offset(cos(ang / 12), sin(ang / 12)) * r * 0.5, _overlay);
    _overlay.style = PaintingStyle.fill;
  }
}
