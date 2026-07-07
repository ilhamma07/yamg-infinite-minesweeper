import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../game/application/inventory_provider.dart';
import '../../settings/application/theme_provider.dart';

/// Mock product definition for the shop.
class _ShopProduct {
  const _ShopProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.quantity,
    required this.type,
    this.isBestValue = false,
  });

  final String id;
  final String title;
  final String description;
  final String price;
  final int quantity;
  final _ProductType type;
  final bool isBestValue;
}

enum _ProductType { lives, hints }

const _products = <_ShopProduct>[
  // --- Lives ---
  _ShopProduct(
    id: 'lives_3',
    title: '3 LIVES',
    description: 'Survive 3 mine hits',
    price: '\$0.99',
    quantity: 3,
    type: _ProductType.lives,
  ),
  _ShopProduct(
    id: 'lives_10',
    title: '10 LIVES',
    description: 'Survive 10 mine hits',
    price: '\$2.49',
    quantity: 10,
    type: _ProductType.lives,
    isBestValue: true,
  ),
  _ShopProduct(
    id: 'lives_25',
    title: '25 LIVES',
    description: 'Survive 25 mine hits',
    price: '\$4.99',
    quantity: 25,
    type: _ProductType.lives,
  ),
  // --- Hints ---
  _ShopProduct(
    id: 'hints_5',
    title: '5 HINTS',
    description: 'Reveal 5 safe cells',
    price: '\$0.99',
    quantity: 5,
    type: _ProductType.hints,
  ),
  _ShopProduct(
    id: 'hints_15',
    title: '15 HINTS',
    description: 'Reveal 15 safe cells',
    price: '\$2.49',
    quantity: 15,
    type: _ProductType.hints,
    isBestValue: true,
  ),
  _ShopProduct(
    id: 'hints_40',
    title: '40 HINTS',
    description: 'Reveal 40 safe cells',
    price: '\$4.99',
    quantity: 40,
    type: _ProductType.hints,
  ),
];

/// In-app purchase shop screen (mock).
///
/// Displays purchasable lives and hints. Tapping "BUY" immediately adds
/// items to the inventory — no real payment is processed.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key, this.showBackButton = false});

  /// When true, a back button is shown in the header (e.g. when pushed
  /// from the game screen). When false (default), the screen is shown
  /// as a tab in the bottom navigation bar.
  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inventory = ref.watch(inventoryProvider);
    // Rebuild on theme change.
    ref.watch(themeProvider);

    final liveProducts = _products.where((p) => p.type == _ProductType.lives).toList();
    final hintProducts = _products.where((p) => p.type == _ProductType.hints).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 24, bottom: 8, left: 20, right: 20),
                child: showBackButton
                    ? Row(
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
                            'SHOP',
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
                      )
                    : Center(
                        child: Text(
                          'SHOP',
                          style: TextStyle(
                            color: AppTheme.hudAccent,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            letterSpacing: 4,
                          ),
                        ),
                      ),
              ),
            ),

            // Current inventory banner
            SliverToBoxAdapter(
              child: _InventoryBanner(lives: inventory.lives, hints: inventory.hints),
            ),

            // Lives section
            SliverToBoxAdapter(
              child: _SectionHeader(
                icon: Icons.favorite,
                label: 'EXTRA LIVES',
                color: AppTheme.powerUpLife,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _ProductCard(
                    product: liveProducts[index],
                    onBuy: () => _mockPurchase(context, ref, liveProducts[index]),
                  ),
                  childCount: liveProducts.length,
                ),
              ),
            ),

            // Hints section
            SliverToBoxAdapter(
              child: _SectionHeader(
                icon: Icons.lightbulb_outline,
                label: 'HINTS',
                color: AppTheme.powerUpHint,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _ProductCard(
                    product: hintProducts[index],
                    onBuy: () => _mockPurchase(context, ref, hintProducts[index]),
                  ),
                  childCount: hintProducts.length,
                ),
              ),
            ),

            // Footer note
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'MOCK PURCHASES — NO REAL PAYMENT',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.hudText.withValues(alpha: 0.3),
                    fontSize: 10,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _mockPurchase(BuildContext context, WidgetRef ref, _ShopProduct product) {
    final notifier = ref.read(inventoryProvider.notifier);
    switch (product.type) {
      case _ProductType.lives:
        notifier.addLives(product.quantity);
      case _ProductType.hints:
        notifier.addHints(product.quantity);
    }

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '+${product.quantity} ${product.type == _ProductType.lives ? 'lives' : 'hints'} added!',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          backgroundColor: product.type == _ProductType.lives
              ? AppTheme.powerUpLife
              : AppTheme.powerUpHint,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

// ─────────────────────────────────────────────────────────────────────
// Private widgets
// ─────────────────────────────────────────────────────────────────────

/// Shows the player's current lives and hints count.
class _InventoryBanner extends StatelessWidget {
  const _InventoryBanner({required this.lives, required this.hints});

  final int lives;
  final int hints;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.hudBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.hudText.withValues(alpha: 0.15), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _InventoryItem(
            icon: Icons.favorite,
            count: lives,
            label: 'LIVES',
            color: AppTheme.powerUpLife,
          ),
          Container(width: 1, height: 32, color: AppTheme.hudText.withValues(alpha: 0.15)),
          _InventoryItem(
            icon: Icons.lightbulb_outline,
            count: hints,
            label: 'HINTS',
            color: AppTheme.powerUpHint,
          ),
        ],
      ),
    );
  }
}

class _InventoryItem extends StatelessWidget {
  const _InventoryItem({
    required this.icon,
    required this.count,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: AppTheme.hudText,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontSize: 10,
                fontFamily: 'monospace',
                letterSpacing: 2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Section header with an icon and label.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.5),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              letterSpacing: 3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Card for a single purchasable product.
class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onBuy});

  final _ShopProduct product;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final iconColor = product.type == _ProductType.lives
        ? AppTheme.powerUpLife
        : AppTheme.powerUpHint;
    final icon = product.type == _ProductType.lives ? Icons.favorite : Icons.lightbulb_outline;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.hudBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: product.isBestValue
              ? AppTheme.hudAccent.withValues(alpha: 0.5)
              : AppTheme.hudText.withValues(alpha: 0.15),
          width: product.isBestValue ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onBuy,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Icon cluster
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(child: Icon(icon, color: iconColor, size: 22)),
                ),
                const SizedBox(width: 14),

                // Title + description
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            product.title,
                            style: TextStyle(
                              color: AppTheme.hudText,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              letterSpacing: 1,
                            ),
                          ),
                          if (product.isBestValue) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.hudAccent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'BEST',
                                style: TextStyle(
                                  color: AppTheme.hudAccent,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.description,
                        style: TextStyle(
                          color: AppTheme.hudText.withValues(alpha: 0.5),
                          fontSize: 11,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ),

                // Price / buy button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.hudAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.hudAccent.withValues(alpha: 0.4), width: 1),
                  ),
                  child: Text(
                    product.price,
                    style: TextStyle(
                      color: AppTheme.hudAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
