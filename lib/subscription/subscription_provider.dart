import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants.dart';

class SubscriptionState {
  final bool isPremium;
  final bool isLoading;
  final List<ProductDetails> products;
  final String? error;

  const SubscriptionState({
    this.isPremium = false,
    this.isLoading = false,
    this.products = const [],
    this.error,
  });

  SubscriptionState copyWith({
    bool? isPremium,
    bool? isLoading,
    List<ProductDetails>? products,
    String? error,
  }) {
    return SubscriptionState(
      isPremium: isPremium ?? this.isPremium,
      isLoading: isLoading ?? this.isLoading,
      products: products ?? this.products,
      error: error,
    );
  }
}

class SubscriptionNotifier extends StateNotifier<SubscriptionState> {
  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  SubscriptionNotifier(this._iap) : super(const SubscriptionState()) {
    _init();
  }

  Future<void> _init() async {
    final isAvailable = await _iap.isAvailable();
    if (!isAvailable) {
      state = state.copyWith(error: 'In-app purchases not available');
      return;
    }

    // Listen to purchase updates
    _subscription = _iap.purchaseStream.listen(
      _handlePurchaseUpdates,
      onError: (error) {
        state = state.copyWith(error: 'Purchase error: $error');
      },
    );

    await _loadPremiumStatus();
    await loadProducts();
  }

  Future<void> _loadPremiumStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final isPremium = prefs.getBool(AppConstants.premiumKey) ?? false;
    state = state.copyWith(isPremium: isPremium);
  }

  Future<void> _savePremiumStatus(bool isPremium) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.premiumKey, isPremium);
    state = state.copyWith(isPremium: isPremium);
  }

  Future<void> loadProducts() async {
    state = state.copyWith(isLoading: true);
    try {
      final productIds = <String>{
        AppConstants.monthlyProductId,
        AppConstants.yearlyProductId,
      };
      final response = await _iap.queryProductDetails(productIds);
      state = state.copyWith(
        products: response.productDetails,
        isLoading: false,
        error: response.notFoundIDs.isNotEmpty
            ? 'Some products not found: ${response.notFoundIDs.join(", ")}'
            : null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load products',
      );
    }
  }

  Future<void> purchaseProduct(ProductDetails product) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final purchaseParam = PurchaseParam(productDetails: product);
      await _iap.buyNonConsumable(purchaseParam: purchaseParam);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Purchase failed');
    }
  }

  Future<void> restorePurchases() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _iap.restorePurchases();
    } catch (e) {
      state = state.copyWith(
          isLoading: false, error: 'Failed to restore purchases');
    }
  }

  void _handlePurchaseUpdates(List<PurchaseDetails> purchaseDetailsList) {
    for (final purchase in purchaseDetailsList) {
      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _verifyAndDeliver(purchase);
          break;
        case PurchaseStatus.error:
          state = state.copyWith(
            isLoading: false,
            error: purchase.error?.message ?? 'Purchase failed',
          );
          break;
        case PurchaseStatus.pending:
          state = state.copyWith(isLoading: true);
          break;
        case PurchaseStatus.canceled:
          state = state.copyWith(isLoading: false);
          break;
      }

      if (purchase.pendingCompletePurchase) {
        _iap.completePurchase(purchase);
      }
    }
  }

  Future<void> _verifyAndDeliver(PurchaseDetails purchase) async {
    // Local verification - in production use server-side verification
    if (purchase.productID == AppConstants.monthlyProductId ||
        purchase.productID == AppConstants.yearlyProductId) {
      await _savePremiumStatus(true);
      state = state.copyWith(isLoading: false);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final subscriptionProvider =
    StateNotifierProvider<SubscriptionNotifier, SubscriptionState>((ref) {
  return SubscriptionNotifier(InAppPurchase.instance);
});

final isPremiumProvider = Provider<bool>((ref) {
  return ref.watch(subscriptionProvider).isPremium;
});
