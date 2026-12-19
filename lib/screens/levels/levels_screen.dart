import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../game/levels/level_catalog.dart';
import '../../services/local_storage.dart';
import '../../widgets/common.dart';
import '../gameplay/gameplay_screen.dart';

class LevelsScreen extends StatelessWidget {
  const LevelsScreen({super.key, required this.world});
  final int world;

  @override
  Widget build(BuildContext context) {
    final store = LocalStorage.instance;
    final c = EchoColors.worlds[world - 1];
    return Scaffold(
      body: TimeBackground(
        accent: c,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                child: ScreenHeader(
                  title: 'World $world · ${worlds[world - 1].name}',
                  trailing: Text('${store.worldStars(world)}/${perWorld * 3} ★',
                      style: const TextStyle(color: EchoColors.amber, fontWeight: FontWeight.w700)),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 120, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1),
                  itemCount: perWorld,
                  itemBuilder: (context, i) {
                    final n = (world - 1) * perWorld + i + 1;
                    final l = levels[n - 1];
                    final open = store.isUnlocked(n);
                    final rec = store.record(n);
                    return Semantics(
                      button: true,
                      enabled: open,
                      label: 'Level ${i + 1} ${l.name}${open ? '' : ', locked'}${rec != null ? ', ${rec.stars} stars' : ''}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: open
                            ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GameplayScreen(number: n)))
                            : null,
                        child: Ink(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            color: open ? EchoColors.panel.withValues(alpha: 0.9) : EchoColors.panel.withValues(alpha: 0.4),
                            border: Border.all(color: (rec != null ? c : EchoColors.panelHi).withValues(alpha: open ? 0.8 : 0.3)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              if (open)
                                Text('${i + 1}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: rec != null ? c : EchoColors.text))
                              else
                                const Icon(Icons.lock_rounded, color: EchoColors.textDim),
                              const SizedBox(height: 2),
                              Text(l.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10, color: EchoColors.textDim)),
                              const SizedBox(height: 4),
                              if (rec != null) Stars(rec.stars, size: 13) else if (l.echoes > 0 && open)
                                Text('${l.echoes} Echo${l.echoes > 1 ? 'es' : ''}', style: const TextStyle(fontSize: 10, color: EchoColors.cyan)),
                            ]),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
