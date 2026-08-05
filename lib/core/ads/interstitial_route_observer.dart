import 'dart:async';

import 'package:flutter/widgets.dart';

import '../ads_service.dart';
import 'ad_policy.dart';

/// Triggers interstitials only at safe navigation breakpoints.
///
/// The enforced flow (designed to eliminate accidental clicks):
///
/// ```
/// user taps list item / button
///   → navigate to destination
///   → destination fully renders and settles
///   → 2-second neutral countdown
///   → interstitial
/// ```
///
/// Ads are never shown synchronously from tap handlers. Which routes are
/// eligible is configured in [AdPolicy.interstitialRoutes]; all frequency
/// and mutex gating lives in [AdsService].
class InterstitialRouteObserver extends NavigatorObserver {
  InterstitialRouteObserver({required this.adsService, required this.isPro});

  final AdsService adsService;

  /// Reads the current Pro status lazily so the observer never caches a
  /// stale subscription state.
  final bool Function() isPro;

  /// Guards against overlapping schedules from rapid consecutive pushes.
  bool _pending = false;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    adsService.recordScreenNavigation();

    final routeName = route.settings.name;
    if (routeName == null ||
        !AdPolicy.interstitialRoutes.contains(routeName) ||
        _pending) {
      return;
    }
    _pending = true;
    unawaited(_showAfterDestinationSettles());
  }

  Future<void> _showAfterDestinationSettles() async {
    try {
      // Wait until the destination screen has finished rendering and its
      // transition has settled, so the ad never appears mid-gesture.
      await Future<void>.delayed(AdPolicy.postNavigationSettleDelay);
      final context = navigator?.context;
      if (context == null || !context.mounted) return;
      await adsService.showInterstitialAd(context: context, isPro: isPro());
    } finally {
      _pending = false;
    }
  }
}
