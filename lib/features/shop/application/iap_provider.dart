import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../game/application/inventory_provider.dart';

// ---------------------------------------------------------------------------
// Product IDs — must match App Store Connect & Google Play Console entries.
// ---------------------------------------------------------------------------

const _kProductIds = <String>{
  'lives_3',
  'lives_10',
  'lives_25',
  'hints_5',
  'hints_15',
  'hints_40',
};

/// Maps a product ID to the inventory grant it represents.
const _kProductGrants = <String, ({String type, int quantity})>{
  'lives_3': (type: 'lives', quantity: 3),
  'lives_10': (type: 'lives', quantity: 10),
  'lives_25': (type: 'lives', quantity: 25),
  'hints_5': (type: 'hints', quantity: 5),
  'hints_15': (type: 'hints', quantity: 15),
  'hints_40': (type: 'hints', quantity: 40),
};

// ---------------------------------------------------------------------------
// State
// ---------------------------------------------------------------------------

class IapState {
  const IapState({
    this.isAvailable = false,
    this.products = const {},
    this.purchasingProductId,
    this.grantedProductId,
    this.error,
    this.isLoading = true,
  });

  /// Whether the store is reachable.
  final bool isAvailable;

  /// Queried products keyed by product ID.
  final Map<String, ProductDetails> products;

  /// Non-null while a purchase is in flight (the product ID being purchased).
  final String? purchasingProductId;

  /// Set only when a purchase actually granted inventory — not on cancel/error.
  final String? grantedProductId;

  /// Last error message (cleared on next action).
  final String? error;

  /// True while the initial product query is in progress.
  final bool isLoading;

  bool get isPurchasing => purchasingProductId != null;

  IapState copyWith({
    bool? isAvailable,
    Map<String, ProductDetails>? products,
    String? Function()? purchasingProductId,
    String? Function()? grantedProductId,
    String? Function()? error,
    bool? isLoading,
  }) {
    return IapState(
      isAvailable: isAvailable ?? this.isAvailable,
      products: products ?? this.products,
      purchasingProductId: purchasingProductId != null
          ? purchasingProductId()
          : this.purchasingProductId,
      grantedProductId: grantedProductId != null
          ? grantedProductId()
          : this.grantedProductId,
      error: error != null ? error() : this.error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

final iapProvider = NotifierProvider<IapNotifier, IapState>(IapNotifier.new);

class IapNotifier extends Notifier<IapState> {
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  @override
  IapState build() {
    _init();

    ref.onDispose(() {
      _purchaseSub?.cancel();
    });

    return const IapState();
  }

  // -----------------------------------------------------------------------
  // Initialisation
  // -----------------------------------------------------------------------

  Future<void> _init() async {
    final iap = InAppPurchase.instance;
    final available = await iap.isAvailable();

    if (!available) {
      state = state.copyWith(
        isAvailable: false,
        isLoading: false,
        error: () => 'Store not available',
      );
      return;
    }

    // Start listening to the purchase stream immediately.
    _purchaseSub = iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onError: (Object error) {
        debugPrint('IAP stream error: $error');
        state = state.copyWith(
          error: () => 'Purchase stream error',
          purchasingProductId: () => null,
        );
      },
    );

    // Query product details from the store.
    final response = await iap.queryProductDetails(_kProductIds);
    if (response.notFoundIDs.isNotEmpty) {
      debugPrint('IAP: products not found: ${response.notFoundIDs}');
    }
    if (response.error != null) {
      debugPrint('IAP query error: ${response.error}');
    }

    final productMap = <String, ProductDetails>{
      for (final p in response.productDetails) p.id: p,
    };

    state = state.copyWith(
      isAvailable: true,
      products: productMap,
      isLoading: false,
      error: () => null,
    );
  }

  // -----------------------------------------------------------------------
  // Buy
  // -----------------------------------------------------------------------

  /// Initiate a purchase for the given product ID.
  void buyProduct(String productId) {
    if (state.isPurchasing) return; // already purchasing

    final product = state.products[productId];
    if (product == null) {
      state = state.copyWith(error: () => 'Product not found');
      return;
    }

    state = state.copyWith(
      purchasingProductId: () => productId,
      grantedProductId: () => null,
      error: () => null,
    );

    final purchaseParam = PurchaseParam(productDetails: product);
    // All our products are consumables.
    InAppPurchase.instance.buyConsumable(purchaseParam: purchaseParam);
  }

  // -----------------------------------------------------------------------
  // Purchase stream handler
  // -----------------------------------------------------------------------

  void _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) {
    for (final purchase in purchaseDetailsList) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          state = state.copyWith(
            purchasingProductId: () => purchase.productID,
          );

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _grantProduct(purchase.productID);
          state = state.copyWith(
            purchasingProductId: () => null,
            grantedProductId: () => purchase.productID,
            error: () => null,
          );
          if (purchase.pendingCompletePurchase) {
            InAppPurchase.instance.completePurchase(purchase);
          }

        case PurchaseStatus.error:
          debugPrint('IAP error: ${purchase.error}');
          state = state.copyWith(
            purchasingProductId: () => null,
            grantedProductId: () => null,
            error: () => purchase.error?.message ?? 'Purchase failed',
          );
          if (purchase.pendingCompletePurchase) {
            InAppPurchase.instance.completePurchase(purchase);
          }

        case PurchaseStatus.canceled:
          state = state.copyWith(
            purchasingProductId: () => null,
            grantedProductId: () => null,
            error: () => null,
          );
          if (purchase.pendingCompletePurchase) {
            InAppPurchase.instance.completePurchase(purchase);
          }
      }
    }
  }

  // -----------------------------------------------------------------------
  // Grant items
  // -----------------------------------------------------------------------

  void _grantProduct(String productId) {
    final grant = _kProductGrants[productId];
    if (grant == null) {
      debugPrint('IAP: unknown product id $productId');
      return;
    }

    final inventory = ref.read(inventoryProvider.notifier);
    switch (grant.type) {
      case 'lives':
        inventory.addLives(grant.quantity);
      case 'hints':
        inventory.addHints(grant.quantity);
    }
  }
}
