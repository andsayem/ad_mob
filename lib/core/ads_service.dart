import 'dart:async';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter/material.dart';
import '../ads_config.dart';

/// Lightweight AdsService to initialize the Google Mobile Ads SDK,
/// expose a simple AppOpenAd loader/show, and provide BannerAd creation.
/// Interstitial ads use a cache-management system with freshness checks.
class AdsService {
  bool _initialized = false;
  AppOpenAd? _appOpenAd;
  bool _appOpenAdLoading = false;
  InterstitialAd? _interstitialAd;
  bool _interstitialLoading = false;

  /// Tracks when the interstitial ad was loaded so we can discard stale ads.
  DateTime? _interstitialLoadedAt;

  /// Maximum age of a cached interstitial before it is considered stale.
  static const Duration _interstitialMaxAge = Duration(minutes: 10);

  Future<void> initialize() async {
    if (_initialized) return;
    // try {
    //   if (adsConfig.debug) {
    //     await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(testDeviceIds: ['EMULATOR']));
    //   }
    // } catch (_) {}
    // await MobileAds.instance.initialize();
    MobileAds.instance.initialize().then((initializationStatus) {
      initializationStatus.adapterStatuses.forEach((key, value) {
        debugPrint('Adapter status for $key: ${value.description}');
      });
    });
    _initialized = true;
  }

  String get _appOpenUnitId => adsConfig.effectiveAppOpenAdUnitId;
  String get _bannerUnitId => adsConfig.effectiveBannerAdUnitId;
  String get _interstitialUnitId => adsConfig.effectiveInterstitialAdUnitId;
  String get _nativeUnitId => adsConfig.effectiveNativeAdUnitId;

  /// Load an AppOpenAd (keeps a single cached ad).
  Future<void> loadAppOpenAd({bool adsShow = false}) async {
    if (!_initialized) return;
    if (_appOpenAd != null || _appOpenAdLoading) return;
    _appOpenAdLoading = true;
    try {
      await AppOpenAd.load(
        adUnitId: _appOpenUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _appOpenAd = ad;
            _appOpenAdLoading = false;
            if (adsShow) {
              showAppOpenAd();
            }
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                _appOpenAd = null;
                loadAppOpenAd();
              },
              onAdFailedToShowFullScreenContent: (ad, err) {
                _appOpenAd = null;
                loadAppOpenAd();
              },
            );
          },
          onAdFailedToLoad: (err) {
            _appOpenAdLoading = false;
            _appOpenAd = null;
          },
        ),
      );
    } catch (_) {
      _appOpenAdLoading = false;
      _appOpenAd = null;
    }
  }

  /// Load an interstitial ad and optionally show it when ready.
  /// The loaded timestamp is recorded so stale ads can be discarded.
  Future<void> loadInterstitial({bool adsShow = false}) async {
    if (!_initialized) return;
    if (_interstitialAd != null || _interstitialLoading) return;
    _interstitialLoading = true;
    try {
      await InterstitialAd.load(
        adUnitId: _interstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            _interstitialLoadedAt = DateTime.now();
            _interstitialLoading = false;
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (ad) {
                _disposeInterstitial();
                // Immediately preload the next ad to keep the cache warm.
                loadInterstitial();
              },
              onAdFailedToShowFullScreenContent: (ad, err) {
                _disposeInterstitial();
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
            _interstitialLoadedAt = null;
          },
        ),
      );
    } catch (_) {
      _interstitialLoading = false;
      _interstitialAd = null;
      _interstitialLoadedAt = null;
    }
  }

  /// Returns true if the cached interstitial is still fresh.
  bool get _isInterstitialFresh {
    if (_interstitialAd == null || _interstitialLoadedAt == null) return false;
    return DateTime.now().difference(_interstitialLoadedAt!) <
        _interstitialMaxAge;
  }

  /// Dispose the current interstitial and clear its timestamp.
  void _disposeInterstitial() {
    try {
      _interstitialAd?.dispose();
    } catch (_) {}
    _interstitialAd = null;
    _interstitialLoadedAt = null;
  }

  /// Show the cached interstitial if it is still fresh, and wait until the
  /// ad is fully dismissed before returning. If the ad is stale or missing,
  /// a fresh one is loaded and shown before returning.
  Future<void> showInterstitial() async {
    final completer = Completer<void>();

    void complete() {
      if (!completer.isCompleted) completer.complete();
    }

    void showWithCallback(InterstitialAd ad) {
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          _disposeInterstitial();
          loadInterstitial();
          complete();
        },
        onAdFailedToShowFullScreenContent: (ad, err) {
          _disposeInterstitial();
          loadInterstitial();
          complete();
        },
      );
      try {
        ad.show();
      } catch (_) {
        complete();
      }
    }

    if (_isInterstitialFresh) {
      showWithCallback(_interstitialAd!);
      return completer.future;
    }

    // Ad is stale or null — load a fresh one, then show it.
    _disposeInterstitial();
    if (!_initialized || _interstitialLoading) return;
    _interstitialLoading = true;
    try {
      await InterstitialAd.load(
        adUnitId: _interstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitialAd = ad;
            _interstitialLoadedAt = DateTime.now();
            _interstitialLoading = false;
            showWithCallback(ad);
          },
          onAdFailedToLoad: (err) {
            _interstitialLoading = false;
            _interstitialAd = null;
            _interstitialLoadedAt = null;
            complete();
          },
        ),
      );
    } catch (_) {
      _interstitialLoading = false;
      complete();
    }
    return completer.future;
  }

  /// Show the cached AppOpenAd if available.
  Future<void> showAppOpenAd() async {
    if (_appOpenAd == null) return;
    try {
      _appOpenAd!.show();
    } catch (_) {}
  }

  /// Create a BannerAd instance. Caller must call `load()` and manage lifecycle.
  BannerAd createBannerAd({
    AdSize size = AdSize.banner,
    String? overrideUnitId,
    BannerAdListener? listener,
  }) {
    final id = overrideUnitId ?? _bannerUnitId;
    return BannerAd(
      adUnitId: id,
      size: size,
      request: const AdRequest(),
      listener:
          listener ??
          BannerAdListener(onAdFailedToLoad: (ad, err) => ad.dispose()),
    );
  }

  /// Load a Native Advanced Ad.
  Future<NativeAd?> loadNativeAd({required NativeAdListener listener}) async {
    if (!_initialized) return null;
    try {
      final nativeAd = NativeAd(
        adUnitId: _nativeUnitId,
        listener: listener,
        request: const AdRequest(),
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
