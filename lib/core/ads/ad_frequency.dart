import 'ad_policy.dart';

/// Time- and screen-based gating for full-screen ads.
///
/// Keeps app-open and interstitial impressions within safe, configurable
/// limits so users are never overwhelmed by ads:
///
///  * Interstitial — at least [AdPolicy.interstitialMinInterval] apart and,
///    when enabled, at least [AdPolicy.interstitialMinScreensBetween]
///    screen navigations apart.
///  * App open — at least [AdPolicy.appOpenShowCooldown] apart.
class AdFrequency {
  AdFrequency({
    this.interstitialMinInterval = AdPolicy.interstitialMinInterval,
    this.interstitialMinScreens = AdPolicy.interstitialMinScreensBetween,
    this.appOpenCooldown = AdPolicy.appOpenShowCooldown,
  });

  /// Minimum time between two interstitial impressions.
  final Duration interstitialMinInterval;

  /// Minimum screen navigations between two interstitials (0 = disabled).
  final int interstitialMinScreens;

  /// Minimum time between two app-open impressions.
  final Duration appOpenCooldown;

  DateTime? _lastInterstitialShownAt;
  DateTime? _lastAppOpenShownAt;
  int _screensSinceLastInterstitial = 0;

  /// Records a root-level screen navigation. Call once per pushed route.
  void recordScreenNavigation() => _screensSinceLastInterstitial++;

  /// Whether an interstitial is currently allowed by the frequency rules.
  bool get canShowInterstitial {
    final lastShown = _lastInterstitialShownAt;
    if (lastShown != null &&
        DateTime.now().difference(lastShown) < interstitialMinInterval) {
      return false;
    }
    if (interstitialMinScreens > 0 &&
        _screensSinceLastInterstitial < interstitialMinScreens) {
      return false;
    }
    return true;
  }

  /// Records that an interstitial impression just happened.
  void recordInterstitialShown() {
    _lastInterstitialShownAt = DateTime.now();
    _screensSinceLastInterstitial = 0;
  }

  /// Whether the app-open cooldown is still active.
  bool get isAppOpenCoolingDown {
    final lastShown = _lastAppOpenShownAt;
    return lastShown != null &&
        DateTime.now().difference(lastShown) < appOpenCooldown;
  }

  /// Records that an app-open impression just happened.
  void recordAppOpenShown() => _lastAppOpenShownAt = DateTime.now();
}
