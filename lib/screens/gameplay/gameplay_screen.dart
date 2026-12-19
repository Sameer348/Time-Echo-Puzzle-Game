import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../game/levels/level_catalog.dart';
import '../../game/time_echo_game.dart';
import '../../services/audio_service.dart';
import '../../services/local_storage.dart';
import '../../widgets/common.dart';
import '../credits/credits_screen.dart';
import '../settings/settings_screen.dart';
import 'controls.dart';

class GameplayScreen extends StatefulWidget {
  const GameplayScreen({super.key, required this.number, this.onGame});
  final int number;

  /// Test hook: prepare the game (e.g. replay takes) before it starts.
  @visibleForTesting
  final void Function(TimeEchoGame game)? onGame;

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen> with WidgetsBindingObserver {
  late final level = levels[widget.number - 1];
  late final game = TimeEchoGame(level);
  bool _showHint = true;
  bool _improved = false;
  Timer? _hintTimer;

  LocalStorage get _store => LocalStorage.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    game.phase.addListener(_onPhase);
    widget.onGame?.call(game);
    unawaited(AudioService.instance.setInGame(true));
    _hintTimer = Timer(const Duration(seconds: 9), () {
      if (mounted) setState(() => _showHint = false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    game.phase.removeListener(_onPhase);
    _hintTimer?.cancel();
    unawaited(AudioService.instance.setInGame(false));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) game.pause();
  }

  Future<void> _onPhase() async {
    if (game.phase.value == GamePhase.won) {
      final s = game.sim;
      final improved = await _store.recordWin(level.number, s.stars, s.tick, s.echoes.length);
      if (mounted) setState(() => _improved = improved);
    } else if (mounted) {
      setState(() {});
    }
  }

  void _open(Widget screen, {bool replace = false}) {
    final route = MaterialPageRoute<void>(builder: (_) => screen);
    replace ? Navigator.of(context).pushReplacement(route) : Navigator.of(context).push(route);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        game.phase.value == GamePhase.paused ? Navigator.of(context).pop() : game.pause();
      },
      child: Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          GameWidget(game: game),
          SafeArea(child: _hud()),
          ValueListenableBuilder(
            valueListenable: game.phase,
            builder: (_, p, _) => switch (p) {
              GamePhase.paused => _pauseMenu(),
              GamePhase.won => _completeMenu(),
              GamePhase.dead => _failMenu(),
              _ => const SizedBox.shrink(),
            },
          ),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------ HUD

  Widget _hud() {
    final i = game.input;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(children: [
        Row(children: [
          BarButton(icon: Icons.pause_rounded, tooltip: 'Pause', onTap: game.pause),
          const SizedBox(width: 12),
          Flexible(
            child: Text('${level.world}-${level.indexInWorld}  ${level.name.toUpperCase()}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2, fontSize: 14)),
          ),
          const SizedBox(width: 12),
          ValueListenableBuilder(
            valueListenable: game.clock,
            builder: (_, t, _) => Text(formatTicks(t),
                style: const TextStyle(color: EchoColors.textDim, fontFeatures: [FontFeature.tabularFigures()])),
          ),
          const Spacer(),
          ValueListenableBuilder(valueListenable: game.echoCount, builder: (_, n, _) => _echoSlots(n)),
          const SizedBox(width: 10),
          ValueListenableBuilder(
            valueListenable: game.echoCount,
            builder: (_, n, _) => BarButton(
                icon: Icons.undo_rounded, tooltip: 'Undo last Echo', onTap: n == 0 ? null : game.undoEcho),
          ),
          const SizedBox(width: 8),
          BarButton(icon: Icons.replay_rounded, tooltip: 'Retry take (keeps Echoes)', onTap: game.retryTake),
        ]),
        const SizedBox(height: 6),
        AnimatedOpacity(
          opacity: _showHint && _store.hints ? 1 : 0,
          duration: const Duration(milliseconds: 400),
          child: _pill(level.hint, EchoColors.cyan),
        ),
        ValueListenableBuilder(
          valueListenable: game.toast,
          builder: (_, t, _) => AnimatedOpacity(
            opacity: t == null ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: Padding(padding: const EdgeInsets.only(top: 6), child: _pill(t ?? '', EchoColors.amber)),
          ),
        ),
        const Spacer(),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          HoldButton(icon: Icons.arrow_back_rounded, label: 'Move left', onChanged: (v) => i.left = v),
          const SizedBox(width: 14),
          HoldButton(icon: Icons.arrow_forward_rounded, label: 'Move right', onChanged: (v) => i.right = v),
          const Spacer(),
          HoldButton(
              icon: Icons.back_hand_rounded,
              label: 'Use',
              size: 60,
              color: EchoColors.amber,
              onChanged: (v) => i.interact = v),
          const SizedBox(width: 12),
          ValueListenableBuilder(
            valueListenable: game.echoCount,
            builder: (_, n, _) => HoldButton(
              icon: Icons.history_rounded,
              label: 'Rewind and record an Echo',
              size: 66,
              color: n < level.echoes ? EchoColors.cyan : EchoColors.textDim,
              badge: '${level.echoes - n}',
              onChanged: (v) {
                if (v) game.rewind();
              },
            ),
          ),
          const SizedBox(width: 12),
          HoldButton(
              icon: Icons.keyboard_double_arrow_up_rounded,
              label: 'Jump',
              size: 88,
              color: EchoColors.violet,
              onChanged: (v) => i.jump = v),
        ]),
      ]),
    );
  }

  Widget _echoSlots(int used) {
    if (level.echoes == 0) return const SizedBox.shrink();
    return Semantics(
      label: '$used of ${level.echoes} Echoes recorded',
      child: Row(children: [
        for (var k = 0; k < level.echoes; k++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: k < used ? EchoColors.cyan : Colors.transparent,
              border: Border.all(color: EchoColors.cyan, width: 1.5),
              boxShadow: k < used ? [const BoxShadow(color: EchoColors.cyan, blurRadius: 8)] : null,
            ),
          ),
      ]),
    );
  }

  Widget _pill(String text, Color c) => Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: EchoColors.night.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.withValues(alpha: 0.45)),
        ),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: c, fontSize: 13, height: 1.3)),
      );

  // ---------------------------------------------------------------- menus

  Widget _menu({required String title, Widget? body, required List<Widget> actions, Color color = EchoColors.cyan}) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.55),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.94, end: 1),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: GlassPanel(
                border: color,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(title,
                        style: TextStyle(color: color, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 4)),
                    if (body != null) ...[const SizedBox(height: 12), body],
                    const SizedBox(height: 16),
                    Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: actions),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pauseMenu() => _menu(
        title: 'PAUSED',
        body: Text('${level.world}-${level.indexInWorld} · ${level.name}', style: const TextStyle(color: EchoColors.textDim)),
        actions: [
          NeonButton(label: 'Resume', icon: Icons.play_arrow_rounded, onTap: game.resume),
          NeonButton(label: 'Retry take', icon: Icons.replay_rounded, filled: false, onTap: game.retryTake),
          NeonButton(label: 'Restart level', icon: Icons.restart_alt_rounded, filled: false, onTap: game.restartLevel),
          NeonButton(
              label: 'Settings',
              icon: Icons.tune_rounded,
              filled: false,
              onTap: () => _open(const SettingsScreen())),
          NeonButton(
              label: 'Levels',
              icon: Icons.grid_view_rounded,
              filled: false,
              color: EchoColors.textDim,
              onTap: () => Navigator.of(context).pop()),
        ],
      );

  Widget _completeMenu() {
    final s = game.sim;
    final last = level.number == totalLevels;
    return _menu(
      title: 'TIMELINE RESTORED',
      color: EchoColors.amber,
      body: Column(children: [
        Stars(s.stars, size: 34),
        const SizedBox(height: 8),
        Text('Time ${formatTicks(s.tick)} · ${s.echoes.length} Echo${s.echoes.length == 1 ? '' : 'es'} · ${s.deaths} fall${s.deaths == 1 ? '' : 's'}',
            style: const TextStyle(color: EchoColors.textDim)),
        if (_improved) const Padding(padding: EdgeInsets.only(top: 6), child: Text('New best!', style: TextStyle(color: EchoColors.lime))),
      ]),
      actions: [
        NeonButton(
          label: last ? 'Finale' : 'Next',
          icon: Icons.arrow_forward_rounded,
          color: EchoColors.amber,
          onTap: () => _open(last ? const CreditsScreen() : GameplayScreen(number: level.number + 1), replace: true),
        ),
        NeonButton(label: 'Replay', icon: Icons.replay_rounded, filled: false, onTap: game.restartLevel),
        NeonButton(
            label: 'Levels',
            icon: Icons.grid_view_rounded,
            filled: false,
            color: EchoColors.textDim,
            onTap: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _failMenu() => _menu(
        title: 'PARADOX',
        color: EchoColors.magenta,
        body: Text('${game.failReason}\nRetry the take: your Echoes are kept.',
            textAlign: TextAlign.center, style: const TextStyle(color: EchoColors.textDim, height: 1.4)),
        actions: [
          NeonButton(label: 'Retry take', icon: Icons.replay_rounded, color: EchoColors.magenta, onTap: game.retryTake),
          if (game.sim.echoes.isNotEmpty)
            NeonButton(label: 'Undo Echo', icon: Icons.undo_rounded, filled: false, onTap: game.undoEcho),
          NeonButton(label: 'Restart level', icon: Icons.restart_alt_rounded, filled: false, onTap: game.restartLevel),
          NeonButton(
              label: 'Levels',
              icon: Icons.grid_view_rounded,
              filled: false,
              color: EchoColors.textDim,
              onTap: () => Navigator.of(context).pop()),
        ],
      );
}
