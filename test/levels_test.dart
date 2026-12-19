import 'package:flutter_test/flutter_test.dart';
import 'package:time_echo/game/levels/level_catalog.dart';
import 'package:time_echo/game/systems/simulation.dart';
import 'package:time_echo/models/level_data.dart';

import 'support/bot.dart';

void main() {
  test('there are 100 levels, 20 per world, all different', () {
    expect(levels.length, 100);
    for (var w = 1; w <= 5; w++) {
      expect(levels.where((l) => l.world == w).length, 20);
    }
    String sig(LevelData l) => [
          l.rows.join(),
          for (final p in l.plates) 'p${p.x},${p.y}',
          for (final d in l.doors) 'd${d.x}${d.inverse}',
          for (final v in l.levers) 'v${v.x}',
          for (final z in l.lasers) 'z${z.x},${z.period}',
          for (final m in l.movers) 'm${m.x1},${m.y2}',
          for (final b in l.boxes) 'b${b.x}',
          for (final q in l.portals) 'q${q.x}',
        ].join('|');
    expect(levels.map(sig).toSet().length, 100);
    expect(levels.map((l) => l.name).toSet().length, 100);
  });

  for (final l in levels) {
    test('level ${l.number} "${l.name}" is solvable with ${l.echoes} Echoes', () {
      final sim = Sim(l);
      final bot = Bot(sim);
      expect(bot.solve(l.solution), isTrue, reason: bot.failure);
      expect(sim.echoes.length, l.echoes);
      if (l.echoes > 0) {
        // The final route must depend on the Echoes.
        final alone = Bot(Sim(l));
        expect(alone.solve([l.solution.last]), isFalse, reason: 'solvable without Echoes');
      }
    });
  }
}
