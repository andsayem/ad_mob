/// Centralized ad configuration for Netlify Manager.
///
/// Switch provider by changing [adProvider]:
/// AdProvider.admob     = AdMob (google_mobile_ads)
/// AdProvider.adManager = Google Ad Manager (google_mobile_ads)
/// AdProvider.meta      = Meta Audience Network (easy_audience_network)
library;

import 'package:flutter/foundation.dart';

enum AdProvider { admob, adManager, meta }

/// Switch between ad providers easily here.
const AdProvider adProvider = AdProvider.admob;

/// Top-level helper getters to avoid breaking existing references in other files.
bool get useAdmob => adProvider == AdProvider.admob;
bool get useAdManager => adProvider == AdProvider.adManager;
bool get useMeta => adProvider == AdProvider.meta;

class AdsConfig {
  /// Set to true to use test IDs / placement IDs.
  final bool debug;

  /// Real AdMob Banner Ad Unit ID (replace with your real ID for production).
  static const String realBannerAdUnitId =
      'ca-app-pub-9548411692641131/7979049015'; // Google test ID

  /// Test AdMob Banner Ad Unit ID (Google official test ID).
  static const String testBannerAdUnitId =
      'ca-app-pub-3940256099942544/9214589741';

  // appOpenAdUnitId
  /// Real AdMob App Open Ad Unit ID (replace with your real ID for production).
  static const String realAppOpenAdUnitId =
      'ca-app-pub-9548411692641131/7871237804'; // Google test ID
  /// Test AdMob App Open Ad Unit ID (Google official test ID).
  static const String testAppOpenAdUnitId =
      'ca-app-pub-3940256099942544/9257395921';

  // interstitialAdUnitId
  /// Real AdMob Interstitial Ad Unit ID (replace with your real ID for production).
  static const String realInterstitialAdUnitId =
      'ca-app-pub-9548411692641131/1413640665'; // Google test ID
  /// Test AdMob Interstitial Ad Unit ID (Google official test ID).
  static const String testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  // rewardedAdUnitId
  /// Real AdMob Rewarded Ad Unit ID.
  static const String realRewardedAdUnitId =
      'ca-app-pub-9548411692641131/1439351894';

  /// Test AdMob Rewarded Ad Unit ID (Google official test ID).
  static const String testRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';

  // nativeAdUnitId
  /// Real AdMob Native Advanced Ad Unit ID (replace with your real ID for production).
  static const String realNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110'; // Google test ID
  /// Test AdMob Native Advanced Ad Unit ID (Google official test ID).
  static const String testNativeAdUnitId =
      'ca-app-pub-3940256099942544/2247696110';

  // Real Google Ad Manager IDs
  static const String amRealBannerAdUnitId =
      '/21849154601,23351906315/Ad.Plus-APP-Banner';
  static const String amRealNativeAdUnitId =
      '/21849154601,23351906315/Ad.Plus-APP-Native';
  static const String amRealInterstitialAdUnitId =
      '/21849154601,23351906315/Ad.Plus-APP-Interstitial';
  static const String amRealAppOpenAdUnitId =
      '/21849154601,23351906315/Ad.Plus-APP-APPOpen';
  static const String amRealRewardedAdUnitId =
      '/21849154601,23351906315/Ad.Plus-APP-Rewarded';

  // Test Google Ad Manager IDs (Google official test IDs)
  static const String amTestBannerAdUnitId =
      '/21775744923/example/adaptive-banner';
  static const String amTestNativeAdUnitId = '/21775744923/example/native';
  static const String amTestInterstitialAdUnitId =
      '/21775744923/example/interstitial';
  static const String amTestAppOpenAdUnitId = '/21775744923/example/app-open';
  static const String amTestRewardedAdUnitId = '/21775744923/example/rewarded';

  /// Meta Audience Network placement IDs (replace for production).
  static const String metaRealBannerPlacementId =
      '1271044434573007_1271045137906270';
  static const String metaRealInterstitialPlacementId =
      '1271044434573007_1271045034572947';
  static const String metaRealNativePlacementId =
      'YOUR_META_NATIVE_PLACEMENT_ID';

  const AdsConfig({this.debug = true});

  /// Returns the effective Banner Ad Unit ID based on active provider and debug flag.
  String get effectiveBannerAdUnitId {
    if (useAdManager) {
      return debug ? amTestBannerAdUnitId : amRealBannerAdUnitId;
    }
    return debug ? testBannerAdUnitId : realBannerAdUnitId;
  }

  /// Returns the effective Interstitial Ad Unit ID based on active provider and debug flag.
  String get effectiveInterstitialAdUnitId {
    if (useAdManager) {
      return debug ? amTestInterstitialAdUnitId : amRealInterstitialAdUnitId;
    }
    return debug ? testInterstitialAdUnitId : realInterstitialAdUnitId;
  }

  /// Returns the effective App Open Ad Unit ID based on active provider and debug flag.
  String get effectiveAppOpenAdUnitId {
    if (useAdManager) {
      return debug ? amTestAppOpenAdUnitId : amRealAppOpenAdUnitId;
    }
    return debug ? testAppOpenAdUnitId : realAppOpenAdUnitId;
  }

  /// Returns the effective Native Ad Unit ID based on active provider and debug flag.
  String get effectiveNativeAdUnitId {
    if (useAdManager) {
      return debug ? amTestNativeAdUnitId : amRealNativeAdUnitId;
    }
    return debug ? testNativeAdUnitId : realNativeAdUnitId;
  }

  /// Returns the effective Rewarded Ad Unit ID based on active provider and debug flag.
  String get effectiveRewardedAdUnitId {
    if (useAdManager) {
      return debug ? amTestRewardedAdUnitId : amRealRewardedAdUnitId;
    }
    return debug ? testRewardedAdUnitId : realRewardedAdUnitId;
  }

  /// Meta effective placement IDs (debug uses SDK built-in test IDs in widgets/service).
  String get effectiveMetaBannerPlacementId => metaRealBannerPlacementId;

  String get effectiveMetaInterstitialPlacementId =>
      metaRealInterstitialPlacementId;

  String get effectiveMetaNativePlacementId => metaRealNativePlacementId;

  static bool get isGoogleAds => useAdmob || useAdManager;
}

/// Global adsConfig instance (automatically uses test IDs in debug, real IDs in release).
const adsConfig = AdsConfig(debug: kDebugMode);
