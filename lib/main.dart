import 'package:firebase_core/firebase_core.dart';
import 'dart:ui';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'core/firebase_env.dart';
import 'core/theme.dart';
import 'features/settings/application/theme_provider.dart';
import 'shared/widgets/main_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase + Google Sign-In are best-effort. Bad/missing config must degrade
  // to offline (core game still runs), not crash before runApp.
  try {
    await Firebase.initializeApp(options: FirebaseEnv.options);

    // Crashlytics — catch all unhandled Flutter errors
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };

    // Initialize Google Sign-In (required by google_sign_in v7+)
    await GoogleSignIn.instance.initialize(serverClientId: FirebaseEnv.serverClientId);
  } catch (e, stack) {
    // Cloud sync, leaderboards, and ads stay inactive; the game runs offline.
    debugPrint('Firebase/Google Sign-In init failed, running offline: $e\n$stack');
  }

  // Lock orientation to portrait for consistent gameplay
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const ProviderScope(child: InfiniteMinesweeperApp()));
}

class InfiniteMinesweeperApp extends ConsumerWidget {
  const InfiniteMinesweeperApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch theme changes to rebuild the entire app.
    // The ThemeNotifier already calls AppTheme.setTheme() and updates
    // SystemChrome, so we only need to watch for rebuilds here.
    ref.watch(themeProvider);

    // Note: Guest sign-in happens automatically in AccountNotifier._init()
    // when the accountProvider is first read (e.g., from AccountScreen).

    return MaterialApp(
      title: 'YAMG: Infinite Minesweeper',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeData,
      home: const MainShell(),
    );
  }
}
