import 'package:flutter/material.dart';

abstract final class EchoColors {
  static const night = Color(0xFF060816);
  static const deep = Color(0xFF0E1230);
  static const panel = Color(0xFF151A3E);
  static const panelHi = Color(0xFF232A5C);
  static const cyan = Color(0xFF4DF3FF);
  static const violet = Color(0xFF9B6BFF);
  static const magenta = Color(0xFFFF4D9A);
  static const amber = Color(0xFFFFC24B);
  static const lime = Color(0xFF7CFF8A);
  static const text = Color(0xFFEAF2FF);
  static const textDim = Color(0xFF9AA6D6);

  /// Accent per world.
  static const worlds = [
    Color(0xFF4DF3FF),
    Color(0xFFFFB45C),
    Color(0xFF7CFF8A),
    Color(0xFFFF4D9A),
    Color(0xFFB98CFF),
  ];

  /// Colour of each switch channel a, b, c, … (doors match their plates).
  static const channels = [
    Color(0xFF4DF3FF),
    Color(0xFFFFC24B),
    Color(0xFF7CFF8A),
    Color(0xFFFF6FB5),
    Color(0xFFB98CFF),
    Color(0xFFFF8A4D),
  ];
  static Color channel(String ch) => channels[(ch.codeUnitAt(0) - 97) % channels.length];
}

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: EchoColors.cyan,
      brightness: Brightness.dark,
      surface: EchoColors.panel,
      primary: EchoColors.cyan,
    ),
    scaffoldBackgroundColor: EchoColors.night,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: EchoColors.text, displayColor: EchoColors.text),
    sliderTheme: const SliderThemeData(
      activeTrackColor: EchoColors.cyan,
      thumbColor: EchoColors.cyan,
      inactiveTrackColor: EchoColors.panelHi,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? EchoColors.night : EchoColors.textDim),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? EchoColors.cyan : EchoColors.panelHi),
    ),
  );
}
