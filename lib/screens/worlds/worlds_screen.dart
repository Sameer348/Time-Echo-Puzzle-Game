import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../game/levels/level_catalog.dart';
import '../../services/local_storage.dart';
import '../../widgets/common.dart';
import '../levels/levels_screen.dart';

class WorldsScreen extends StatelessWidget {
  const WorldsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = LocalStorage.instance;
    return Scaffold(
      body: TimeBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(8, 8, 16, 0), child: ScreenHeader(title: 'Select World')),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(20),
                  itemCount: worlds.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, i) {
                    final w = i + 1;
                    final open = store.isWorldUnlocked(w);
                    final c = EchoColors.worlds[i];
                    return Semantics(
                      button: true,
                      enabled: open,
                      label: 'World $w ${worlds[i].name}${open ? '' : ', locked'}',
                      child: GestureDetector(
                        onTap: open
                            ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LevelsScreen(world: w)))
                            : null,
                        child: AnimatedOpacity(
                          opacity: open ? 1 : 0.5,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            width: 220,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [c.withValues(alpha: 0.22), EchoColors.panel.withValues(alpha: 0.9)],
                              ),
                              border: Border.all(color: c.withValues(alpha: 0.6)),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('WORLD $w', style: TextStyle(color: c, letterSpacing: 3, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Text(worlds[i].name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 8),
                              Expanded(
                                child: Text(worlds[i].tagline,
                                    overflow: TextOverflow.fade, style: const TextStyle(color: EchoColors.textDim, height: 1.4)),
                              ),
                              if (open) ...[
                                LinearProgressIndicator(
                                  value: store.worldCompleted(w) / perWorld,
                                  color: c,
                                  backgroundColor: EchoColors.panelHi,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                const SizedBox(height: 8),
                                Text('${store.worldCompleted(w)}/$perWorld · ${store.worldStars(w)} ★',
                                    style: const TextStyle(color: EchoColors.textDim)),
                              ] else
                                const Row(children: [
                                  Icon(Icons.lock_rounded, size: 18, color: EchoColors.textDim),
                                  SizedBox(width: 6),
                                  Expanded(child: Text('Finish the previous world', style: TextStyle(color: EchoColors.textDim))),
                                ]),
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
