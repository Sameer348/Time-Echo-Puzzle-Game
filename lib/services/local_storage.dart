import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/levels/level_catalog.dart';

/// Best result for one level.
class LevelRecord {
  const LevelRecord(this.stars, this.bestTicks, this.echoes);
  final int stars;
  final int bestTicks; // fastest final take, 60 ticks = 1 s
  final int echoes;
}

/// Progress and settings, kept only on this device (SharedPreferences).
/// Nothing is ever sent anywhere.
class LocalStorage extends ChangeNotifier {
  LocalStorage._();
  static final LocalStorage instance = LocalStorage._();

  static const _progressKey = 'progress_v1';

  SharedPreferences? _prefs;
  final Map<int, LevelRecord> _records = {};

  double musicVolume = 0.6;
  double sfxVolume = 0.8;
  bool muted = false;
  bool haptics = true;
  bool hints = true;
  bool reducedEffects = false;

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    musicVolume = (p.getDouble('musicVolume') ?? musicVolume).clamp(0, 1);
    sfxVolume = (p.getDouble('sfxVolume') ?? sfxVolume).clamp(0, 1);
    muted = p.getBool('muted') ?? muted;
    haptics = p.getBool('haptics') ?? haptics;
    hints = p.getBool('hints') ?? hints;
    reducedEffects = p.getBool('reducedEffects') ?? reducedEffects;
    _records.clear();
    String? raw;
    try {
      raw = p.getString(_progressKey);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        m.forEach((k, v) {
          final n = int.parse(k);
          final r = (v as List).cast<int>();
          if (n >= 1 && n <= totalLevels && r.length == 3) {
            _records[n] = LevelRecord(r[0].clamp(1, 3), r[1], r[2]);
          }
        });
      }
    } catch (e) {
      // Corrupt save: keep a backup so nothing is silently lost.
      debugPrint('Progress unreadable, starting fresh: $e');
      if (raw != null) await p.setString('${_progressKey}_corrupt', raw);
      _records.clear();
    }
    notifyListeners();
  }

  LevelRecord? record(int n) => _records[n];
  bool isCompleted(int n) => _records.containsKey(n);
  bool isUnlocked(int n) => n == 1 || isCompleted(n - 1);
  bool isWorldUnlocked(int w) => isUnlocked((w - 1) * perWorld + 1);

  int get completedCount => _records.length;
  int get totalStars => _records.values.fold(0, (a, r) => a + r.stars);

  int worldCompleted(int w) =>
      [for (var i = 1; i <= perWorld; i++) (w - 1) * perWorld + i].where(isCompleted).length;

  int worldStars(int w) => [
        for (var i = 1; i <= perWorld; i++) _records[(w - 1) * perWorld + i]?.stars ?? 0,
      ].fold(0, (a, b) => a + b);

  /// First level not yet completed, or the last level.
  int get nextLevel {
    for (var n = 1; n <= totalLevels; n++) {
      if (!isCompleted(n)) return n;
    }
    return totalLevels;
  }

  /// Saves a win, keeping the best of each value. True if anything improved.
  Future<bool> recordWin(int n, int stars, int ticks, int echoes) async {
    final old = _records[n];
    final best = LevelRecord(
      old == null || stars > old.stars ? stars : old.stars,
      old == null || ticks < old.bestTicks ? ticks : old.bestTicks,
      old == null || echoes < old.echoes ? echoes : old.echoes,
    );
    final improved = old == null || best.stars > old.stars || best.bestTicks < old.bestTicks;
    _records[n] = best;
    notifyListeners();
    await _prefs?.setString(
      _progressKey,
      jsonEncode({
        for (final e in _records.entries) '${e.key}': [e.value.stars, e.value.bestTicks, e.value.echoes],
      }),
    );
    return improved;
  }

  Future<void> saveSettings() async {
    final p = _prefs;
    notifyListeners();
    if (p == null) return;
    await p.setDouble('musicVolume', musicVolume);
    await p.setDouble('sfxVolume', sfxVolume);
    await p.setBool('muted', muted);
    await p.setBool('haptics', haptics);
    await p.setBool('hints', hints);
    await p.setBool('reducedEffects', reducedEffects);
  }

  Future<void> resetProgress() async {
    _records.clear();
    notifyListeners();
    await _prefs?.remove(_progressKey);
  }
}
