/// Centralized AdMob configuration for n8n Manager app.
library;
import 'package:flutter/foundation.dart';

class AdsConfig {
  /// Set to true to use test AdMob unit IDs.
  final bool debug;

  /// Real AdMob Banner Ad Unit ID (replace with your real ID for production).
  static const String realBannerAdUnitId =
      'ca-app-pub-9548411692641131/6946653158'; // Google test ID

  /// Test AdMob Banner Ad Unit ID (Google official test ID).
  static const String testBannerAdUnitId =
      'ca-app-pub-3940256099942544/9214589741';

  // appOpenAdUnitId
  /// Real AdMob App Open Ad Unit ID (replace with your real ID for production).
  static const String realAppOpenAdUnitId =
      'ca-app-pub-9548411692641131/9753879979'; // Google test ID
  /// Test AdMob App Open Ad Unit ID (Google official test ID).
  static const String testAppOpenAdUnitId =
      'ca-app-pub-3940256099942544/9257395921';

  // interstitialAdUnitId
  /// Real AdMob Interstitial Ad Unit ID (replace with your real ID for production).
  static const String realInterstitialAdUnitId =
      'ca-app-pub-9548411692641131/8603258835'; // Google test ID
  /// Test AdMob Interstitial Ad Unit ID (Google official test ID).
  static const String testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  // nativeAdUnitId
  /// Real AdMob Native Advanced Ad Unit ID (replace with your real ID for production).
  static const String realNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110'; // Google test ID
  /// Test AdMob Native Advanced Ad Unit ID (Google official test ID).
  static const String testNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110';

  const AdsConfig({this.debug = true});

  /// Returns the effective Banner Ad Unit ID based on debug flag.
  String get effectiveBannerAdUnitId =>
      debug ? testBannerAdUnitId : realBannerAdUnitId;

  String get effectiveInterstitialAdUnitId =>
      debug ? testInterstitialAdUnitId : realInterstitialAdUnitId;

  /// Returns the effective App Open Ad Unit ID based on debug flag.
  String get effectiveAppOpenAdUnitId =>
      debug ? testAppOpenAdUnitId : realAppOpenAdUnitId;

  /// Returns the effective Native Ad Unit ID based on debug flag.
  String get effectiveNativeAdUnitId =>
      debug ? testNativeAdUnitId : realNativeAdUnitId;
}

/// Global adsConfig instance (automatically uses test IDs in debug, real IDs in release).
const adsConfig = AdsConfig(debug: kDebugMode);
