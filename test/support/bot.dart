import 'package:time_echo/game/levels/commands.dart';
import 'package:time_echo/game/systems/simulation.dart';

/// Plays a level's reference solution through the real simulation using
/// only the same inputs a player has (left/right/jump/interact/rewind).
class Bot {
  Bot(this.sim);
  final Sim sim;
  final input = SimInput();
  String failure = '';

  /// Runs every take. True if the level is won. With [stopAtTick] the
  /// final take pauses at that tick (used for store screenshots).
  bool solve(List<List<Object>> takes, {int? stopAtTick}) {
    _stopAt = null;
    for (var t = 0; t < takes.length; t++) {
      if (t == takes.length - 1) _stopAt = stopAtTick;
      if (!_take(takes[t].cast<Cmd>(), t)) return false;
    }
    return sim.status == SimStatus.won;
  }

  int? _stopAt;

  bool _take(List<Cmd> cmds, int take) {
    for (var c = 0; c < cmds.length; c++) {
      final cmd = cmds[c];
      if (cmd is EndTake) {
        if (!sim.rewind()) return _fail('take $take: rewind refused');
        continue;
      }
      if (!_run(cmd)) return _fail('take $take cmd $c ${cmd.runtimeType}: ${sim.status.name} at x=${sim.player.x.toStringAsFixed(2)} y=${sim.player.y.toStringAsFixed(2)} tick ${sim.tick}');
      if (sim.status == SimStatus.won) return true;
    }
    return true;
  }

  bool _fail(String m) {
    failure = m;
    return false;
  }

  bool _run(Cmd cmd) {
    var jumped = false, airborne = false, startDir = 0;
    for (var n = 0; n < 900; n++) {
      if (_stopAt != null && sim.tick >= _stopAt!) return false;
      if (sim.status == SimStatus.won) return true;
      if (sim.status != SimStatus.playing) return false;
      final p = sim.player;
      input.clear();
      switch (cmd) {
        case Go(:final x, :final stop):
          final dx = x - p.x;
          if (stop) {
            final brake = p.vx * p.vx / (2 * (p.grounded ? Sim.decelGround : Sim.accelAir)) + 0.02;
            if (dx.abs() < 0.1 && p.vx.abs() < 0.5 && p.grounded) return true;
            final coasting = p.vx.sign == dx.sign && dx.abs() <= brake;
            if (dx.abs() > 0.06 && !coasting) _steer(dx);
          } else {
            if (startDir == 0) startDir = dx >= 0 ? 1 : -1;
            if (dx * startDir <= 0) return true;
            _steer(dx);
          }
        case Jump(:final x):
          if (!jumped) {
            if (p.grounded) {
              input.jump = true;
              jumped = true;
            }
          } else {
            if (!p.grounded) airborne = true;
            if (airborne && p.grounded) return true;
            input.jump = p.vy < 0 || !airborne;
          }
          final dx = x - p.x;
          final brake = p.vx * p.vx / (2 * Sim.accelAir) + 0.02;
          if (dx.abs() > 0.05 && !(p.vx.sign == dx.sign && dx.abs() <= brake)) _steer(dx);
        case Wait(:final ticks):
          if (n >= ticks) return true;
        case WaitUntil(:final test):
          if (test(sim)) return true;
        case Use():
          if (n == 0) {
            input.interact = true;
          } else {
            return true;
          }
        case EndTake():
          return true;
      }
      sim.step(input);
    }
    return false;
  }

  void _steer(double dx) {
    if (dx > 0) {
      input.right = true;
    } else {
      input.left = true;
    }
  }
}
