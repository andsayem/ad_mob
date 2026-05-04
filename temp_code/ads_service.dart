import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:easy_audience_network/easy_audience_network.dart' as meta;
import 'package:flutter/material.dart';
import '../../ads_config.dart';

/// AdsService — wraps both Google AdMob and Meta Audience Network.
///
/// The active provider is controlled by the top-level [useAdmob] flag in
/// ads_config.dart.  The public method signatures are identical for both
/// providers so every call-site in the app stays unchanged when switching.
///
/// AdMob types                 → imported without a prefix (unchanged from before)
/// Meta types                  → imported as [meta.*]
/// App-Open Ad (AdMob)         → mapped to Meta Interstitial (Meta has no App-Open format)
class AdsService {
  bool _initialized = false;
  static const Duration _metaReloadCooldown = Duration(seconds: 30);

  // ── AdMob fields ──────────────────────────────────────────────────────────
  AppOpenAd? _appOpenAd;
  bool _appOpenAdLoading = false;
  InterstitialAd? _interstitialAd;
  bool _interstitialLoading = false;

  // ── Meta fields ───────────────────────────────────────────────────────────
  // Meta Interstitial acts as the App-Open equivalent (Meta has no App-Open).
  meta.InterstitialAd? _metaAppOpenAd;
  meta.InterstitialAd? _metaInterstitialAd;
  bool _metaAppOpenLoading = false;
  bool _metaInterstitialLoading = false;
  bool _metaAppOpenShowOnLoad = false;
  bool _metaInterstitialShowOnLoad = false;
  DateTime? _metaAppOpenLastLoadAttempt;
  DateTime? _metaInterstitialLastLoadAttempt;

  // ── Initialization ────────────────────────────────────────────────────────

  Future<void> initialize() async {
    if (_initialized) return;
    if (useAdmob) {
      try {
        if (adsConfig.debug) {
          await MobileAds.instance.updateRequestConfiguration(
            RequestConfiguration(testDeviceIds: ['EMULATOR']),
          );
        }
      } catch (_) {}
      await MobileAds.instance.initialize();
    } else {
      meta.EasyAudienceNetwork.init(
      testingId: "130bdcb7-6d0f-40b0-9d27-b066bc3041c2",
      testMode: true,
    );
      // Meta Audience Network — no explicit SDK init required.
      // Test ads are served automatically when using the SDK's testPlacementId
      // constants (e.g. meta.InterstitialAd.testPlacementId), which we use
      // whenever adsConfig.debug == true.
    }
    _initialized = true;
  }

  // ── Internal ID helpers (AdMob only) ─────────────────────────────────────

  String get _appOpenUnitId => adsConfig.effectiveAppOpenAdUnitId;
  String get _bannerUnitId => adsConfig.effectiveBannerAdUnitId;
  String get _interstitialUnitId => adsConfig.effectiveInterstitialAdUnitId;
  String get _nativeUnitId => adsConfig.effectiveNativeAdUnitId;

  bool _isMetaReloadCoolingDown(DateTime? lastLoadAttempt) {
    if (lastLoadAttempt == null) return false;
    return DateTime.now().difference(lastLoadAttempt) < _metaReloadCooldown;
  }

  void _scheduleMetaAppOpenReload() {
    Future.delayed(_metaReloadCooldown, () {
      if (_metaAppOpenAd == null && !_metaAppOpenLoading) {
        loadAppOpenAd();
      }
    });
  }

  void _scheduleMetaInterstitialReload() {
    Future.delayed(_metaReloadCooldown, () {
      if (_metaInterstitialAd == null && !_metaInterstitialLoading) {
        loadInterstitial();
      }
    });
  }

  // ── App-Open Ad ───────────────────────────────────────────────────────────
  // AdMob  → AppOpenAd
  // Meta   → InterstitialAd (shown full-screen like an app-open)

  Future<void> loadAppOpenAd({
    bool adsShow = false,
    bool hasSubscription = false,
  }) async {
    if (hasSubscription || !_initialized) return;

    if (useAdmob) {
      // ── AdMob path ──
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
              print('AdsService: AppOpenAd loaded. adsShow=$adsShow');
              if (adsShow) showAppOpenAd();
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
              print(
                '❌ AppOpenAd failed to load: Code ${err.code} - ${err.message}',
              );
            },
          ),
        );
      } catch (_) {
        _appOpenAdLoading = false;
        _appOpenAd = null;
      }
    } else {
      // ── Meta path (Interstitial as App-Open) ──
      if (_metaAppOpenAd != null) {
        if (adsShow) {
          await showAppOpenAd(hasSubscription: hasSubscription);
        }
        return;
      }
      if (_metaAppOpenLoading) {
        _metaAppOpenShowOnLoad = _metaAppOpenShowOnLoad || adsShow;
        return;
      }
      if (_isMetaReloadCoolingDown(_metaAppOpenLastLoadAttempt)) {
        _metaAppOpenShowOnLoad = _metaAppOpenShowOnLoad || adsShow;
        return;
      }

      _metaAppOpenLoading = true;
      _metaAppOpenShowOnLoad = _metaAppOpenShowOnLoad || adsShow;
      _metaAppOpenLastLoadAttempt = DateTime.now();
      final placementId = adsConfig.debug
          ? meta.InterstitialAd.testPlacementId
          : adsConfig.effectiveMetaInterstitialPlacementId;
      final ad = meta.InterstitialAd(placementId);
      ad.listener = meta.InterstitialAdListener(
        onLoaded: () {
          _metaAppOpenAd = ad;
          _metaAppOpenLoading = false;
          final shouldShow = _metaAppOpenShowOnLoad;
          _metaAppOpenShowOnLoad = false;
          print(
            'AdsService: Meta interstitial (app-open) loaded. adsShow=$shouldShow',
          );
          if (shouldShow) {
            showAppOpenAd(hasSubscription: hasSubscription);
          }
        },
        onDismissed: () {
          _metaAppOpenAd = null;
          _metaAppOpenLoading = false;
          _metaAppOpenShowOnLoad = false;
          ad.destroy();
          _scheduleMetaAppOpenReload();
        },
        onError: (code, message) {
          _metaAppOpenAd = null;
          _metaAppOpenLoading = false;
          print('❌ Meta App-Open Interstitial failed: $code - $message');
          _scheduleMetaAppOpenReload();
        },
        onLoggingImpression: () {},
        onClicked: () {},
        onDisplayed: () {},
      );
      ad.load();
    }
  }

  Future<void> showAppOpenAd({bool hasSubscription = false}) async {
    if (hasSubscription) return;
    if (useAdmob) {
      if (_appOpenAd == null) return;
      try {
        _appOpenAd!.show();
      } catch (_) {}
    } else {
      if (_metaAppOpenAd == null) return;
      try {
        _metaAppOpenAd!.show();
      } catch (_) {}
    }
  }

  // ── Interstitial Ad ───────────────────────────────────────────────────────

  Future<void> loadInterstitial({bool adsShow = false}) async {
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
    } else {
      // ── Meta path ──
      if (_metaInterstitialAd != null) {
        if (adsShow) {
          await showInterstitial();
        }
        return;
      }
      if (_metaInterstitialLoading) {
        _metaInterstitialShowOnLoad = _metaInterstitialShowOnLoad || adsShow;
        return;
      }
      if (_isMetaReloadCoolingDown(_metaInterstitialLastLoadAttempt)) {
        _metaInterstitialShowOnLoad = _metaInterstitialShowOnLoad || adsShow;
        return;
      }

      _metaInterstitialLoading = true;
      _metaInterstitialShowOnLoad = _metaInterstitialShowOnLoad || adsShow;
      _metaInterstitialLastLoadAttempt = DateTime.now();
      final placementId = adsConfig.debug
          ? meta.InterstitialAd.testPlacementId
          : adsConfig.effectiveMetaInterstitialPlacementId;
      final ad = meta.InterstitialAd(placementId);
      ad.listener = meta.InterstitialAdListener(
        onLoaded: () {
          _metaInterstitialAd = ad;
          _metaInterstitialLoading = false;
          final shouldShow = _metaInterstitialShowOnLoad;
          _metaInterstitialShowOnLoad = false;
          if (shouldShow) {
            showInterstitial();
          }
        },
        onDismissed: () {
          _metaInterstitialAd = null;
          _metaInterstitialLoading = false;
          _metaInterstitialShowOnLoad = false;
          ad.destroy();
          _scheduleMetaInterstitialReload();
        },
        onError: (code, message) {
          _metaInterstitialAd = null;
          _metaInterstitialLoading = false;
          print('❌ Meta Interstitial failed: $code - $message');
          _scheduleMetaInterstitialReload();
        },
        onLoggingImpression: () {},
        onClicked: () {},
        onDisplayed: () {},
      );
      ad.load();
    }
  }

  Future<void> showInterstitial() async {
    if (useAdmob) {
      if (_interstitialAd == null) return;
      try {
        _interstitialAd!.show();
      } catch (_) {}
    } else {
      if (_metaInterstitialAd == null) return;
      try {
        _metaInterstitialAd!.show();
      } catch (_) {}
    }
  }

  // ── Banner Ad (AdMob only helper — Meta banner is a self-contained widget) ─
  // Call-sites in the banner widgets check [useAdmob] before calling this.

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

  // ── Native Ad (AdMob only helper — Meta native is a self-contained widget) ─
  // Call-sites in the native widgets check [useAdmob] before calling this.

  Future<NativeAd?> loadNativeAd({
    required NativeAdListener listener,
  }) async {
    if (!_initialized || !useAdmob) return null;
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
