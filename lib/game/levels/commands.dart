import '../systems/simulation.dart';

/// Steps of a level's reference solution, run by test/support/bot.dart.
sealed class Cmd {
  const Cmd();
}

/// Walk to x. With [stop] the player halts there; otherwise the step ends as
/// soon as x is passed, keeping momentum.
class Go extends Cmd {
  const Go(this.x, {this.stop = true});
  final double x;
  final bool stop;
}

/// Jump (when grounded) steering to x; ends on landing.
class Jump extends Cmd {
  const Jump(this.x);
  final double x;
}

class Wait extends Cmd {
  const Wait(this.ticks);
  final int ticks;
}

class WaitUntil extends Cmd {
  const WaitUntil(this.test);
  final bool Function(Sim) test;
}

/// Press Interact (pulls a lever).
class Use extends Cmd {
  const Use();
}

/// Press Rewind: the take becomes an Echo.
class EndTake extends Cmd {
  const EndTake();
}
