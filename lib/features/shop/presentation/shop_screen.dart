import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../ads/application/ad_gate_provider.dart';
import '../../ads/application/ad_provider.dart';
import '../../game/application/inventory_provider.dart';
import '../../settings/application/theme_provider.dart';
import '../application/iap_provider.dart';

/// Product definition for the shop UI.
///
/// [storePrice] is populated from the store when available, otherwise falls
/// back to the hardcoded [fallbackPrice].
class _ShopProduct {
  const _ShopProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.fallbackPrice,
    required this.quantity,
    required this.type,
    this.isBestValue = false,
  });

  final String id;
  final String title;
  final String description;
  final String fallbackPrice;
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
    fallbackPrice: '\$0.99',
    quantity: 3,
    type: _ProductType.lives,
  ),
  _ShopProduct(
    id: 'lives_10',
    title: '10 LIVES',
    description: 'Survive 10 mine hits',
    fallbackPrice: '\$2.49',
    quantity: 10,
    type: _ProductType.lives,
    isBestValue: true,
  ),
  _ShopProduct(
    id: 'lives_25',
    title: '25 LIVES',
    description: 'Survive 25 mine hits',
    fallbackPrice: '\$4.99',
    quantity: 25,
    type: _ProductType.lives,
  ),
  // --- Hints ---
  _ShopProduct(
    id: 'hints_5',
    title: '5 HINTS',
    description: 'Reveal 5 safe cells',
    fallbackPrice: '\$0.99',
    quantity: 5,
    type: _ProductType.hints,
  ),
  _ShopProduct(
    id: 'hints_15',
    title: '15 HINTS',
    description: 'Reveal 15 safe cells',
    fallbackPrice: '\$2.49',
    quantity: 15,
    type: _ProductType.hints,
    isBestValue: true,
  ),
  _ShopProduct(
    id: 'hints_40',
    title: '40 HINTS',
    description: 'Reveal 40 safe cells',
    fallbackPrice: '\$4.99',
    quantity: 40,
    type: _ProductType.hints,
  ),
];

/// In-app purchase shop screen.
class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key, this.showBackButton = false});

  /// When true, a back button is shown in the header (e.g. when pushed
  /// from the game screen). When false (default), the screen is shown
  /// as a tab in the bottom navigation bar.
  final bool showBackButton;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inventory = ref.watch(inventoryProvider);
    final iap = ref.watch(iapProvider);
    final adReady = ref.watch(rewardedAdProvider);
    ref.watch(adGateProvider); // rebuild when daily quota changes
    ref.watch(themeProvider);

    // Show error snackbar when IAP reports an error.
    ref.listen<IapState>(iapProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                next.error!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              duration: const Duration(seconds: 3),
            ),
          );
      }
    });

    // Show success snackbar when a purchase completes (inventory changes
    // while a purchase was in flight).
    ref.listen<IapState>(iapProvider, (prev, next) {
      // Transition from purchasing → not purchasing with no error = success.
      if (prev?.isPurchasing == true && !next.isPurchasing && next.error == null) {
        final productId = prev?.purchasingProductId;
        final product = _products.where((p) => p.id == productId).firstOrNull;
        if (product != null) {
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
    });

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

            // Free rewards via rewarded ads.
            SliverToBoxAdapter(
              child: _SectionHeader(
                icon: Icons.play_circle_outline,
                label: 'FREE REWARDS',
                color: AppTheme.hudAccent,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _FreeRewardCard(
                    icon: Icons.favorite,
                    color: AppTheme.powerUpLife,
                    title: '+1 LIFE',
                    remaining: ref.read(adGateProvider.notifier).remaining(AdReward.shopLife),
                    enabled: adReady &&
                        ref.read(adGateProvider.notifier).canUse(AdReward.shopLife),
                    onWatch: () => _watchForReward(ref, AdReward.shopLife),
                  ),
                  _FreeRewardCard(
                    icon: Icons.lightbulb_outline,
                    color: AppTheme.powerUpHint,
                    title: '+1 HINT',
                    remaining: ref.read(adGateProvider.notifier).remaining(AdReward.shopHint),
                    enabled: adReady &&
                        ref.read(adGateProvider.notifier).canUse(AdReward.shopHint),
                    onWatch: () => _watchForReward(ref, AdReward.shopHint),
                  ),
                ]),
              ),
            ),

            // Loading / unavailable states
            if (iap.isLoading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                ),
              )
            else if (!iap.isAvailable)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'STORE UNAVAILABLE',
                      style: TextStyle(
                        color: AppTheme.hudText.withValues(alpha: 0.5),
                        fontSize: 14,
                        fontFamily: 'monospace',
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              )
            else if (iap.products.isEmpty)
              // ponytail: store reachable but no products returned — hide cards,
              // show quiet placeholder instead of broken buy buttons.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'PRODUCTS UNAVAILABLE',
                      style: TextStyle(
                        color: AppTheme.hudText.withValues(alpha: 0.5),
                        fontSize: 14,
                        fontFamily: 'monospace',
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                ),
              )
            else ...[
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
                      storePrice: iap.products[liveProducts[index].id]?.price,
                      isPurchasing: iap.purchasingProductId == liveProducts[index].id,
                      isDisabled: iap.isPurchasing,
                      onBuy: () => ref.read(iapProvider.notifier).buyProduct(liveProducts[index].id),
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
                      storePrice: iap.products[hintProducts[index].id]?.price,
                      isPurchasing: iap.purchasingProductId == hintProducts[index].id,
                      isDisabled: iap.isPurchasing,
                      onBuy: () => ref.read(iapProvider.notifier).buyProduct(hintProducts[index].id),
                    ),
                    childCount: hintProducts.length,
                  ),
                ),
              ),

              // Bottom spacing
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ],
        ),
      ),
    );
  }

  /// Show a rewarded ad and grant one life/hint on completion.
  Future<void> _watchForReward(WidgetRef ref, AdReward reward) async {
    final isLife = reward == AdReward.shopLife;
    await ref.read(rewardedAdProvider.notifier).showReward(() {
      if (isLife) {
        ref.read(inventoryProvider.notifier).addLives(1);
      } else {
        ref.read(inventoryProvider.notifier).addHints(1);
      }
      ref.read(adGateProvider.notifier).record(reward);
    });
  }
}

// ─────────────────────────────────────────────────────────────────────
// Private widgets
// ─────────────────────────────────────────────────────────────────────

/// A card offering a free life/hint in exchange for watching a rewarded ad.
/// Disabled (dimmed) when no ad is ready or the daily quota is used up.
class _FreeRewardCard extends StatelessWidget {
  const _FreeRewardCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.remaining,
    required this.enabled,
    required this.onWatch,
  });

  final IconData icon;
  final Color color;
  final String title;
  final int remaining;
  final bool enabled;
  final VoidCallback onWatch;

  @override
  Widget build(BuildContext context) {
    final quotaUsedUp = remaining <= 0;
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.hudBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AppTheme.hudText,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    quotaUsedUp
                        ? 'No more today'
                        : 'Watch an ad · $remaining left today',
                    style: TextStyle(
                      color: AppTheme.hudText.withValues(alpha: 0.5),
                      fontSize: 11,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: enabled ? onWatch : null,
              icon: const Icon(Icons.play_arrow, size: 18),
              label: const Text(
                'WATCH',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: AppTheme.background,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
  const _ProductCard({
    required this.product,
    required this.onBuy,
    this.storePrice,
    this.isPurchasing = false,
    this.isDisabled = false,
  });

  final _ShopProduct product;
  final VoidCallback onBuy;

  /// Real price string from the store (e.g. "$0.99"). Null if the product
  /// wasn't found in the store — falls back to [_ShopProduct.fallbackPrice].
  final String? storePrice;

  /// True when THIS product is being purchased (show spinner).
  final bool isPurchasing;

  /// True when ANY product is being purchased (disable taps on all cards).
  final bool isDisabled;

  @override
  Widget build(BuildContext context) {
    final iconColor = product.type == _ProductType.lives
        ? AppTheme.powerUpLife
        : AppTheme.powerUpHint;
    final icon = product.type == _ProductType.lives ? Icons.favorite : Icons.lightbulb_outline;
    final displayPrice = storePrice ?? product.fallbackPrice;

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
          onTap: isDisabled ? null : onBuy,
          borderRadius: BorderRadius.circular(12),
          child: Opacity(
            opacity: isDisabled && !isPurchasing ? 0.5 : 1.0,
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

                  // Price / buy button (or spinner)
                  if (isPurchasing)
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.hudAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.hudAccent.withValues(alpha: 0.4), width: 1),
                      ),
                      child: Text(
                        displayPrice,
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
      ),
    );
  }
}
