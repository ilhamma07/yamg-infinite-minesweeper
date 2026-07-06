import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../application/inventory_provider.dart';
import '../../application/score_provider.dart';

/// Heads-Up Display showing score, power-ups (with buy buttons), and pause.
class GameHud extends ConsumerWidget {
  const GameHud({super.key, this.onPause, this.onHintUsed});

  final VoidCallback? onPause;

  /// Called when the hint badge is tapped (caller handles useHint + camera pan).
  final VoidCallback? onHintUsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(scoreProvider);
    final inventory = ref.watch(inventoryProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.hudBackground,
        border: Border(
          bottom: BorderSide(color: AppTheme.cellHiddenBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          // Score display
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SCORE',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  score.displayScore,
                  style: TextStyle(
                    color: AppTheme.hudScore,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),

          // Extra lives — always visible
          _PowerUpBadge(
            icon: Icons.favorite,
            count: inventory.lives,
            iconColor: AppTheme.powerUpLife,
            onBuy: () {
              // TODO: In-app purchase for extra lives
            },
          ),

          const SizedBox(width: 6),

          // Hints — always visible, tappable to use
          _PowerUpBadge(
            icon: Icons.lightbulb_outline,
            count: inventory.hints,
            iconColor: AppTheme.powerUpHint,
            onUse: inventory.hints > 0 ? onHintUsed : null,
            onBuy: () {
              // TODO: In-app purchase for hints
            },
          ),

          const SizedBox(width: 12),

          // Pause button (right side)
          if (onPause != null)
            GestureDetector(
              onTap: onPause,
              child: Icon(
                Icons.pause,
                color: AppTheme.hudText.withValues(alpha: 0.7),
                size: 24,
              ),
            ),
        ],
      ),
    );
  }
}

/// A compact badge showing a power-up icon, count, and a "+" buy button.
///
/// Always rendered with the same colors regardless of count — only the
/// number itself indicates availability.
class _PowerUpBadge extends StatelessWidget {
  const _PowerUpBadge({
    required this.icon,
    required this.count,
    required this.iconColor,
    this.onUse,
    this.onBuy,
  });

  final IconData icon;
  final int count;

  /// Theme-aware color for the icon (e.g. red for lives, blue for hints).
  final Color iconColor;

  /// Called when the main badge area is tapped (use the power-up).
  final VoidCallback? onUse;

  /// Called when the "+" button is tapped (buy more).
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final hudText = AppTheme.hudText;
    final borderColor = hudText.withValues(alpha: 0.3);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Main badge (icon + count) — tappable to use
        GestureDetector(
          onTap: onUse,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              border: Border.all(color: borderColor, width: 1),
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: iconColor, size: 14),
                const SizedBox(width: 3),
                Text(
                  '$count',
                  style: TextStyle(
                    color: hudText,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ),

        // "+" buy button
        GestureDetector(
          onTap: onBuy,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: BoxDecoration(
              border: Border.all(color: borderColor, width: 1),
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(6),
              ),
            ),
            child: Icon(
              Icons.add,
              color: hudText.withValues(alpha: 0.7),
              size: 14,
            ),
          ),
        ),
      ],
    );
  }
}
