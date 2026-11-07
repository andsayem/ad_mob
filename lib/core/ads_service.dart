import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../ads_config.dart';
import 'ads/ad_consent.dart';
import 'ads/ad_countdown_page.dart';
import 'ads/ad_frequency.dart';
import 'ads/ad_logger.dart';
import 'ads/ad_policy.dart';

/// Production-ready ad service for app-open and interstitial ads.
///
/// Built around Google's invalid-traffic guidance: ads are never shown as a
/// direct synchronous response to a tap. Instead they appear only after the
/// destination screen (or the resumed screen) is settled, behind a short
/// neutral countdown that lets the user orient themselves.
///
/// Safety properties:
///  * A global mutex guarantees at most one full-screen ad is in flight at
///    any moment; double `show()` calls and stale/disposed ads are rejected.
///  * App-open ads older than [AdPolicy.appOpenAdMaxAge] are treated as
///    expired and discarded before showing.
///  * Every failure path degrades gracefully — the app flow always continues.
class AdsService {
  AdsService({AdFrequency? frequency})
    : _frequency = frequency ?? AdFrequency();

  // ── SDK state ──
  bool _initialized = false;
  bool _sdkStarted = false;
  Completer<void>? _initCompleter;

  // ── Frequency gating ──
  final AdFrequency _frequency;

  // ── Global mutex: only one full-screen ad at a time ──
  bool _isFullScreenAdActive = false;

  /// Resolves with `true` once the platform ad takes over the screen, or
  /// `false` when it fails to show. Awaited (bounded by
  /// [AdPolicy.adPresentationTimeout]) during the countdown handover so the
  /// overlay dismisses seamlessly when the ad appears — or promptly when it
  /// cannot.
  Completer<bool>? _adPresentation;

  // ── App open state ──
  AppOpenAd? _appOpenAd;
  DateTime? _appOpenLoadedAt;
  bool _appOpenLoading = false;
  Completer<void>? _appOpenLoadCompleter;

  // ── Interstitial state ──
  InterstitialAd? _interstitialAd;
  AdManagerInterstitialAd? _adManagerInterstitialAd;
  bool _interstitialLoading = false;
  Completer<void>? _interstitialLoadCompleter;

  // ── Rewarded state ──
  RewardedAd? _rewardedAd;
  DateTime? _rewardedLoadedAt;
  bool _rewardedLoading = false;
  Completer<void>? _rewardedLoadCompleter;

  /// When the last full-screen ad (of any kind) closed. App-open ads are held
  /// back briefly afterwards so one never chains onto another.
  DateTime? _lastFullScreenClosedAt;
  static const Duration _postAdQuietPeriod = Duration(seconds: 5);

  /// Google recommends showing rewarded ads within an hour of loading.
  static const Duration _rewardedAdMaxAge = Duration(minutes: 55);

  /// Minimum age for a cached app-open ad before it is considered expired.
  static const Duration _appOpenAdMaxAge = AdPolicy.appOpenAdMaxAge;

  String get _appOpenUnitId => adsConfig.effectiveAppOpenAdUnitId;
  String get _interstitialUnitId => adsConfig.effectiveInterstitialAdUnitId;
  String get _rewardedUnitId => adsConfig.effectiveRewardedAdUnitId;

  /// Resolves once [initialize] has completed. Lets callers wait for the SDK
  /// instead of guessing with arbitrary delays.
  Future<void> get initialized {
    if (_initialized) return Future.value();
    _initCompleter ??= Completer<void>();
    return _initCompleter!.future;
  }

  // ────────────────────────────────────────────────────────────────────────
  // Initialization
  // ────────────────────────────────────────────────────────────────────────

  /// Initializes the Mobile Ads SDK. Idempotent and concurrent-call safe.
  Future<void> initialize() async {
    if (_initialized) return;
    if (_initCompleter != null) return _initCompleter!.future;

    _initCompleter = Completer<void>();
    try {
      if (AdsConfig.isGoogleAds) {
        if (adsConfig.debug) {
          final testDevices = ['130bdcb7-6d0f-40b0-9d27-b066bc3041c2'];
          try {
            await MobileAds.instance.updateRequestConfiguration(
              RequestConfiguration(
                testDeviceIds: testDevices,
                tagForChildDirectedTreatment:
                    TagForChildDirectedTreatment.unspecified,
              ),
            );
            AdLogger.log(
              AdEvent.sdkInitialized,
              'test devices configured: $testDevices',
            );
          } catch (e) {
            AdLogger.log(AdEvent.failed, 'request configuration: $e');
          }
        }
        // Consent comes first: the SDK starts only once the user's choice
        // (or their region) allows ad requests.
        final canRequest = await AdConsent.gather();
        await AdConsent.requestTrackingAuthorization();
        if (canRequest) await _startSdk();
      }
      _initialized = true;
    } catch (e) {
      AdLogger.log(AdEvent.failed, 'initialization: $e');
      // Still mark initialized — a blocked init must not stall ad loads
      // forever; individual load attempts surface their own errors.
      _initialized = true;
    } finally {
      if (!_initCompleter!.isCompleted) {
        _initCompleter!.complete();
      }
    }
  }

  Future<void> _startSdk() async {
    if (_sdkStarted) return;
    await MobileAds.instance.initialize();
    _sdkStarted = true;
    AdLogger.log(
      AdEvent.sdkInitialized,
      'provider: ${useAdManager ? "Ad Manager" : "AdMob"}, '
      'debug: ${adsConfig.debug}',
    );
  }

  /// Whether ads may be requested right now: the SDK is initialized and
  /// the user's consent allows it. Starts the SDK late if consent was given
  /// after launch (e.g. from the privacy options form).
  Future<bool> canLoadAds() => _ensureInitialized();

  Future<bool> _ensureInitialized() async {
    if (!_initialized) {
      try {
        // Generous: the consent form may be on screen during first launch.
        await initialize().timeout(const Duration(seconds: 60));
      } catch (_) {
        AdLogger.log(AdEvent.failed, 'SDK not initialized in time');
        return false;
      }
    }
    if (!AdsConfig.isGoogleAds) return _initialized;
    if (!await AdConsent.canRequestAds()) {
      AdLogger.log(AdEvent.blocked, 'no ad consent');
      return false;
    }
    try {
      await _startSdk();
    } catch (e) {
      AdLogger.log(AdEvent.failed, 'initialization: $e');
    }
    return true;
  }

  // ────────────────────────────────────────────────────────────────────────
  // App open ads
  // ────────────────────────────────────────────────────────────────────────

  /// Loads an app-open ad in the background.
  ///
  /// Fire-and-forget: safe to call at any point (startup preload, after a
  /// show, after a resume). Never throws and never blocks the app flow.
  Future<void> loadAppOpenAd({bool isPro = false}) async {
    if (isPro) return;
    if (_appOpenAd != null || _appOpenLoading) return;
    if (!await _ensureInitialized()) return;

    _appOpenLoading = true;
    _appOpenLoadCompleter ??= Completer<void>();

    void onLoadResolved() {
      _appOpenLoading = false;
      _completeAppOpenLoad();
    }

    try {
      final callback = AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          // Discard a stale cache slot if a newer load already replaced it.
          if (_appOpenAd != null) {
            ad.dispose();
            onLoadResolved();
            return;
          }
          _appOpenAd = ad;
          _appOpenLoadedAt = DateTime.now();
          ad.fullScreenContentCallback = _appOpenFullScreenCallback(
            () => _scheduleAppOpenReload(),
          );
          onLoadResolved();
          AdLogger.log(AdEvent.loaded, 'app open');
        },
        onAdFailedToLoad: (error) {
          _appOpenAd = null;
          _appOpenLoadedAt = null;
          onLoadResolved();
          AdLogger.log(
            AdEvent.loadFailed,
            'app open (code ${error.code}: ${error.message})',
          );
        },
      );

      if (useAdManager) {
        await AppOpenAd.loadWithAdManagerAdRequest(
          adUnitId: _appOpenUnitId,
          adManagerAdRequest: AdManagerAdRequest(),
          adLoadCallback: callback,
        );
      } else {
        await AppOpenAd.load(
          adUnitId: _appOpenUnitId,
          request: const AdRequest(),
          adLoadCallback: callback,
        );
      }
    } catch (e) {
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      onLoadResolved();
      AdLogger.log(AdEvent.loadFailed, 'app open ($e)');
    }
  }

  /// Loads an app-open ad with retries (background preload).
  ///
  /// Each attempt waits for the callback-based result before retrying, with
  /// a short pause between attempts to avoid hammering the ad server.
  Future<void> loadAppOpenAdWithRetry({
    bool isPro = false,
    int maxAttempts = 3,
    Duration retryDelay = const Duration(seconds: 2),
    Duration perAttemptTimeout = const Duration(seconds: 15),
  }) async {
    if (isPro || _appOpenAd != null) return;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      if (_appOpenAd != null) return;

      await loadAppOpenAd(isPro: isPro);

      // The load result arrives via a callback, not via the awaited future
      // above — wait for it to resolve before judging the attempt.
      final pending = _appOpenLoadCompleter;
      if (pending != null) {
        try {
          await pending.future.timeout(perAttemptTimeout);
        } catch (_) {
          // Timed out waiting — treat this attempt as failed.
        }
      }

      if (_appOpenAd != null) return;
      if (attempt < maxAttempts) await Future.delayed(retryDelay);
    }
    AdLogger.log(AdEvent.loadFailed, 'app open (no fill after retries)');
  }

  /// Whether an app-open ad may be shown on app resume right now.
  ///
  /// Gates: not Pro, genuinely backgrounded long enough, cooldown elapsed,
  /// no other full-screen ad active, and an ad cached or loading.
  bool canShowAppOpenOnResume({
    required bool isPro,
    required Duration backgroundedFor,
  }) {
    if (isPro) {
      AdLogger.log(AdEvent.skipped, 'app open gate: user is Pro');
      return false;
    }
    if (backgroundedFor < AdPolicy.appOpenMinBackground) {
      return false;
    }
    if (_frequency.isAppOpenCoolingDown) {
      AdLogger.log(AdEvent.blocked, 'app open gate: cooldown active');
      return false;
    }
    if (_isFullScreenAdActive) {
      AdLogger.log(AdEvent.blocked, 'app open gate: another ad active');
      return false;
    }
    final lastClosed = _lastFullScreenClosedAt;
    if (lastClosed != null &&
        DateTime.now().difference(lastClosed) < _postAdQuietPeriod) {
      AdLogger.log(AdEvent.blocked, 'app open gate: another ad just closed');
      return false;
    }
    final ready = _appOpenAd != null || _appOpenLoadCompleter != null;
    if (!ready) {
      AdLogger.log(AdEvent.blocked, 'app open gate: no ad available');
    }
    return ready;
  }

  /// Shows the app-open ad behind the mandatory countdown.
  ///
  /// Flow: countdown overlay → `show()` → platform ad takes over. Any
  /// failure (no ad, expired ad, blocked mutex) closes the countdown and the
  /// app continues normally. With [cancelOnInteraction] (resume flow) the
  /// first touch during the countdown cancels the ad.
  Future<bool> showAppOpenAd({
    required BuildContext context,
    bool isPro = false,
    bool cancelOnInteraction = false,
  }) async {
    if (isPro) return false;
    if (!context.mounted) return false;

    return _runFullScreenAd(
      kind: 'app open',
      context: context,
      cancelOnInteraction: cancelOnInteraction,
      gate: () => canShowAppOpenOnResume(
        isPro: isPro,
        backgroundedFor: AdPolicy.appOpenMinBackground,
      ),
      waitForPendingLoad: _awaitPendingAppOpenLoad,
      prepareAd: _prepareAppOpenAd,
      presentAd: _presentAppOpenAd,
    );
  }

  /// Drops an expired cached app-open ad and returns whether a valid one
  /// remains. Called on resume and right before showing.
  bool _isAppOpenAdValid() {
    final ad = _appOpenAd;
    if (ad == null) return false;
    final loadedAt = _appOpenLoadedAt;
    if (loadedAt == null ||
        DateTime.now().difference(loadedAt) > _appOpenAdMaxAge) {
      AdLogger.log(AdEvent.expired, 'app open (older than $_appOpenAdMaxAge)');
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      unawaited(ad.dispose());
      return false;
    }
    return true;
  }

  Future<void> _awaitPendingAppOpenLoad() async {
    final pending = _appOpenLoadCompleter;
    if (pending == null) return;
    try {
      await pending.future.timeout(AdPolicy.pendingLoadWaitTimeout);
    } catch (_) {
      // Proceed without an ad — the countdown will close gracefully.
    }
  }

  Future<bool> _prepareAppOpenAd() async {
    if (!_isAppOpenAdValid()) {
      // Kick off a fresh load so the cache is ready for the next resume.
      unawaited(loadAppOpenAd());
      return false;
    }
    return true;
  }

  Future<void> _presentAppOpenAd() async {
    final ad = _appOpenAd;
    if (ad == null) return;
    try {
      await ad.show();
    } catch (e) {
      AdLogger.log(AdEvent.failed, 'app open show: $e');
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      unawaited(ad.dispose());
      _scheduleAppOpenReload();
    }
  }

  /// Reloads the next app-open ad after one was shown/dismissed or failed.
  /// Without this the cache stays empty and no later resume can pass the
  /// availability gate.
  void _scheduleAppOpenReload() {
    Future.delayed(const Duration(seconds: 2), () {
      if (_appOpenAd == null && _appOpenLoadCompleter == null) {
        unawaited(loadAppOpenAdWithRetry(maxAttempts: 2));
      }
    });
  }

  void _completeAppOpenLoad() {
    final completer = _appOpenLoadCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _appOpenLoadCompleter = null;
  }

  // ────────────────────────────────────────────────────────────────────────
  // Interstitial ads
  // ────────────────────────────────────────────────────────────────────────

  /// Loads an interstitial in the background (preload the next one).
  Future<void> loadInterstitial({bool isPro = false}) async {
    if (isPro) return;
    if (_hasInterstitialAd || _interstitialLoading) return;
    if (!await _ensureInitialized()) return;

    _interstitialLoading = true;
    _interstitialLoadCompleter ??= Completer<void>();

    void onLoadResolved() {
      _interstitialLoading = false;
      _completeInterstitialLoad();
    }

    if (useAdManager) {
      try {
        await AdManagerInterstitialAd.load(
          adUnitId: _interstitialUnitId,
          request: const AdManagerAdRequest(),
          adLoadCallback: AdManagerInterstitialAdLoadCallback(
            onAdLoaded: (ad) {
              if (_adManagerInterstitialAd != null) {
                ad.dispose();
                onLoadResolved();
                return;
              }
              _adManagerInterstitialAd = ad;
              ad.fullScreenContentCallback =
                  _interstitialAdManagerFullScreenCallback(
                    () => _scheduleInterstitialReload(),
                  );
              onLoadResolved();
              AdLogger.log(AdEvent.loaded, 'interstitial');
            },
            onAdFailedToLoad: (error) {
              _adManagerInterstitialAd = null;
              onLoadResolved();
              AdLogger.log(
                AdEvent.loadFailed,
                'interstitial (code ${error.code}: ${error.message})',
              );
            },
          ),
        );
      } catch (e) {
        _adManagerInterstitialAd = null;
        onLoadResolved();
        AdLogger.log(AdEvent.loadFailed, 'interstitial ($e)');
      }
      return;
    }

    try {
      await InterstitialAd.load(
        adUnitId: _interstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (_interstitialAd != null) {
              ad.dispose();
              onLoadResolved();
              return;
            }
            _interstitialAd = ad;
            ad.fullScreenContentCallback = _interstitialAdMobFullScreenCallback(
              () => _scheduleInterstitialReload(),
            );
            onLoadResolved();
            AdLogger.log(AdEvent.loaded, 'interstitial');
          },
          onAdFailedToLoad: (error) {
            _interstitialAd = null;
            onLoadResolved();
            AdLogger.log(
              AdEvent.loadFailed,
              'interstitial (code ${error.code}: ${error.message})',
            );
          },
        ),
      );
    } catch (e) {
      _interstitialAd = null;
      onLoadResolved();
      AdLogger.log(AdEvent.loadFailed, 'interstitial ($e)');
    }
  }

  /// Loads an interstitial with retries (background preload).
  Future<void> loadInterstitialWithRetry({
    bool isPro = false,
    int maxAttempts = 3,
    Duration retryDelay = const Duration(seconds: 2),
    Duration perAttemptTimeout = const Duration(seconds: 15),
  }) async {
    if (isPro || _hasInterstitialAd) return;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      if (_hasInterstitialAd) return;

      await loadInterstitial(isPro: isPro);

      final pending = _interstitialLoadCompleter;
      if (pending != null) {
        try {
          await pending.future.timeout(perAttemptTimeout);
        } catch (_) {
          // Timed out waiting — treat this attempt as failed.
        }
      }

      if (_hasInterstitialAd) return;
      if (attempt < maxAttempts) await Future.delayed(retryDelay);
    }
    AdLogger.log(AdEvent.loadFailed, 'interstitial (no fill after retries)');
  }

  bool get _hasInterstitialAd =>
      _interstitialAd != null || _adManagerInterstitialAd != null;

  /// Shows an interstitial behind the mandatory countdown.
  ///
  /// Safe to call from any trigger point — the frequency controller and the
  /// mutex decide whether an ad may actually appear. On any rejection the
  /// call returns `false` immediately and the app flow continues.
  Future<bool> showInterstitialAd({
    required BuildContext context,
    bool isPro = false,
    bool cancelOnInteraction = false,
  }) async {
    if (isPro) return false;
    if (!context.mounted) return false;
    if (!_frequency.canShowInterstitial) {
      AdLogger.log(AdEvent.blocked, 'interstitial: frequency limit');
      return false;
    }

    return _runFullScreenAd(
      kind: 'interstitial',
      context: context,
      cancelOnInteraction: cancelOnInteraction,
      gate: () => true,
      waitForPendingLoad: _awaitPendingInterstitialLoad,
      prepareAd: _prepareInterstitialAd,
      presentAd: _presentInterstitialAd,
    );
  }

  Future<void> _awaitPendingInterstitialLoad() async {
    final pending = _interstitialLoadCompleter;
    if (pending == null) return;
    try {
      await pending.future.timeout(AdPolicy.pendingLoadWaitTimeout);
    } catch (_) {
      // Proceed without an ad — the countdown will close gracefully.
    }
  }

  Future<bool> _prepareInterstitialAd() async {
    if (!_hasInterstitialAd) {
      unawaited(loadInterstitial());
      return false;
    }
    return true;
  }

  Future<void> _presentInterstitialAd() async {
    try {
      if (useAdManager) {
        await _adManagerInterstitialAd?.show();
      } else {
        await _interstitialAd?.show();
      }
    } catch (e) {
      AdLogger.log(AdEvent.failed, 'interstitial show: $e');
      _disposeInterstitialCache();
      _scheduleInterstitialReload();
    }
  }

  void _scheduleInterstitialReload() {
    Future.delayed(const Duration(seconds: 2), () {
      if (!_hasInterstitialAd && _interstitialLoadCompleter == null) {
        unawaited(loadInterstitialWithRetry(maxAttempts: 2));
      }
    });
  }

  void _completeInterstitialLoad() {
    final completer = _interstitialLoadCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _interstitialLoadCompleter = null;
  }

  void _disposeInterstitialCache() {
    _interstitialAd = null;
    _adManagerInterstitialAd = null;
  }

  // ────────────────────────────────────────────────────────────────────────
  // Rewarded ads
  // ────────────────────────────────────────────────────────────────────────
  //
  // Rewarded ads are always opt-in: the user explicitly taps "Watch ad" and
  // knows what they get, so they are shown directly (no countdown) and are
  // not subject to the interstitial frequency cap. They still share the
  // full-screen mutex so they never overlap another ad.

  /// Whether a fresh rewarded ad is cached and ready to show.
  bool get hasRewardedAd {
    final ad = _rewardedAd;
    final loadedAt = _rewardedLoadedAt;
    if (ad == null) return false;
    if (loadedAt == null ||
        DateTime.now().difference(loadedAt) > _rewardedAdMaxAge) {
      AdLogger.log(AdEvent.expired, 'rewarded (older than $_rewardedAdMaxAge)');
      _rewardedAd = null;
      _rewardedLoadedAt = null;
      unawaited(ad.dispose());
      return false;
    }
    return true;
  }

  /// Preloads a rewarded ad. Fire-and-forget; never throws.
  Future<void> loadRewarded() async {
    if (hasRewardedAd || _rewardedLoading) return;
    if (!await _ensureInitialized()) return;

    _rewardedLoading = true;
    _rewardedLoadCompleter ??= Completer<void>();

    void onLoadResolved() {
      _rewardedLoading = false;
      final completer = _rewardedLoadCompleter;
      _rewardedLoadCompleter = null;
      if (completer != null && !completer.isCompleted) completer.complete();
    }

    final callback = RewardedAdLoadCallback(
      onAdLoaded: (ad) {
        if (_rewardedAd != null) {
          ad.dispose();
          onLoadResolved();
          return;
        }
        _rewardedAd = ad;
        _rewardedLoadedAt = DateTime.now();
        onLoadResolved();
        AdLogger.log(AdEvent.loaded, 'rewarded');
      },
      onAdFailedToLoad: (error) {
        _rewardedAd = null;
        _rewardedLoadedAt = null;
        onLoadResolved();
        AdLogger.log(
          AdEvent.loadFailed,
          'rewarded (code ${error.code}: ${error.message})',
        );
      },
    );

    try {
      if (useAdManager) {
        await RewardedAd.loadWithAdManagerAdRequest(
          adUnitId: _rewardedUnitId,
          adManagerRequest: const AdManagerAdRequest(),
          rewardedAdLoadCallback: callback,
        );
      } else {
        await RewardedAd.load(
          adUnitId: _rewardedUnitId,
          request: const AdRequest(),
          rewardedAdLoadCallback: callback,
        );
      }
    } catch (e) {
      _rewardedAd = null;
      _rewardedLoadedAt = null;
      onLoadResolved();
      AdLogger.log(AdEvent.loadFailed, 'rewarded ($e)');
    }
  }

  /// Shows a rewarded ad. [onEarned] runs once if the user earns the reward
  /// (it may run before the ad is dismissed). Resolves when the ad is closed.
  Future<RewardedAdResult> showRewardedAd({
    required void Function() onEarned,
  }) async {
    if (_isFullScreenAdActive) {
      AdLogger.log(AdEvent.blocked, 'rewarded: another full-screen ad active');
      return RewardedAdResult.busy;
    }

    if (!hasRewardedAd) {
      unawaited(loadRewarded());
      final pending = _rewardedLoadCompleter;
      if (pending != null) {
        try {
          await pending.future.timeout(AdPolicy.pendingLoadWaitTimeout);
        } catch (_) {
          // Proceed — reported as unavailable below.
        }
      }
    }
    final ad = hasRewardedAd ? _rewardedAd : null;
    if (ad == null) {
      AdLogger.log(AdEvent.skipped, 'rewarded: no ad ready');
      return RewardedAdResult.unavailable;
    }
    if (_isFullScreenAdActive) return RewardedAdResult.busy;

    // Take the ad out of the cache: a rewarded ad can be shown only once.
    _rewardedAd = null;
    _rewardedLoadedAt = null;
    _isFullScreenAdActive = true;

    var earned = false;
    final closed = Completer<void>();
    void finish() {
      if (closed.isCompleted) return;
      closed.complete();
      unawaited(ad.dispose());
      // Preload the next one so it is ready once the cooldown ends.
      Future.delayed(const Duration(seconds: 2), loadRewarded);
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (_) => _onFullScreenShown('rewarded'),
      onAdImpression: (_) =>
          AdLogger.log(AdEvent.showing, 'rewarded impression'),
      onAdClicked: (_) => AdLogger.log(AdEvent.showing, 'rewarded clicked'),
      onAdDismissedFullScreenContent: (_) {
        _onFullScreenClosed('rewarded');
        finish();
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        _onFullScreenFailedToShow('rewarded', ad, error);
        finish();
      },
    );

    final tookOver = await _handOverToAd('rewarded', () async {
      try {
        await ad.show(
          onUserEarnedReward: (_, reward) {
            if (earned) return;
            earned = true;
            AdLogger.log(
              AdEvent.showing,
              'rewarded earned (${reward.amount} ${reward.type})',
            );
            onEarned();
          },
        );
      } catch (e) {
        AdLogger.log(AdEvent.failed, 'rewarded show: $e');
        _isFullScreenAdActive = false;
        finish();
      }
    }, timeout: const Duration(seconds: 5));

    if (!tookOver && !closed.isCompleted) {
      // Never appeared and no callback arrived: release and give up.
      _isFullScreenAdActive = false;
      finish();
    } else {
      await closed.future;
    }
    if (earned) return RewardedAdResult.earned;
    return tookOver ? RewardedAdResult.dismissed : RewardedAdResult.unavailable;
  }

  // ────────────────────────────────────────────────────────────────────────
  // Frequency / lifecycle hooks
  // ────────────────────────────────────────────────────────────────────────

  /// Records a root-level screen navigation (used by the screen-count
  /// frequency rule). Call once per pushed route.
  void recordScreenNavigation() => _frequency.recordScreenNavigation();

  /// Invalidates the cached app-open ad when the app is detached. The native
  /// objects may not survive process death; showing them later would surface
  /// an expired ad. A fresh load is scheduled for the next foreground.
  void handleAppDetached() {
    final ad = _appOpenAd;
    if (ad != null) {
      AdLogger.log(AdEvent.expired, 'app open (app detached)');
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      unawaited(ad.dispose());
    }
  }

  // ────────────────────────────────────────────────────────────────────────
  // Shared full-screen pipeline (countdown → mutex → show → callbacks)
  // ────────────────────────────────────────────────────────────────────────

  Future<bool> _runFullScreenAd({
    required String kind,
    required BuildContext context,
    required FutureOr<bool> Function() gate,
    required Future<void> Function() waitForPendingLoad,
    required Future<bool> Function() prepareAd,
    required Future<void> Function() presentAd,
    bool cancelOnInteraction = false,
  }) async {
    if (!await gate()) return false;

    if (_isFullScreenAdActive) {
      AdLogger.log(AdEvent.blocked, '$kind: another full-screen ad active');
      return false;
    }

    if (!context.mounted) return false;

    // The mutex is taken before the countdown so no other ad can start while
    // the user watches the countdown. The synchronous check-and-set above is
    // race-free on the single-threaded Dart event loop.
    _isFullScreenAdActive = true;

    // Whether the platform ad actually took over the screen. Set by the
    // handover; when true, the mutex is released by the dismiss/failure
    // full-screen callbacks instead of the `finally` below.
    var adTookOver = false;

    try {
      // Wait for an in-flight load, then validate the cached ad — all before
      // the user ever sees a countdown. A rejected ad must not produce a
      // countdown that "shows nothing".
      await waitForPendingLoad();
      final hasAd = await prepareAd();
      if (!hasAd) {
        AdLogger.log(AdEvent.skipped, '$kind: no ad ready');
        return false;
      }
      if (!context.mounted) return false;

      final started = await AdCountdownPage.show(
        context: context,
        duration: AdPolicy.countdownDuration,
        cancelOnInteraction: cancelOnInteraction,
        onFinished: () async {
          adTookOver = await _handOverToAd(kind, presentAd);
        },
      );

      if (started) {
        AdLogger.log(AdEvent.showing, kind);
      } else {
        AdLogger.log(AdEvent.skipped, '$kind: countdown cancelled');
      }
      return started;
    } catch (e) {
      AdLogger.log(AdEvent.failed, '$kind pipeline: $e');
      return false;
    } finally {
      // If the platform ad is on screen, the lock stays held until the
      // dismiss/failure callbacks release it. Otherwise release it here.
      if (!adTookOver) {
        _isFullScreenAdActive = false;
      }
    }
  }

  /// Called when the countdown reaches zero: presents the ad and reports
  /// whether the platform took over the screen.
  ///
  /// Waits at most [AdPolicy.adPresentationTimeout] for the show/failed
  /// signal so the countdown closes and the app continues even when the ad
  /// never appears (e.g. native show rejected with no callback).
  Future<bool> _handOverToAd(
    String kind,
    Future<void> Function() presentAd, {
    Duration timeout = AdPolicy.adPresentationTimeout,
  }) async {
    final presentation = Completer<bool>();
    _adPresentation = presentation;
    unawaited(presentAd());

    bool tookOver;
    try {
      tookOver = await presentation.future.timeout(timeout);
    } catch (_) {
      // Timeout or error — treat as "ad did not appear".
      tookOver = false;
    }
    if (_adPresentation == presentation) {
      _adPresentation = null;
    }

    if (!tookOver) {
      AdLogger.log(AdEvent.failed, '$kind: did not take over screen');
    }
    return tookOver;
  }

  /// The platform ad took over the screen. Resolves the pending handover and
  /// (re-)arms the mutex for the case where the show signal arrived after
  /// the handover already gave up; the dismiss/failure callbacks release it.
  void _onFullScreenShown(String kind) {
    AdLogger.log(AdEvent.showing, '$kind (full screen content)');
    _isFullScreenAdActive = true;
    final completer = _adPresentation;
    if (completer != null && !completer.isCompleted) {
      completer.complete(true);
    }
  }

  /// Full-screen lifecycle bookkeeping shared by app open and interstitial.
  void _onFullScreenClosed(String kind) {
    AdLogger.log(AdEvent.closed, kind);
    _isFullScreenAdActive = false;
    _lastFullScreenClosedAt = DateTime.now();
    final completer = _adPresentation;
    _adPresentation = null;
    if (completer != null && !completer.isCompleted) {
      // Defensive: a dismiss without a prior show signal also ends the wait.
      completer.complete(false);
    }
  }

  void _onFullScreenFailedToShow(String kind, Ad ad, AdError error) {
    AdLogger.log(
      AdEvent.failed,
      '$kind (code ${error.code}: ${error.message})',
    );
    _isFullScreenAdActive = false;
    _lastFullScreenClosedAt = DateTime.now();
    final completer = _adPresentation;
    _adPresentation = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(false);
    }
  }

  FullScreenContentCallback<AppOpenAd> _appOpenFullScreenCallback(
    void Function() onConsumed,
  ) {
    return FullScreenContentCallback<AppOpenAd>(
      onAdShowedFullScreenContent: (_) => _onFullScreenShown('app open'),
      onAdImpression: (_) =>
          AdLogger.log(AdEvent.showing, 'app open impression'),
      onAdClicked: (_) => AdLogger.log(AdEvent.showing, 'app open clicked'),
      onAdDismissedFullScreenContent: (ad) {
        _appOpenAd = null;
        _appOpenLoadedAt = null;
        unawaited(ad.dispose());
        _onFullScreenClosed('app open');
        _frequency.recordAppOpenShown();
        onConsumed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _appOpenAd = null;
        _appOpenLoadedAt = null;
        unawaited(ad.dispose());
        _onFullScreenFailedToShow('app open', ad, error);
        onConsumed();
      },
    );
  }

  FullScreenContentCallback<AdManagerInterstitialAd>
  _interstitialAdManagerFullScreenCallback(void Function() onConsumed) {
    return FullScreenContentCallback<AdManagerInterstitialAd>(
      onAdShowedFullScreenContent: (_) => _onFullScreenShown('interstitial'),
      onAdImpression: (_) =>
          AdLogger.log(AdEvent.showing, 'interstitial impression'),
      onAdClicked: (_) => AdLogger.log(AdEvent.showing, 'interstitial clicked'),
      onAdDismissedFullScreenContent: (ad) {
        _disposeInterstitialCache();
        unawaited(ad.dispose());
        _onFullScreenClosed('interstitial');
        _frequency.recordInterstitialShown();
        onConsumed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _disposeInterstitialCache();
        unawaited(ad.dispose());
        _onFullScreenFailedToShow('interstitial', ad, error);
        onConsumed();
      },
    );
  }

  FullScreenContentCallback<InterstitialAd>
  _interstitialAdMobFullScreenCallback(void Function() onConsumed) {
    return FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (_) => _onFullScreenShown('interstitial'),
      onAdImpression: (_) =>
          AdLogger.log(AdEvent.showing, 'interstitial impression'),
      onAdClicked: (_) => AdLogger.log(AdEvent.showing, 'interstitial clicked'),
      onAdDismissedFullScreenContent: (ad) {
        _disposeInterstitialCache();
        unawaited(ad.dispose());
        _onFullScreenClosed('interstitial');
        _frequency.recordInterstitialShown();
        onConsumed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _disposeInterstitialCache();
        unawaited(ad.dispose());
        _onFullScreenFailedToShow('interstitial', ad, error);
        onConsumed();
      },
    );
  }
}

/// Outcome of [AdsService.showRewardedAd].
enum RewardedAdResult {
  /// The user earned the reward.
  earned,

  /// The ad was shown but closed before the reward was earned.
  dismissed,

  /// No ad could be loaded or shown.
  unavailable,

  /// Another full-screen ad is currently on screen.
  busy,
}
