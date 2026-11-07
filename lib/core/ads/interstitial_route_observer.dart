import 'dart:async';

import 'package:flutter/widgets.dart';

import '../ads_service.dart';
import 'ad_policy.dart';

/// Triggers interstitials only at safe navigation breakpoints.
///
/// The enforced flow (designed to eliminate accidental clicks):
///
/// ```
/// user finishes with a screen and goes back
///   → previous screen renders and settles
///   → neutral countdown (any touch cancels the ad)
///   → interstitial
/// ```
///
/// Ads are shown when the user leaves an eligible screen, never when they
/// arrive: on arrival the user is about to tap the new content, and an ad
/// appearing there catches those taps (it drove interstitial CTR to ~25%).
/// A quick in-and-out visit doesn't count as a finished task. Which routes
/// are eligible is configured in [AdPolicy.interstitialRoutes]; all
/// frequency and mutex gating lives in [AdsService].
class InterstitialRouteObserver extends NavigatorObserver {
  InterstitialRouteObserver({required this.adsService, required this.isPro});

  final AdsService adsService;

  /// Reads the current Pro status lazily so the observer never caches a
  /// stale subscription state.
  final bool Function() isPro;

  /// Guards against overlapping schedules from rapid consecutive pops.
  bool _pending = false;

  /// When each eligible route was pushed, to measure the time spent on it.
  final Map<Route<dynamic>, DateTime> _openedAt = {};

  bool _isEligible(Route<dynamic> route) =>
      AdPolicy.interstitialRoutes.contains(route.settings.name);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    adsService.recordScreenNavigation();
    if (!_isEligible(route)) return;
    _openedAt[route] = DateTime.now();
    // Preload now so an ad is ready by the time the user leaves.
    unawaited(adsService.loadInterstitial(isPro: isPro()));
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _openedAt.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) _openedAt.remove(oldRoute);
    if (newRoute != null && _isEligible(newRoute)) {
      _openedAt[newRoute] = DateTime.now();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    final openedAt = _openedAt.remove(route);
    if (openedAt == null || _pending) return;
    if (DateTime.now().difference(openedAt) < AdPolicy.interstitialMinDwell) {
      return;
    }
    _pending = true;
    unawaited(_showAfterReturnSettles());
  }

  Future<void> _showAfterReturnSettles() async {
    try {
      // Wait until the screen the user returned to has finished its
      // transition, so the countdown never starts mid-gesture.
      await Future<void>.delayed(AdPolicy.postNavigationSettleDelay);
      final context = navigator?.context;
      if (context == null || !context.mounted) return;
      await adsService.showInterstitialAd(
        context: context,
        isPro: isPro(),
        cancelOnInteraction: true,
      );
    } finally {
      _pending = false;
    }
  }
}
