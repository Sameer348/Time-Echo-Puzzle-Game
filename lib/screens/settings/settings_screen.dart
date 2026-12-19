import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../services/audio_service.dart';
import '../../services/local_storage.dart';
import '../../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = LocalStorage.instance;
    void save() {
      unawaited(s.saveSettings());
      unawaited(AudioService.instance.refresh());
    }

    return Scaffold(
      body: TimeBackground(
        accent: EchoColors.violet,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) => Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(8, 8, 16, 0), child: ScreenHeader(title: 'Settings')),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      GlassPanel(
                        border: EchoColors.violet,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Column(children: [
                          _slider('Music', Icons.music_note_rounded, s.musicVolume, (v) {
                            s.musicVolume = v;
                            save();
                          }),
                          _slider('Sound effects', Icons.graphic_eq_rounded, s.sfxVolume, (v) {
                            s.sfxVolume = v;
                            save();
                          }),
                          _switch('Mute all', Icons.volume_off_rounded, s.muted, (v) {
                            s.muted = v;
                            save();
                          }),
                          _switch('Haptics', Icons.vibration_rounded, s.haptics, (v) {
                            s.haptics = v;
                            save();
                          }),
                          _switch('Level hints', Icons.lightbulb_outline_rounded, s.hints, (v) {
                            s.hints = v;
                            save();
                          }),
                          _switch('Reduced effects', Icons.blur_off_rounded, s.reducedEffects, (v) {
                            s.reducedEffects = v;
                            save();
                          }),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: NeonButton(
                          label: 'Reset progress',
                          icon: Icons.delete_outline_rounded,
                          color: EchoColors.magenta,
                          filled: false,
                          onTap: () => _confirmReset(context),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text('All progress and settings stay on this device. Time Echo has no accounts, ads or tracking.',
                          textAlign: TextAlign.center, style: TextStyle(color: EchoColors.textDim, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _slider(String label, IconData icon, double v, ValueChanged<double> on) => Row(children: [
        Icon(icon, color: EchoColors.textDim),
        const SizedBox(width: 12),
        SizedBox(width: 120, child: Text(label)),
        Expanded(child: Slider(value: v, onChanged: on, label: '${(v * 100).round()}%', semanticFormatterCallback: (x) => '$label ${(x * 100).round()}%')),
      ]);

  Widget _switch(String label, IconData icon, bool v, ValueChanged<bool> on) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: Icon(icon, color: EchoColors.textDim),
        title: Text(label),
        value: v,
        onChanged: on,
      );

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: EchoColors.panel,
        title: const Text('Reset all progress?'),
        content: const Text('Every completed level and star will be erased. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Reset', style: TextStyle(color: EchoColors.magenta))),
        ],
      ),
    );
    if (ok == true) await LocalStorage.instance.resetProgress();
  }
}
