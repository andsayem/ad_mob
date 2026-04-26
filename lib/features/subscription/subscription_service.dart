import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class SubscriptionService {
  static const String monthlyId = 'netlify_monthly';
  static const String yearlyId = 'netlify_yearly';
  static const Set<String> _productIds = {monthlyId, yearlyId};

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  final ValueNotifier<bool> isPro = ValueNotifier(false);
  final ValueNotifier<bool> isLoading = ValueNotifier(false);
  final ValueNotifier<String?> error = ValueNotifier(null);

  List<ProductDetails> products = [];
  List<PurchaseDetails> purchases = [];

  bool _available = false;

  Future<void> initialize() async {
    _available = await _iap.isAvailable();
    if (!_available) return;

    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _subscription?.cancel(),
      onError: (_) {},
    );

    await loadProducts();
    await restorePurchases();
  }

  Future<void> loadProducts() async {
    if (!_available) return;
    try {
      final response = await _iap.queryProductDetails(_productIds);
      products = response.productDetails;
    } catch (_) {}
  }

  Future<void> restorePurchases() async {
    if (!_available) return;
    isLoading.value = true;
    error.value = null;
    try {
      await _iap.restorePurchases();
    } catch (e) {
      error.value = 'Failed to restore purchases: $e';
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> buySubscription(String productId) async {
    if (!_available) {
      error.value = 'In-app purchases not available';
      return false;
    }

    final product = products.cast<ProductDetails?>().firstWhere(
      (p) => p?.id == productId,
      orElse: () => null,
    );

    if (product == null) {
      error.value = 'Product not found';
      return false;
    }

    isLoading.value = true;
    error.value = null;

    try {
      final purchaseParam = PurchaseParam(productDetails: product);
      return await _iap.buyNonConsumable(purchaseParam: purchaseParam);
    } catch (e) {
      error.value = 'Purchase failed: $e';
      isLoading.value = false;
      return false;
    }
  }

  void _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) {
    for (final purchase in purchaseDetailsList) {
      _handlePurchase(purchase);
    }
  }

  Future<void> _handlePurchase(PurchaseDetails purchase) async {
    if (purchase.status == PurchaseStatus.purchased ||
        purchase.status == PurchaseStatus.restored) {
      // Verify and deliver
      isPro.value = true;
      purchases.add(purchase);
    } else if (purchase.status == PurchaseStatus.error) {
      error.value = purchase.error?.message ?? 'Purchase failed';
      isPro.value = false;
    } else if (purchase.status == PurchaseStatus.canceled) {
      // User cancelled
    }

    if (purchase.pendingCompletePurchase) {
      await _iap.completePurchase(purchase);
    }

    isLoading.value = false;
  }

  /// Get the active subscription product ID, if any.
  String? get activeSubscriptionId {
    for (final p in purchases) {
      if (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored) {
        return p.productID;
      }
    }
    return null;
  }

  void dispose() {
    _subscription?.cancel();
    isPro.dispose();
    isLoading.dispose();
    error.dispose();
  }
}
