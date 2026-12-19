// Renders the real game into raw store screenshots at exact device sizes.
// Run from the project root (not part of the normal test suite):
//   flutter test tool/store_screenshots_test.dart
//   python3 tool/make_store_assets.py   # adds captions, feature graphic
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:time_echo/app/theme.dart';
import 'package:time_echo/game/levels/level_catalog.dart';
import 'package:time_echo/game/systems/simulation.dart';
import 'package:time_echo/game/time_echo_game.dart';
import 'package:time_echo/screens/gameplay/gameplay_screen.dart';
import 'package:time_echo/screens/home/home_screen.dart';
import 'package:time_echo/screens/worlds/worlds_screen.dart';
import 'package:time_echo/services/local_storage.dart';

import '../test/support/bot.dart';

/// name, logical size, device pixel ratio (logical × dpr = store size).
const devices = [
  ('iphone_6.9', Size(956, 440), 3.0), // 2868 × 1320
  ('ipad_13', Size(1376, 1032), 2.0), // 2752 × 2064
  ('android_phone', Size(960, 540), 2.0), // 1920 × 1080
  ('android_tablet_7', Size(1280, 800), 1.5), // 1920 × 1200
  ('android_tablet_10', Size(1280, 800), 2.0), // 2560 × 1600
];

Future<void> _loadFonts() async {
  final exe = Platform.resolvedExecutable; // <flutter>/bin/cache/artifacts/engine/…/flutter_tester
  final dir = '${exe.substring(0, exe.indexOf('/bin/cache/'))}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final n in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    roboto.addFont(f(n));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
}

/// Plays a level's solution into [g]: all Echo takes, then [fraction] of the
/// final take (1 = to the exit).
void _replay(TimeEchoGame g, int level, double fraction) {
  final l = levels[level - 1];
  final probe = Sim(l);
  Bot(probe).solve(l.solution);
  final full = probe.tick;
  Bot(g.sim).solve(l.solution, stopAtTick: fraction >= 1 ? null : (full * fraction).round());
}

void main() {
  final key = GlobalKey();

  setUpAll(() async {
    await _loadFonts();
  });

  Future<void> shoot(WidgetTester t, String device, String name, Size size, double dpr, Widget home,
      {Future<void> Function()? after, Duration settle = const Duration(milliseconds: 900)}) async {
    t.view.physicalSize = size * dpr;
    t.view.devicePixelRatio = dpr;
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home),
    ));
    // Real 60 fps frames: the game clamps long frames, so step finely.
    for (var i = 0; i < settle.inMilliseconds ~/ 16; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    if (after != null) await after();
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final img = await boundary.toImage(pixelRatio: dpr);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final out = File('store/raw/$device/$name.png')..createSync(recursive: true);
      out.writeAsBytesSync(png!.buffer.asUint8List());
    });
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10)); // drain HUD timers
  }

  for (final (device, size, dpr) in devices) {
    testWidgets('screenshots $device', (t) async {
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues({});
      final store = LocalStorage.instance;
      await store.load();
      for (var n = 1; n <= 27; n++) {
        await store.recordWin(n, n % 4 == 0 ? 2 : 3, 400, 1);
      }

      GameplayScreen level(int n, double f) => GameplayScreen(number: n, onGame: (g) => _replay(g, n, f));

      TimeEchoGame? rewinding;
      await shoot(t, device, '1_echo_ladder', size, dpr, level(8, 0.62));
      await shoot(t, device, '2_rewind', size, dpr,
          GameplayScreen(
            number: 5,
            onGame: (g) {
              rewinding = g;
              final take = levels[4].solution.first;
              Bot(g.sim).solve([take.sublist(0, take.length - 1), const []]);
            },
          ), after: () async {
        rewinding!.rewind();
        await t.pump(const Duration(milliseconds: 150));
        await t.pump(const Duration(milliseconds: 150));
      });
      await shoot(t, device, '3_echo_tower', size, dpr, level(61, 0.7));
      await shoot(t, device, '4_lasers', size, dpr, level(48, 0.45));
      await shoot(t, device, '5_box_shield', size, dpr, level(44, 0.55));
      await shoot(t, device, '6_lift', size, dpr, level(62, 0.72));
      await shoot(t, device, '7_complete', size, dpr, level(20, 1), settle: const Duration(milliseconds: 2000));
      await shoot(t, device, '8_worlds', size, dpr, const WorldsScreen());
      await shoot(t, device, '9_home', size, dpr, const HomeScreen());
      t.view.reset();
    });
  }
}
