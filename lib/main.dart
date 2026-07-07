import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/firebase_env.dart';
import 'core/theme.dart';
import 'features/settings/application/theme_provider.dart';
import 'shared/widgets/main_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables and initialize Firebase
  await FirebaseEnv.init();
  await Firebase.initializeApp(
    options: FirebaseEnv.options,
  );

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
      title: 'Infinite Minesweeper',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeData,
      home: const MainShell(),
    );
  }
}
