import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:time_echo/app/app.dart';
import 'package:time_echo/game/time_echo_game.dart';
import 'package:time_echo/game/levels/level_catalog.dart';
import 'package:time_echo/screens/gameplay/gameplay_screen.dart';
import 'package:time_echo/services/local_storage.dart';

/// Lets a route transition start and finish (input is ignored meanwhile).
Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
}

void main() {
  final store = LocalStorage.instance;

  group('local storage', () {
    test('wins are saved, kept at their best, and reload after restart', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      expect(store.isUnlocked(1), isTrue);
      expect(store.isUnlocked(2), isFalse);
      expect(await store.recordWin(1, 2, 600, 1), isTrue);
      expect(await store.recordWin(1, 1, 900, 2), isFalse); // worse: kept best
      expect(store.record(1)!.stars, 2);
      expect(store.record(1)!.bestTicks, 600);
      expect(store.isUnlocked(2), isTrue);
      await store.load(); // simulates reopening the app
      expect(store.record(1)!.bestTicks, 600);
      expect(store.nextLevel, 2);
    });

    test('worlds unlock after the last level of the previous world', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      expect(store.isWorldUnlocked(2), isFalse);
      for (var n = 1; n <= perWorld; n++) {
        await store.recordWin(n, 3, 100, 0);
      }
      expect(store.isWorldUnlocked(2), isTrue);
      expect(store.worldStars(1), 60);
    });

    test('settings persist and corrupt progress is backed up, not crashed on', () async {
      SharedPreferences.setMockInitialValues({'progress_v1': '{not json', 'musicVolume': 5.0});
      await store.load();
      expect(store.completedCount, 0);
      expect(store.musicVolume, 1); // clamped
      final p = await SharedPreferences.getInstance();
      expect(p.getString('progress_v1_corrupt'), '{not json');
      store
        ..muted = true
        ..sfxVolume = 0.3;
      await store.saveSettings();
      await store.load();
      expect(store.muted, isTrue);
      expect(store.sfxVolume, 0.3);
    });

    test('out-of-range level ids in saves are ignored', () async {
      SharedPreferences.setMockInitialValues({
        'progress_v1': jsonEncode({'0': [3, 1, 0], '101': [3, 1, 0], '5': [9, 100, 1]}),
      });
      await store.load();
      expect(store.completedCount, 1);
      expect(store.record(5)!.stars, 3);
    });

    test('reset erases progress', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      await store.recordWin(1, 3, 100, 0);
      await store.resetProgress();
      await store.load();
      expect(store.completedCount, 0);
    });
  });

  group('screens', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
    });

    testWidgets('splash leads to the main menu and every menu button works', (t) async {
      await t.binding.setSurfaceSize(const Size(844, 390));
      await t.pumpWidget(const TimeEchoApp(splash: Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 50));
      await settle(t);
      expect(find.text('PLAY'), findsOneWidget);

      await t.tap(find.text('SELECT WORLD'));
      await settle(t);
      expect(find.text('The Beginning'), findsOneWidget);
      await t.tap(find.text('The Beginning'));
      await settle(t);
      expect(find.text('First Steps'), findsOneWidget);
      await t.tap(find.byTooltip('Back'));
      await settle(t);
      await t.tap(find.byTooltip('Back'));
      await settle(t);

      await t.tap(find.text('SETTINGS'));
      await settle(t);
      final muted = store.muted; // singleton: earlier tests may have changed it
      await t.tap(find.text('Mute all'));
      await t.pump();
      expect(store.muted, !muted);
      await t.tap(find.byTooltip('Back'));
      await settle(t);

      await t.tap(find.text('CREDITS'));
      await settle(t);
      expect(find.textContaining('No ads'), findsOneWidget);
      await t.binding.setSurfaceSize(null);
    });

    testWidgets('gameplay HUD pauses and resumes', (t) async {
      await t.binding.setSurfaceSize(const Size(844, 390));
      await t.pumpWidget(const MaterialApp(home: GameplayScreen(number: 5)));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('FIRST ECHO'), findsOneWidget);
      await t.tap(find.byTooltip('Pause'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('PAUSED'), findsOneWidget);
      await t.tap(find.text('RESUME'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('PAUSED'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10)); // let the hint timer finish
      await t.binding.setSurfaceSize(null);
    });

    test('game time controls follow the phase rules', () {
      final g = TimeEchoGame(levels[4]);
      g.pause();
      expect(g.phase.value, GamePhase.paused);
      g.rewind(); // ignored while paused
      expect(g.sim.echoes, isEmpty);
      g.resume();
      expect(g.phase.value, GamePhase.playing);
      g.rewind(); // nothing recorded yet
      expect(g.sim.echoes, isEmpty);
      expect(g.toast.value, isNotNull);
      // Pausing mid-rewind completes the rewind, so the HUD count is right.
      for (var k = 0; k < 40; k++) {
        g.sim.step(g.input..right = true);
      }
      g.rewind();
      expect(g.phase.value, GamePhase.rewinding);
      g.pause();
      expect(g.phase.value, GamePhase.paused);
      expect(g.echoCount.value, 1);
    });
  });
}
