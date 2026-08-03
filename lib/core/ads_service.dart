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
  Completer<void>? _initCompleter;

  /// Tracks an in-flight app-open load so [showAppOpenAd] can wait briefly
  /// for it instead of silently giving up when the ad isn't cached yet.
  Completer<void>? _appOpenLoadCompleter;
  static const Duration _appOpenShowWaitTimeout = Duration(seconds: 30);

  /// When an app-open ad was last shown, used to enforce [appOpenShowCooldown].
  DateTime? _lastAppOpenShownAt;

  /// Minimum time the app must stay backgrounded before an app-open ad is
  /// shown on resume. Prevents showing during quick in-app transitions, which
  /// is what causes accidental clicks and inflated CTR.
  static const Duration appOpenMinBackground = Duration(seconds: 5);

  /// Minimum gap between two app-open shows.
  static const Duration appOpenShowCooldown = Duration(minutes: 3);
  static const Duration _metaReloadCooldown = Duration(seconds: 30);

  // AdMob fields
  AppOpenAd? _appOpenAd;
  bool _appOpenAdLoading = false;
  InterstitialAd? _interstitialAd;
  bool _interstitialLoading = false;

  /// Tracks an in-flight interstitial load so [loadInterstitialWithRetry] and
  /// [showInterstitial] can wait for the callback-based result.
  Completer<void>? _interstitialLoadCompleter;

  // Ad Manager fields
  AppOpenAd? _adManagerAppOpenAd;
  AdManagerInterstitialAd? _adManagerInterstitialAd;

  bool _metaAppOpenLoading = false;
  bool _metaInterstitialLoading = false;
  bool _metaAppOpenShowOnLoad = false;
  bool _metaInterstitialShowOnLoad = false;
  DateTime? _metaAppOpenLastLoadAttempt;
  DateTime? _metaInterstitialLastLoadAttempt;

  /// Resolves once [initialize] has completed. Lets callers (e.g. the
  /// onboarding preload) wait for the SDK instead of guessing with a delay.
  Future<void> get initialized {
    if (_initialized) return Future.value();
    _initCompleter ??= Completer<void>();
    return _initCompleter!.future;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    // If initialization is already running, just await its result.
    if (_initCompleter != null) return _initCompleter!.future;
    _initCompleter = Completer<void>();
    try {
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
    } catch (e) {
      debugPrint('⚠️ Ads initialization error: $e');
      // Even on failure, mark initialized so waiting ad loads proceed —
      // MobileAds.instance.initialize() is also called from main() and a
      // load attempt is still better than blocking forever.
      _initialized = true;
    } finally {
      // Always complete so nobody awaiting [initialized] hangs forever.
      if (!_initCompleter!.isCompleted) {
        _initCompleter!.complete();
      }
    }
  }

  String get _appOpenUnitId => adsConfig.effectiveAppOpenAdUnitId;
  String get _bannerUnitId => adsConfig.effectiveBannerAdUnitId;
  String get _interstitialUnitId => adsConfig.effectiveInterstitialAdUnitId;
  String get _nativeUnitId => adsConfig.effectiveNativeAdUnitId;

  bool _isMetaReloadCoolingDown(DateTime? lastLoadAttempt) {
    if (lastLoadAttempt == null) return false;
    return DateTime.now().difference(lastLoadAttempt) < _metaReloadCooldown;
  }

  /// Resolve any waiter in [showAppOpenAd]. Called on both load success and
  /// failure so nobody awaiting an in-flight load hangs forever.
  void _completeAppOpenLoad() {
    if (_appOpenLoadCompleter != null && !_appOpenLoadCompleter!.isCompleted) {
      _appOpenLoadCompleter!.complete();
    }
    _appOpenLoadCompleter = null;
  }

  /// Reload the next app-open ad after one was shown/dismissed or failed to
  /// show. Without this, the cache stays empty and [canShowAppOpenOnResume]
  /// can never pass again ("ad not showing" after the first resume).
  void _scheduleAppOpenReload() {
    Future.delayed(const Duration(seconds: 2), () {
      if (!_hasAppOpenAd && _appOpenLoadCompleter == null) {
        debugPrint('🔁 Reloading next app-open ad...');
        loadAppOpenAdWithRetry(maxAttempts: 2);
      }
    });
  }

  /// Whether a cached app-open ad is ready to show for the active provider.
  bool get _hasAppOpenAd {
    if (useAdmob) return _appOpenAd != null;
    if (useAdManager) return _adManagerAppOpenAd != null;
    return false;
  }

  /// Load the app-open ad, retrying up to [maxAttempts] times on failure.
  ///
  /// Ad loads are callback-based, so each attempt waits for its own result
  /// (success *or* failure) before deciding to retry. A short [retryDelay] is
  /// inserted between attempts to avoid hammering the ad server.
  Future<void> loadAppOpenAdWithRetry({
    bool adsShow = false,
    bool hasSubscription = false,
    bool isPro = false,
    int maxAttempts = 3,
    Duration retryDelay = const Duration(seconds: 2),
    Duration perAttemptTimeout = const Duration(seconds: 15),
  }) async {
    if (isPro || hasSubscription) return;
    if (_hasAppOpenAd) return;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      if (_hasAppOpenAd) return;

      await loadAppOpenAd(
        adsShow: adsShow,
        hasSubscription: hasSubscription,
        isPro: isPro,
      );

      // Wait for this attempt to actually resolve (the load result arrives via
      // a callback, not via the awaited Future above).
      final pending = _appOpenLoadCompleter;
      if (pending != null) {
        try {
          await pending.future.timeout(perAttemptTimeout);
        } catch (_) {
          // Timed out waiting — treat this attempt as failed.
        }
      }

      if (_hasAppOpenAd) {
        debugPrint('✅ App-open ad loaded on attempt $attempt');
        return;
      }

      debugPrint('⚠️ App-open ad attempt $attempt/$maxAttempts did not load');
      if (attempt < maxAttempts) {
        await Future.delayed(retryDelay);
      }
    }
    debugPrint('❌ App-open ad failed to load after $maxAttempts attempts');
  }




  /// Load app-open ad.
  /// AdMob uses AppOpenAd, Meta uses InterstitialAd as app-open equivalent.

  Future<void> loadAppOpenAd({
    bool adsShow = false,
    bool hasSubscription = false,
    bool isPro = false,
  }) async {
    // Don't load ads for Pro users
    // print('loadAppOpenAd called with isPro=$isPro, hasSubscription=$hasSubscription, adsShow=$adsShow, _initialized=$_initialized');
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

    if (hasSubscription) {
      hideLoader();
      return;
    }

    // Ensure the SDK is initialized before loading. Previously this bailed
    // out when `_initialized` was false — but callers like the app-resume
    // handler can fire before main()'s async init finishes, so the ad never
    // loaded. Now: if init is running, await it; if it never started, start it.
    if (!_initialized) {
      try {
        await initialize().timeout(const Duration(seconds: 15));
      } catch (_) {
        debugPrint('⚠️ Ads SDK not initialized in time; skipping app-open load');
        hideLoader();
        return;
      }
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
      _appOpenLoadCompleter ??= Completer<void>();
      try {
        await AppOpenAd.load(
          adUnitId: _appOpenUnitId,
          request: const AdRequest(),
          adLoadCallback: AppOpenAdLoadCallback(
            onAdLoaded: (ad) {
              _appOpenAd = ad;
              _appOpenAdLoading = false;
              _completeAppOpenLoad();
              // print('AdsService: AppOpenAd loaded. adsShow=$adsShow');
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdShowedFullScreenContent: (ad) {
                  hideLoader();
                },
                onAdDismissedFullScreenContent: (ad) {
                  _appOpenAd = null;
                  hideLoader();
                  _scheduleAppOpenReload();
                },
                onAdFailedToShowFullScreenContent: (ad, err) {
                  _appOpenAd = null;
                  hideLoader();
                  debugPrint('❌ AppOpenAd failed to show: $err');
                  _scheduleAppOpenReload();
                },
              );
              if (adsShow) {
                showAppOpenAd();
              }
            },
            onAdFailedToLoad: (err) {
              _appOpenAdLoading = false;
              _appOpenAd = null;
              _completeAppOpenLoad();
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
        _completeAppOpenLoad();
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
      _appOpenLoadCompleter ??= Completer<void>();
      try {
        await AppOpenAd.loadWithAdManagerAdRequest(
          adUnitId: _appOpenUnitId,
          adManagerAdRequest: AdManagerAdRequest(),
          adLoadCallback: AppOpenAdLoadCallback(
            onAdLoaded: (ad) {
              _adManagerAppOpenAd = ad;
              _appOpenAdLoading = false;
              _completeAppOpenLoad();
              print('AdsService: AdManagerAppOpenAd loaded. adsShow=$adsShow');
              ad.fullScreenContentCallback = FullScreenContentCallback(
                onAdShowedFullScreenContent: (ad) {
                  hideLoader();
                },
                onAdDismissedFullScreenContent: (ad) {
                  _adManagerAppOpenAd = null;
                  hideLoader();
                  _scheduleAppOpenReload();
                },
                onAdFailedToShowFullScreenContent: (ad, err) {
                  _adManagerAppOpenAd = null;
                  hideLoader();
                  debugPrint('❌ AdManager AppOpenAd failed to show: $err');
                  _scheduleAppOpenReload();
                },
              );
              if (adsShow) {
                showAppOpenAd(hasSubscription: hasSubscription);
              }
            },
            onAdFailedToLoad: (err) {
              _appOpenAdLoading = false;
              _adManagerAppOpenAd = null;
              _completeAppOpenLoad();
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
        _completeAppOpenLoad();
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
    // Wait for (or start) SDK init instead of silently bailing — see the
    // same guard in [loadAppOpenAd].
    if (!_initialized) {
      try {
        await initialize().timeout(const Duration(seconds: 15));
      } catch (_) {
        debugPrint(
          '⚠️ Ads SDK not initialized in time; skipping interstitial load',
        );
        return;
      }
    }

    if (useAdmob) {
      // ── AdMob path ──
      if (_interstitialAd != null || _interstitialLoading) return;
      _interstitialLoading = true;
      _interstitialLoadCompleter ??= Completer<void>();
      try {
        await InterstitialAd.load(
          adUnitId: _interstitialUnitId,
          request: const AdRequest(),
          adLoadCallback: InterstitialAdLoadCallback(
            onAdLoaded: (ad) {
              _interstitialAd = ad;
              _interstitialLoading = false;
              _completeInterstitialLoad();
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
              _completeInterstitialLoad();
              print(
                '❌ Interstitial failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _interstitialLoading = false;
        _interstitialAd = null;
        _completeInterstitialLoad();
      }
    } else if (useAdManager) {
      // ── Ad Manager path ──
      if (_adManagerInterstitialAd != null || _interstitialLoading) return;
      _interstitialLoading = true;
      _interstitialLoadCompleter ??= Completer<void>();
      try {
        await AdManagerInterstitialAd.load(
          adUnitId: _interstitialUnitId,
          request: const AdManagerAdRequest(),
          adLoadCallback: AdManagerInterstitialAdLoadCallback(
            onAdLoaded: (ad) {
              _adManagerInterstitialAd = ad;
              _interstitialLoading = false;
              _completeInterstitialLoad();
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
              _completeInterstitialLoad();
              print(
                '❌ AdManager Interstitial failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _interstitialLoading = false;
        _adManagerInterstitialAd = null;
        _completeInterstitialLoad();
      }
    } else {
      // ── Meta path ──
      
    }
  }

  /// Resolve any waiter awaiting an in-flight interstitial load. Called on
  /// both success and failure so nobody awaiting a load hangs forever.
  void _completeInterstitialLoad() {
    if (_interstitialLoadCompleter != null &&
        !_interstitialLoadCompleter!.isCompleted) {
      _interstitialLoadCompleter!.complete();
    }
    _interstitialLoadCompleter = null;
  }

  /// Whether a cached interstitial is ready to show for the active provider.
  bool get _hasInterstitialAd {
    if (useAdmob) return _interstitialAd != null;
    if (useAdManager) return _adManagerInterstitialAd != null;
    return false;
  }

  /// Load an interstitial, retrying up to [maxAttempts] times on failure.
  /// Each attempt waits for the callback-based result before deciding to retry.
  Future<void> loadInterstitialWithRetry({
    bool adsShow = false,
    bool isPro = false,
    int maxAttempts = 3,
    Duration retryDelay = const Duration(seconds: 2),
    Duration perAttemptTimeout = const Duration(seconds: 15),
  }) async {
    if (isPro) return;
    if (_hasInterstitialAd) return;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      if (_hasInterstitialAd) return;

      await loadInterstitial(adsShow: adsShow, isPro: isPro);

      final pending = _interstitialLoadCompleter;
      if (pending != null) {
        try {
          await pending.future.timeout(perAttemptTimeout);
        } catch (_) {
          // Timed out waiting — treat this attempt as failed.
        }
      }

      if (_hasInterstitialAd) {
        debugPrint('✅ Interstitial loaded on attempt $attempt');
        return;
      }

      debugPrint('⚠️ Interstitial attempt $attempt/$maxAttempts did not load');
      if (attempt < maxAttempts) {
        await Future.delayed(retryDelay);
      }
    }
    debugPrint('❌ Interstitial failed to load after $maxAttempts attempts');
  }

  Future<void> showInterstitial() async {
    // If a load is in flight, give it a short window to finish first.
    final pending = _interstitialLoadCompleter;
    if (pending != null) {
      try {
        await pending.future.timeout(_appOpenShowWaitTimeout);
      } catch (_) {}
    }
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

  /// Whether an app-open ad may be shown on app resume right now.
  ///
  /// Enforces the two rules that keep CTR healthy and the account safe:
  ///  1. the user must actually have been away ([appOpenMinBackground]), so we
  ///     never pop an ad during a quick in-app transition (the accidental-click
  ///     source); and
  ///  2. enough time must have passed since the last show ([appOpenShowCooldown]).
  bool canShowAppOpenOnResume({
    required bool isPro,
    required Duration backgroundedFor,
  }) {
    if (isPro) {
      debugPrint('🚫 App-open gate: user is Pro');
      return false;
    }
    print('Checking if app-open ad can be shown on resume:');
    print('  - Backgrounded for: $backgroundedFor');
    print('  - appOpenMinBackground: $appOpenMinBackground');
    print('  - appOpenShowCooldown: $appOpenShowCooldown');
    var check = backgroundedFor < appOpenMinBackground;
    print('  - Backgrounded for < appOpenMinBackground: $check');
    if (backgroundedFor < appOpenMinBackground) return false;
    if (_lastAppOpenShownAt != null &&
        DateTime.now().difference(_lastAppOpenShownAt!) < appOpenShowCooldown) {
      debugPrint('🚫 App-open gate: cooldown active (last shown '
          '${DateTime.now().difference(_lastAppOpenShownAt!)} ago)');
      return false;
    }
    // Only if an ad is cached or a load is in flight (showAppOpenAd will wait).
    final ready = _hasAppOpenAd || _appOpenLoadCompleter != null;
    if (!ready) {
      debugPrint('🚫 App-open gate: no ad cached and no load in flight');
    } else {
      debugPrint('✅ App-open gate passed '
          '(cached: $_hasAppOpenAd, loading: ${_appOpenLoadCompleter != null})');
    }
    return ready;
  }

  /// Show cached app-open ad. If a load is still in flight, wait a short
  /// window for it to finish before giving up — this fixes the race where the
  /// user completes onboarding before the preloaded ad has finished loading.
  Future<void> showAppOpenAd({bool hasSubscription = false}) async {
    if (hasSubscription) return;

    final pending = _appOpenLoadCompleter;
    if (pending != null) {
      try {
        await pending.future.timeout(_appOpenShowWaitTimeout);
      } catch (_) {
        // Timed out waiting for the load — proceed without an ad.
      }
    }

    if (useAdmob) {
      if (_appOpenAd == null) {
        debugPrint('🚫 showAppOpenAd: no AdMob app-open ad cached');
        return;
      }
      try {
        _appOpenAd!.show();
        _lastAppOpenShownAt = DateTime.now();
        debugPrint('✅ AppOpenAd shown');
      } catch (e) {
        debugPrint('❌ Failed to show AppOpenAd: $e');
      }
    } else if (useAdManager) {
      if (_adManagerAppOpenAd == null) {
        debugPrint('🚫 showAppOpenAd: no Ad Manager app-open ad cached');
        return;
      }
      try {
        _adManagerAppOpenAd!.show();
        _lastAppOpenShownAt = DateTime.now();
        debugPrint('✅ AdManager AppOpenAd shown');
      } catch (e) {
        debugPrint('❌ Failed to show AdManager AppOpenAd: $e');
      }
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
    if (!useAdmob && !useAdManager) return null;
    // Wait for (or start) SDK init instead of silently returning null — see
    // the same guard in [loadAppOpenAd].
    if (!_initialized) {
      try {
        await initialize().timeout(const Duration(seconds: 15));
      } catch (_) {
        debugPrint('⚠️ Ads SDK not initialized in time; skipping native load');
        return null;
      }
    }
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
