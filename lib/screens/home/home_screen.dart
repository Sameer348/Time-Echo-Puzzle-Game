import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../game/levels/level_catalog.dart';
import '../../services/local_storage.dart';
import '../../widgets/common.dart';
import '../credits/credits_screen.dart';
import '../gameplay/gameplay_screen.dart';
import '../settings/settings_screen.dart';
import '../worlds/worlds_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _go(BuildContext c, Widget s) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => s));

  @override
  Widget build(BuildContext context) {
    final store = LocalStorage.instance;
    return Scaffold(
      body: TimeBackground(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 40),
                  child: Row(children: [
                    Expanded(child: const _Title()),
                    const SizedBox(width: 24),
                    SizedBox(
                      width: 280,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        NeonButton(
                          label: store.completedCount == 0 ? 'Play' : 'Continue ${_label(store.nextLevel)}',
                          icon: Icons.play_arrow_rounded,
                          width: 280,
                          onTap: () => _go(context, GameplayScreen(number: store.nextLevel)),
                        ),
                        const SizedBox(height: 12),
                        NeonButton(
                            label: 'Select World',
                            icon: Icons.public_rounded,
                            filled: false,
                            width: 280,
                            onTap: () => _go(context, const WorldsScreen())),
                        const SizedBox(height: 12),
                        NeonButton(
                            label: 'Settings',
                            icon: Icons.tune_rounded,
                            filled: false,
                            width: 280,
                            color: EchoColors.violet,
                            onTap: () => _go(context, const SettingsScreen())),
                        const SizedBox(height: 12),
                        NeonButton(
                            label: 'Credits',
                            icon: Icons.info_outline_rounded,
                            filled: false,
                            width: 280,
                            color: EchoColors.textDim,
                            onTap: () => _go(context, const CreditsScreen())),
                        const SizedBox(height: 14),
                        Text('${store.completedCount}/$totalLevels levels · ${store.totalStars} ★',
                            style: const TextStyle(color: EchoColors.textDim)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _label(int n) => '${(n - 1) ~/ perWorld + 1}-${(n - 1) % perWorld + 1}';
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        ShaderMask(
          shaderCallback: (r) => const LinearGradient(colors: [EchoColors.cyan, EchoColors.violet]).createShader(r),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('TIME ECHO',
                style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, letterSpacing: 10, color: Colors.white)),
          ),
        ),
        const Text('PLAY WITH YOUR PAST',
            style: TextStyle(color: EchoColors.textDim, letterSpacing: 6, fontWeight: FontWeight.w600)),
        const SizedBox(height: 18),
        const Text('Record a take. Rewind. Your past self repeats it\nwhile you solve the rest.',
            style: TextStyle(color: EchoColors.textDim, height: 1.5)),
      ]);
}
