import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/settings_tiles.dart';
import '../application/feedback_provider.dart';
import '../application/theme_provider.dart';

/// Main settings screen: appearance, feedback toggles, and an account link.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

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
              const SizedBox(height: 12),
              Row(
                children: [
                  if (Navigator.of(context).canPop())
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.hudText.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppTheme.hudText.withValues(alpha: 0.1),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back,
                          size: 20,
                          color: AppTheme.hudText.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    'SETTINGS',
                    style: TextStyle(
                      color: AppTheme.hudAccent,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 4,
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 36),
                ],
              ),
              const SizedBox(height: 32),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionLabel(text: 'APPEARANCE'),
                      const SizedBox(height: 12),
                      NavTile(
                        icon: Icons.palette_outlined,
                        title: 'THEME',
                        subtitle: 'Change game colors',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const ThemeScreen()),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SectionLabel(text: 'FEEDBACK'),
                      const SizedBox(height: 12),
                      SwitchTile(
                        icon: Icons.volume_up_outlined,
                        title: 'SOUND',
                        subtitle: 'Play sound effects',
                        value: ref.watch(soundEnabledProvider),
                        onChanged: (v) =>
                            ref.read(soundEnabledProvider.notifier).set(v),
                      ),
                      const SizedBox(height: 10),
                      SwitchTile(
                        icon: Icons.vibration,
                        title: 'HAPTICS',
                        subtitle: 'Vibrate on actions',
                        value: ref.watch(hapticsEnabledProvider),
                        onChanged: (v) =>
                            ref.read(hapticsEnabledProvider.notifier).set(v),
                      ),
                      const SizedBox(height: 24),
                      SectionLabel(text: 'CONTROLS'),
                      const SizedBox(height: 12),
                      SwitchTile(
                        icon: Icons.touch_app_outlined,
                        title: 'TAP TO REVEAL',
                        subtitle: 'Single tap reveals, long-press flags',
                        value: ref.watch(revealOnTapProvider),
                        onChanged: (v) =>
                            ref.read(revealOnTapProvider.notifier).set(v),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen theme picker, navigated to from the Settings screen.
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTheme = ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              // Back button + header
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.hudText.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.hudText.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back,
                        size: 20,
                        color: AppTheme.hudText.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'THEME',
                    style: TextStyle(
                      color: AppTheme.hudAccent,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 4,
                    ),
                  ),
                  const Spacer(),
                  // Invisible spacer to center the title
                  const SizedBox(width: 36),
                ],
              ),
              const SizedBox(height: 24),
              // Theme grid
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.only(bottom: 20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.3,
                  ),
                  itemCount: GameThemeType.values.length,
                  itemBuilder: (context, index) {
                    final type = GameThemeType.values[index];
                    final isSelected = type == currentTheme;
                    return _ThemeCard(
                      type: type,
                      isSelected: isSelected,
                      onTap: () {
                        ref.read(themeProvider.notifier).setTheme(type);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card showing a mini-preview of a theme's colors.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.type, required this.isSelected, required this.onTap});

  final GameThemeType type;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = AppTheme.colorsFor(type);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: scheme.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? scheme.hudAccent : scheme.cellHiddenBorder,
            width: isSelected ? 2.0 : 1.0,
          ),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mini grid preview — 4x3 cells
            Expanded(child: _MiniGrid(scheme: scheme)),
            const SizedBox(height: 8),
            // Theme name
            Row(
              children: [
                if (isSelected)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_circle, size: 14, color: scheme.hudAccent),
                  ),
                Expanded(
                  child: Text(
                    type.displayName,
                    style: TextStyle(
                      color: scheme.hudText,
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      fontFamily: 'monospace',
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders a tiny grid preview showing hidden, revealed, flagged, and mine
/// colors to give the user a feel for the theme.
class _MiniGrid extends StatelessWidget {
  const _MiniGrid({required this.scheme});

  final GameColorScheme scheme;

  // Grid layout: each cell type is represented in the mini preview
  // 0 = hidden, 1 = revealed (with number), 2 = flagged, 3 = mine
  static const _layout = [
    [1, 0, 0, 2],
    [0, 1, 1, 0],
    [0, 3, 1, 0],
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellW = (constraints.maxWidth - 3 * 2) / 4;
        final cellH = (constraints.maxHeight - 2 * 2) / 3;
        final cellSize = cellW < cellH ? cellW : cellH;
        final radius = cellSize * 0.15;

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (row) {
              return Padding(
                padding: EdgeInsets.only(bottom: row < 2 ? 2 : 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(4, (col) {
                    final type = _layout[row][col];
                    final color = switch (type) {
                      1 => scheme.cellRevealed,
                      2 => scheme.cellFlagged,
                      3 => scheme.cellMine,
                      _ => scheme.cellHidden,
                    };
                    final borderColor = switch (type) {
                      1 => scheme.cellRevealedBorder,
                      _ => scheme.cellHiddenBorder,
                    };

                    return Container(
                      width: cellSize,
                      height: cellSize,
                      margin: EdgeInsets.only(right: col < 3 ? 2 : 0),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(radius),
                        border: Border.all(color: borderColor, width: 0.5),
                      ),
                      child: type == 1
                          ? Center(
                              child: Text(
                                '${row + col + 1}',
                                style: TextStyle(
                                  color: scheme.colorForNumber(row + col + 1),
                                  fontSize: cellSize * 0.4,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            )
                          : null,
                    );
                  }),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
