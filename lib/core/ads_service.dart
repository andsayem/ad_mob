import 'dart:async';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter/material.dart';
import '../ads_config.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';

/// Ads service that supports provider switching between AdMob and Meta.
///
/// App-open behavior for Meta is implemented with an interstitial ad because
/// Meta Audience Network does not have a dedicated app-open format.
class AdsService {
  bool _initialized = false;
  static const Duration _metaReloadCooldown = Duration(seconds: 30);

  // AdMob fields
  AppOpenAd? _appOpenAd;
  bool _appOpenAdLoading = false;
  InterstitialAd? _interstitialAd;
  bool _interstitialLoading = false;

  // Ad Manager fields
  AppOpenAd? _adManagerAppOpenAd;
  AdManagerInterstitialAd? _adManagerInterstitialAd;

  bool _metaAppOpenLoading = false;
  bool _metaInterstitialLoading = false;
  bool _metaAppOpenShowOnLoad = false;
  bool _metaInterstitialShowOnLoad = false;
  DateTime? _metaAppOpenLastLoadAttempt;
  DateTime? _metaInterstitialLastLoadAttempt;

  Future<void> initialize() async {
    if (_initialized) return;
    if (useAdmob || useAdManager) {
      try {
        if (adsConfig.debug) {
          final testDevices = ['130bdcb7-6d0f-40b0-9d27-b066bc3041c2'];

          await MobileAds.instance.updateRequestConfiguration(
            RequestConfiguration(
              testDeviceIds: testDevices,
              tagForChildDirectedTreatment:
                  TagForChildDirectedTreatment.unspecified,
            ),
          );
          debugPrint('✅ Ads: Test device configured - $testDevices');
        }
      } catch (e) {
        debugPrint('⚠️ Failed to update request configuration: $e');
      }

      await MobileAds.instance.initialize();
      debugPrint('✅ Ads: MobileAds initialized');
      debugPrint('   Provider: ${useAdManager ? "Ad Manager" : "AdMob"}');
      debugPrint('   Debug Mode: ${adsConfig.debug}');
      if (adsConfig.debug) {
        debugPrint('   Using test ad unit IDs');
      }
    } else {
    }
    _initialized = true;
  }

  String get _appOpenUnitId => adsConfig.effectiveAppOpenAdUnitId;
  String get _bannerUnitId => adsConfig.effectiveBannerAdUnitId;
  String get _interstitialUnitId => adsConfig.effectiveInterstitialAdUnitId;
  String get _nativeUnitId => adsConfig.effectiveNativeAdUnitId;

  bool _isMetaReloadCoolingDown(DateTime? lastLoadAttempt) {
    if (lastLoadAttempt == null) return false;
    return DateTime.now().difference(lastLoadAttempt) < _metaReloadCooldown;
  }




  /// Load app-open ad.
  /// AdMob uses AppOpenAd, Meta uses InterstitialAd as app-open equivalent.

  Future<void> loadAppOpenAd({
    bool adsShow = false,
    bool hasSubscription = false,
    bool isPro = false,
  }) async {
    // Don't load ads for Pro users
    if (isPro) {
      debugPrint('⏭️ Skipping app-open ad load for Pro user');
      return;
    }
    void showLoader() {
      if (!adsShow) return;
      try {
        print('Showing ad loader... adsShow=$adsShow');
        EasyLoading.show(status: 'Loading ad...');
      } catch (_) {}
    }

    void hideLoader() {
      if (!adsShow) return;
      try {
        EasyLoading.dismiss();
      } catch (_) {}
    }

    if (hasSubscription || !_initialized) {
      hideLoader();
      return;
    }

    showLoader();

    if (useAdmob) {
      // ── AdMob path ──
      if (_appOpenAd != null) {
        if (adsShow) {
          await showAppOpenAd(hasSubscription: hasSubscription);
          hideLoader();
        }
        return;
      }
      if (_appOpenAdLoading) return;
      _appOpenAdLoading = true;
      try {
        await AppOpenAd.load(
          adUnitId: _appOpenUnitId,
          request: const AdRequest(),
          adLoadCallback: AppOpenAdLoadCallback(
            onAdLoaded: (ad) {
              _appOpenAd = ad;
              _appOpenAdLoading = false;
              print('AdsService: AppOpenAd loaded. adsShow=$adsShow');
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdShowedFullScreenContent: (ad) {
                  hideLoader();
                },
                onAdDismissedFullScreenContent: (ad) {
                  _appOpenAd = null;
                  hideLoader();
                  // loadAppOpenAd();
                },
                onAdFailedToShowFullScreenContent: (ad, err) {
                  _appOpenAd = null;
                  hideLoader();
                  // loadAppOpenAd();
                },
              );
              if (adsShow) {
                showAppOpenAd();
              }
            },
            onAdFailedToLoad: (err) {
              _appOpenAdLoading = false;
              _appOpenAd = null;
              hideLoader();
              print(
                '❌ AppOpenAd failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _appOpenAdLoading = false;
        _appOpenAd = null;
        hideLoader();
      }
    } else if (useAdManager) {
      // ── Ad Manager path (Interstitial as App-Open) ──
      if (_adManagerAppOpenAd != null) {
        if (adsShow) {
          await showAppOpenAd(hasSubscription: hasSubscription);
          hideLoader();
        }
        return;
      }
      if (_appOpenAdLoading) return;
      _appOpenAdLoading = true;
      try {
        await AppOpenAd.loadWithAdManagerAdRequest(
          adUnitId: _appOpenUnitId,
          adManagerAdRequest: AdManagerAdRequest(),
          adLoadCallback: AppOpenAdLoadCallback(
            onAdLoaded: (ad) {
              _adManagerAppOpenAd = ad;
              _appOpenAdLoading = false;
              print('AdsService: AdManagerAppOpenAd loaded. adsShow=$adsShow');
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdShowedFullScreenContent: (ad) {
                  hideLoader();
                },
                onAdDismissedFullScreenContent: (ad) {
                  _adManagerAppOpenAd = null;
                  hideLoader();
                },
                onAdFailedToShowFullScreenContent: (ad, err) {
                  _adManagerAppOpenAd = null;
                  hideLoader();
                },
              );
              if (adsShow) {
                showAppOpenAd(hasSubscription: hasSubscription);
              }
            },
            onAdFailedToLoad: (err) {
              _appOpenAdLoading = false;
              _adManagerAppOpenAd = null;
              hideLoader();
              print(
                '❌ AdManagerAppOpenAd failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _appOpenAdLoading = false;
        _adManagerAppOpenAd = null;
        hideLoader();
      }
    } else {
      // ── Meta path (Interstitial as App-Open) ──
      
    }
  }

  /// Load interstitial ad and optionally show on load.
  Future<void> loadInterstitial({
    bool adsShow = false,
    bool isPro = false,
  }) async {
    // Don't load ads for Pro users
    if (isPro) {
      debugPrint('⏭️ Skipping interstitial ad load for Pro user');
      return;
    }
    if (!_initialized) return;

    if (useAdmob) {
      // ── AdMob path ──
      if (_interstitialAd != null || _interstitialLoading) return;
      _interstitialLoading = true;
      try {
        await InterstitialAd.load(
          adUnitId: _interstitialUnitId,
          request: const AdRequest(),
          adLoadCallback: InterstitialAdLoadCallback(
            onAdLoaded: (ad) {
              _interstitialAd = ad;
              _interstitialLoading = false;
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdDismissedFullScreenContent: (ad) {
                  _interstitialAd = null;
                  loadInterstitial();
                },
                onAdFailedToShowFullScreenContent: (ad, err) {
                  _interstitialAd = null;
                  loadInterstitial();
                },
              );
              if (adsShow) {
                try {
                  ad.show();
                } catch (_) {}
              }
            },
            onAdFailedToLoad: (err) {
              _interstitialLoading = false;
              _interstitialAd = null;
              print(
                '❌ Interstitial failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _interstitialLoading = false;
        _interstitialAd = null;
      }
    } else if (useAdManager) {
      // ── Ad Manager path ──
      if (_adManagerInterstitialAd != null || _interstitialLoading) return;
      _interstitialLoading = true;
      try {
        await AdManagerInterstitialAd.load(
          adUnitId: _interstitialUnitId,
          request: const AdManagerAdRequest(),
          adLoadCallback: AdManagerInterstitialAdLoadCallback(
            onAdLoaded: (ad) {
              _adManagerInterstitialAd = ad;
              _interstitialLoading = false;
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdDismissedFullScreenContent: (ad) {
                  _adManagerInterstitialAd = null;
                  loadInterstitial();
                },
                onAdFailedToShowFullScreenContent: (ad, err) {
                  _adManagerInterstitialAd = null;
                  loadInterstitial();
                },
              );
              if (adsShow) {
                try {
                  ad.show();
                } catch (_) {}
              }
            },
            onAdFailedToLoad: (err) {
              _interstitialLoading = false;
              _adManagerInterstitialAd = null;
              print(
                '❌ AdManager Interstitial failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _interstitialLoading = false;
        _adManagerInterstitialAd = null;
      }
    } else {
      // ── Meta path ──
      
    }
  }

  Future<void> showInterstitial() async {
    if (useAdmob) {
      if (_interstitialAd == null) return;
      try {
        _interstitialAd!.show();
      } catch (_) {}
    } else if (useAdManager) {
      if (_adManagerInterstitialAd == null) return;
      try {
        _adManagerInterstitialAd!.show();
      } catch (_) {}
    } else {}
  }

  /// Show cached app-open ad.
  Future<void> showAppOpenAd({bool hasSubscription = false}) async {
    if (hasSubscription) return;
    if (useAdmob) {
      if (_appOpenAd == null) return;
      try {
        _appOpenAd!.show();
      } catch (_) {}
    } else if (useAdManager) {
      // print(_adManagerAppOpenAd == null ? 'AdManagerAppOpenAd is null' : 'AdManagerAppOpenAd is not null');
      if (_adManagerAppOpenAd == null) return;
      try {
        _adManagerAppOpenAd!.show();
      } catch (_) {}
    } else {
      
    }
  }

  /// Create a BannerAd instance. Caller must call `load()` and manage lifecycle.
  BannerAd createBannerAd({
    AdSize size = AdSize.banner,
    String? overrideUnitId,
    BannerAdListener? listener,
  }) {
    final id = overrideUnitId ?? _bannerUnitId;
    debugPrint('🔹 Creating AdMob Banner Ad:');
    debugPrint('  - Unit ID: $id');
    debugPrint('  - Size: $size');
    debugPrint('  - Debug Mode: ${adsConfig.debug}');

    return BannerAd(
      adUnitId: id,
      size: size,
      request: const AdRequest(),
      listener:
          listener ??
          BannerAdListener(
            onAdFailedToLoad: (ad, err) {
              debugPrint(
                '❌ AdMob Banner: Load failed - Code: ${err.code}, Message: ${err.message}',
              );
              ad.dispose();
            },
          ),
    );
  }

  /// Create an AdManagerBannerAd instance. Caller must call `load()` and manage lifecycle.
  AdManagerBannerAd createAdManagerBannerAd({
    required List<AdSize> sizes,
    String? overrideUnitId,
    AdManagerBannerAdListener? listener,
  }) {
    final id = overrideUnitId ?? _bannerUnitId;
    debugPrint('🔹 Creating Ad Manager Banner Ad:');
    debugPrint('  - Unit ID: $id');
    debugPrint('  - Sizes: $sizes');
    debugPrint('  - Debug Mode: ${adsConfig.debug}');

    return AdManagerBannerAd(
      adUnitId: id,
      sizes: sizes,
      request: const AdManagerAdRequest(),
      listener:
          listener ??
          AdManagerBannerAdListener(
            onAdFailedToLoad: (ad, err) {
              debugPrint(
                '❌ Ad Manager Banner: Load failed - Code: ${err.code}, Message: ${err.message}',
              );
              ad.dispose();
            },
          ),
    );
  }

  /// Load a Native Advanced Ad.
  Future<NativeAd?> loadNativeAd({
    required NativeAdListener listener,
    bool isPro = false,
  }) async {
    // Don't load ads for Pro users
    if (isPro) {
      debugPrint('⏭️ Skipping native ad load for Pro user');
      return null;
    }
    if (!_initialized || (!useAdmob && !useAdManager)) return null;
    try {
      final nativeAd = NativeAd(
        adUnitId: _nativeUnitId,
        listener: listener,
        request: useAdManager ? const AdManagerAdRequest() : const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(
          templateType: TemplateType.small,
          mainBackgroundColor: const Color.fromARGB(255, 255, 255, 255),
          cornerRadius: 10.0,
        ),
      );
      await nativeAd.load();
      return nativeAd;
    } catch (_) {
      return null;
    }
  }
}
