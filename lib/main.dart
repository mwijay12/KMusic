import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app_brand.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'services/audio_handler.dart';
import 'services/library_scanner.dart';
import 'services/radio_browser_service.dart';
import 'services/storage_service.dart';
import 'state/music_controller.dart';
import 'state/radio_controller.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';
import 'widgets/animated_artwork_canvas.dart';

const kAudioServiceConfig = AudioServiceConfig(
  androidNotificationChannelId: 'com.audenic.player.playback',
  androidNotificationChannelName: '$appName Playback',
  androidNotificationIcon: 'drawable/ic_notification_audenic',
  androidNotificationOngoing: false,
  androidStopForegroundOnPause: false,
  androidResumeOnClick: false,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep decoded image cache lean to avoid GC pauses and memory pressure.
  PaintingBinding.instance.imageCache.maximumSize = 180;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 64 << 20;
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(kSystemBarStyle);

  final audioHandler = AudenicAudioHandler();
  try {
    await AudioService.init(
      builder: () => audioHandler,
      config: kAudioServiceConfig,
    ).timeout(const Duration(seconds: 8));
  } catch (_) {
    // Keep the same local player if the Android service binds late or fails.
  }

  final storage = await StorageService.create();
  final showOnboarding = !storage.loadOnboardingCompleted();
  final scanner = LibraryScanner(storage);
  final controller = MusicController(
    storage: storage,
    scanner: scanner,
    audioHandler: audioHandler,
  );
  final radio = RadioController(
    musicController: controller,
    browser: RadioBrowserService(),
  );
  unawaited(controller.initialize());
  unawaited(radio.initialize());

  runApp(
    AudenicApp(
      controller: controller,
      radio: radio,
      showOnboarding: showOnboarding,
      showSplash: true,
    ),
  );
}

class AudenicApp extends StatelessWidget {
  const AudenicApp({
    super.key,
    required this.controller,
    required this.radio,
    this.showOnboarding = false,
    this.showSplash = false,
  });

  final MusicController controller;
  final RadioController radio;
  final bool showOnboarding;
  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<MusicController>.value(value: controller),
        ChangeNotifierProvider<RadioController>.value(value: radio),
      ],
      child: MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        navigatorObservers: [appRouteObserver],
        builder: (_, child) => AudenicSystemBars(child: child!),
        theme: buildAudenicTheme(AudenicPalette.amoledDark),
        home: _SplashGate(
          showSplash: showSplash,
          child: showOnboarding ? const OnboardingScreen() : const HomeShell(),
        ),
      ),
    );
  }
}

/// Shows the animated Audenic splash over the real home until its entrance
/// completes, then fades it away. The app underneath is already laid out, so
/// the reveal is seamless.
class _SplashGate extends StatefulWidget {
  const _SplashGate({required this.child, required this.showSplash});

  final Widget child;
  final bool showSplash;

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  late bool _showSplash;

  @override
  void initState() {
    super.initState();
    _showSplash = widget.showSplash;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        if (_showSplash)
          Positioned.fill(
            child: AbsorbPointer(
              child: SplashScreen(
                onFinished: () => setState(() => _showSplash = false),
              ),
            ),
          ),
      ],
    );
  }
}
