/// Centralized ad configuration for n8n Manager app.
///
/// ─── HOW TO SWITCH AD PROVIDERS ──────────────────────────────────────────────
/// Change the single [useAdmob] constant below.
///   true  → Google AdMob (google_mobile_ads)
///   false → Meta Audience Network (easy_audience_network)
/// Then run `flutter pub get` and rebuild.
/// ─────────────────────────────────────────────────────────────────────────────
library;

import 'package:flutter/foundation.dart';

// ════════════════════════════════════════════════════════════════════════════
/// Set [true] to use Google AdMob.
/// Set [false] to use Meta Audience Network.
/// To revert to AdMob: flip this back to [true].
const bool useAdmob = false;
// ════════════════════════════════════════════════════════════════════════════

class AdsConfig {
  /// Set to true to use test ad unit IDs / placement IDs in both providers.
  final bool debug;

  // ─── AdMob (Google) ───────────────────────────────────────────────────────
  static const String realBannerAdUnitId =
      'ca-app-pub-9548411692641131/6592127411';
  static const String testBannerAdUnitId =
      'ca-app-pub-3940256099942544/9214589741';

  static const String realAppOpenAdUnitId =
      'ca-app-pub-9548411692641131/1921436425';
  static const String testAppOpenAdUnitId =
      'ca-app-pub-3940256099942544/9257395921';

  static const String realInterstitialAdUnitId =
      'ca-app-pub-9548411692641131/6049427278';
  static const String testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  static const String realNativeAdUnitId =
      'ca-app-pub-9548411692641131/8532673667';
  static const String testNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110';

  // ─── Meta Audience Network ────────────────────────────────────────────────
  // Replace placeholder strings with your actual placement IDs from the
  // Meta Audience Network dashboard: https://business.facebook.com/pub/home
  //
  // When debug = true the SDK's own test placement IDs are used automatically
  // inside AdsService and the ad widgets (no need to change anything here for
  // testing).
  static const String metaRealBannerPlacementId =
      '1478375373738502_1478375857071787';
  static const String metaRealInterstitialPlacementId =
      '1478375373738502_1478375930405113';
  static const String metaRealNativePlacementId =
      'YOUR_META_NATIVE_PLACEMENT_ID';
  static const String metaRealNativeBannerPlacementId =
      '1478375373738502_1493725118870194';

  const AdsConfig({this.debug = true});

  // ─── AdMob effective IDs ──────────────────────────────────────────────────
  String get effectiveBannerAdUnitId =>
      debug ? testBannerAdUnitId : realBannerAdUnitId;
  String get effectiveInterstitialAdUnitId =>
      debug ? testInterstitialAdUnitId : realInterstitialAdUnitId;
  String get effectiveAppOpenAdUnitId =>
      debug ? testAppOpenAdUnitId : realAppOpenAdUnitId;
  String get effectiveNativeAdUnitId =>
      debug ? testNativeAdUnitId : realNativeAdUnitId;

  // ─── Meta effective placement IDs ─────────────────────────────────────────
  // When debug=true the SDK's built-in test IDs are used (see AdsService /
  // ad widgets). These getters are only consulted in release mode.
  String get effectiveMetaBannerPlacementId => metaRealBannerPlacementId;
  String get effectiveMetaInterstitialPlacementId =>
      metaRealInterstitialPlacementId;
  String get effectiveMetaNativePlacementId => metaRealNativePlacementId;
  String get effectiveMetaNativeBannerPlacementId =>
      metaRealNativeBannerPlacementId;
}

/// Global ads config — automatically uses test IDs in debug builds.
const adsConfig = AdsConfig(debug: kDebugMode);
