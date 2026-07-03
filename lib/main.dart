import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'features/settings/application/theme_provider.dart';
import 'shared/widgets/main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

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

    return MaterialApp(
      title: 'Infinite Minesweeper',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeData,
      home: const MainShell(),
    );
  }
}
