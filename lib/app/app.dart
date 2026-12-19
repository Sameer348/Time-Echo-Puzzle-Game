import 'package:flutter/material.dart';

import '../screens/splash/splash_screen.dart';
import '../services/audio_service.dart';
import 'theme.dart';

class TimeEchoApp extends StatefulWidget {
  const TimeEchoApp({super.key, this.splash = const Duration(milliseconds: 1800)});
  final Duration splash;

  @override
  State<TimeEchoApp> createState() => _TimeEchoAppState();
}

class _TimeEchoAppState extends State<TimeEchoApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AudioService.instance.setForeground(state == AppLifecycleState.resumed);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Time Echo',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: SplashScreen(duration: widget.splash),
      );
}
