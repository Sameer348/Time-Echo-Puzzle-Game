import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../widgets/common.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TimeBackground(
          child: SafeArea(
            child: Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(8, 8, 16, 0), child: ScreenHeader(title: 'Credits')),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: const GlassPanel(
                        child: Column(children: [
                          Text('TIME ECHO', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 8, color: EchoColors.cyan)),
                          Text('PLAY WITH YOUR PAST', style: TextStyle(color: EchoColors.textDim, letterSpacing: 4)),
                          SizedBox(height: 20),
                          _Line('Game design, code & levels', 'The Time Echo team'),
                          _Line('Art', 'Procedural vector art, drawn in code'),
                          _Line('Music & sound', 'Synthesised from scratch (original)'),
                          _Line('Engine', 'Flutter & Flame (open source)'),
                          SizedBox(height: 16),
                          Text('Thank you for playing.\nEvery Echo you recorded was you.',
                              textAlign: TextAlign.center, style: TextStyle(color: EchoColors.textDim, height: 1.5)),
                          SizedBox(height: 12),
                          Text('No ads · No accounts · No tracking · Works offline',
                              textAlign: TextAlign.center, style: TextStyle(color: EchoColors.lime, fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.role, this.who);
  final String role, who;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          Text(role.toUpperCase(), style: const TextStyle(color: EchoColors.violet, fontSize: 11, letterSpacing: 2)),
          Text(who, textAlign: TextAlign.center),
        ]),
      );
}
