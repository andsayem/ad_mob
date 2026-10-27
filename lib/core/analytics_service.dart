import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/widgets.dart';

class AnalyticsService {
  AnalyticsService._();

  static final FirebaseAnalytics instance = FirebaseAnalytics.instance;

  static Future<void> logPurchaseSuccess({
    required String productId,
    String? purchaseTime,
  }) async {
    await instance.logEvent(
      name: 'purchase_success',
      parameters: {
        'product_id': productId,
        'purchase_time': purchaseTime ?? DateTime.now().toIso8601String(),
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  static Future<void> logPurchaseRestore({
    required String productId,
    String? purchaseTime,
  }) async {
    await instance.logEvent(
      name: 'purchase_restore',
      parameters: {
        'product_id': productId,
        'purchase_time': purchaseTime ?? DateTime.now().toIso8601String(),
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  static Future<void> logPurchaseFailed({
    required String reason,
    String? productId,
    String? operation,
  }) async {
    await instance.logEvent(
      name: 'purchase_failed',
      parameters: {
        'reason': reason,
        'product_id': productId ?? 'unknown',
        'operation': operation ?? 'purchase',
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  /// Rewarded-ad funnel: `requested`, `shown`, `earned`, `dismissed`,
  /// `unavailable`, `failed`.
  static Future<void> logRewardedAd({
    required String stage,
    required String feature,
  }) async {
    await instance.logEvent(
      name: 'rewarded_ad',
      parameters: {
        'stage': stage,
        'feature': feature,
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  static Future<void> logRewardUnlock({
    required String feature,
    required DateTime expiresAt,
    required int featureWatchCount,
    required int totalWatches,
  }) async {
    await instance.logEvent(
      name: 'reward_feature_unlocked',
      parameters: {
        'feature': feature,
        'expires_at_ms': expiresAt.millisecondsSinceEpoch,
        'feature_watch_count': featureWatchCount,
        'total_watches': totalWatches,
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  static Future<void> logPageView({required String pageName}) async {
    await instance.logEvent(
      name: 'page_view',
      parameters: {
        'page_name': pageName,
        'timestamp_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }
}

class AnalyticsRouteObserver extends NavigatorObserver {
  String _routeName(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null || name.isEmpty) return 'unknown';
    return name;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    AnalyticsService.logPageView(pageName: _routeName(route));
    super.didPush(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    AnalyticsService.logPageView(pageName: _routeName(newRoute));
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) {
      AnalyticsService.logPageView(pageName: _routeName(previousRoute));
    }
    super.didPop(route, previousRoute);
  }
}
