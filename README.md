# Time Echo — Play With Your Past

A 2D time-loop puzzle platformer made with **Flutter + Flame** for Android and iOS (phones and tablets, landscape).

Record a take, press **Rewind**, and a glowing Echo of yourself replays every step while you play alongside it. 100 handcrafted levels in 5 worlds. No ads, no login, no tracking, fully offline.

![Play with your past](store/ios/screenshots/iphone_6.9/1_echo_ladder.png)

| | |
|---|---|
| ![](store/android/screenshots/phone/3_echo_tower.png) | ![](store/android/screenshots/phone/5_box_shield.png) |
| ![](store/android/screenshots/phone/2_rewind.png) | ![](store/android/screenshots/phone/7_complete.png) |

## How it plays

Play → Record → Rewind → Replay → Solve.

- **Rewind** ends the current take; it becomes an Echo and the level restarts with it. Each level gives exactly as many Echo slots as its solution needs.
- Echoes replay recorded positions exactly (bit-for-bit), press plates, pull levers, push crates, block laser beams, and you can stand on their heads.
- **Retry take** keeps your Echoes; **Undo Echo** removes the last one; **Restart level** clears them.
- Stars: 3 for no falls, 2 for up to three, 1 otherwise.

Mechanics: pressure plates, doors (multi-switch AND doors), energy barriers that close when powered, levers, timed gates, vertical and horizontal lasers (switchable and pulsing), moving platforms, powered lifts, pushable crates, portals, hidden passages, jump-through ledges, Echo stacking.

## Worlds

1. **The Beginning** — movement, first Echo, pressure plates
2. **Forgotten Chambers** — levers, moving platforms, timed gates, crates, delayed Echoes
3. **The Time Lab** — lasers, crate shields, portals, double switches
4. **Broken Timeline** — Echo towers, lifts, hidden portal rooms, 3–4 Echo chains
5. **The Final Paradox** — combinations, ending with a 6-Echo finale

## Project layout

```
lib/
  main.dart, app/            app, theme
  models/                    level_data.dart, echo_recording.dart
  game/
    time_echo_game.dart      Flame game: fixed 60 Hz loop, camera, rewind effect
    systems/simulation.dart  pure-Dart world: physics, collisions, puzzles, time loop
    levels/                  level_builder.dart (rooms + solutions), level_catalog.dart (100 levels)
    components/              level, character and particle painters (procedural art)
  screens/                   splash, home, worlds, levels, gameplay (HUD + menus), settings, credits
  services/                  local_storage.dart (SharedPreferences), audio_service.dart
test/                        simulation, all-100-levels solver, storage and widget tests
tool/                        audio synth, icon art, store screenshot generator
store/                       store listings, icons, feature graphic, captioned screenshots
docs/                        privacy policy (GitHub Pages)
```

## Quality checks

```bash
flutter analyze
```

```bash
flutter test
```

`test/levels_test.dart` plays every level's reference solution through the real simulation with only player inputs (left/right/jump/use/rewind), and also checks that levels with Echoes **cannot** be finished by the final route alone.

## Regenerating assets

```bash
dart run tool/generate_audio.dart && afconvert -f m4af -d aac -b 64000 assets/audio/music.wav assets/audio/music.m4a && rm assets/audio/music.wav
```

```bash
python3 tool/make_icons.py
```

```bash
flutter test tool/store_screenshots_test.dart && python3 tool/make_store_assets.py
```

## Privacy

No data is collected. Progress and settings stay on the device (excluded from cloud backup). No Internet permission. See [docs/privacy-policy.html](docs/privacy-policy.html).

Release steps: [RELEASE.md](RELEASE.md). Store texts: [store/listing](store/listing).
