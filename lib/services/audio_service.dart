import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'local_storage.dart';

/// Every sound in assets/audio (synthesised by tool/generate_audio.dart).
enum Sfx { click, step, jump, land, record, rewind, echo, plate, door, lever, portal, death, complete }

/// Sound effects and the music loop. Silent until [init] runs, so widget
/// tests never touch the audio plugin. Reads volumes from [LocalStorage].
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  static const _voices = 3;
  final Map<Sfx, List<AudioPlayer>> _fx = {};
  final Map<Sfx, int> _next = {};
  AudioPlayer? _music;
  bool _ready = false;
  bool _foreground = true;
  bool _inGame = false;

  LocalStorage get _s => LocalStorage.instance;
  double get _sfxVol => _s.muted ? 0 : _s.sfxVolume;
  double get _musicVol => _s.muted ? 0 : _s.musicVolume * 0.6;

  Future<void> init() async {
    if (_ready) return;
    try {
      // iOS ambient: respects the silent switch and mixes with other audio.
      // Android: never takes audio focus from the user's own music.
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
      for (final s in Sfx.values) {
        final players = <AudioPlayer>[];
        for (var i = 0; i < _voices; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(AssetSource('audio/${s.name}.wav'));
          players.add(p);
        }
        _fx[s] = players;
      }
      _ready = true;
      await refresh();
    } catch (e) {
      // Audio is a nicety: the game must still run without it.
      debugPrint('Audio unavailable: $e');
    }
  }

  /// Light haptic tap where the device supports it (setting-controlled).
  void haptic({bool strong = false}) {
    if (!_s.haptics) return;
    unawaited(strong ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact());
  }

  void play(Sfx s) {
    final players = _fx[s];
    if (!_ready || players == null || _sfxVol == 0 || !_foreground) return;
    final i = _next[s] ?? 0;
    _next[s] = (i + 1) % players.length;
    final p = players[i];
    unawaited(
      p
          .stop()
          .then((_) => p.setVolume(_sfxVol))
          .then((_) => p.resume())
          .catchError((_) {}),
    );
  }

  /// Music plays in menus and in game, never while the app is hidden.
  Future<void> setForeground(bool fg) async {
    _foreground = fg;
    await refresh();
  }

  /// Slightly quieter music while a level is being played.
  Future<void> setInGame(bool inGame) async {
    _inGame = inGame;
    await refresh();
  }

  /// Applies the current volume settings.
  Future<void> refresh() async {
    if (!_ready) return;
    try {
      final vol = _musicVol * (_inGame ? 0.7 : 1);
      if (vol == 0 || !_foreground) {
        await _music?.pause();
        return;
      }
      var m = _music;
      if (m == null) {
        m = _music = AudioPlayer();
        await m.setReleaseMode(ReleaseMode.loop);
        await m.setSource(AssetSource('audio/music.m4a'));
      }
      await m.setVolume(vol);
      if (m.state != PlayerState.playing) await m.resume();
    } catch (e) {
      debugPrint('Music unavailable: $e');
    }
  }
}
