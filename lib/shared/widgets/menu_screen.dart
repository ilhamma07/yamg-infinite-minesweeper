import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/settings/application/theme_provider.dart';

/// Settings screen that shows account info with a theme navigation
/// button embedded in the account content.
class SettingsMenuScreen extends ConsumerWidget {
  const SettingsMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              // Header
              Center(
                child: Text(
                  'SETTINGS',
                  style: TextStyle(
                    color: AppTheme.hudAccent,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 4,
                  ),
                ),
              ),
              const SizedBox(height: 32),
              // Account content (includes theme button)
              const Expanded(child: AccountBody()),
            ],
          ),
        ),
      ),
    );
  }
}
