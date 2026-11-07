import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../features/subscription/subscription_provider.dart';
import '../../ads_config.dart';
import '../providers.dart';

/// Inline adaptive banner following Google's official implementation.
/// https://developers.google.com/ad-manager/mobile-ads-sdk/flutter/banner/inline-adaptive
///
/// Request discipline (each of these used to trigger a fresh ad request):
///  * Loads once per widget lifetime and only reloads when the available
///    width actually changes (rotation / resize) — not on every MediaQuery
///    change such as the keyboard opening.
///  * Stays alive while scrolled out of a lazy list, so scrolling back to the
///    top does not request a new ad.
///  * A superseded or unmounted load disposes its ad instead of leaking it.
///  * A failed load is not retried in a loop; one retry after
///    [_retryDelay] at most.
///  * Pro users never request ads, and an active banner is released when the
///    user upgrades.
/// Puts a banner above content that fills the screen, such as an empty state,
/// on pages that otherwise show their banner as the first list item.
class BannerAbove extends StatelessWidget {
  final Widget child;
  const BannerAbove({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: AdaptiveBanner(),
        ),
        Expanded(child: child),
      ],
    );
  }
}

class AdaptiveBanner extends ConsumerStatefulWidget {
  final String? overrideUnitId;
  const AdaptiveBanner({super.key, this.overrideUnitId});

  @override
  ConsumerState<AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends ConsumerState<AdaptiveBanner>
    with AutomaticKeepAliveClientMixin {
  static const double _insets = 16.0;
  static const double _contentGap = 16.0;
  static const Duration _retryDelay = Duration(seconds: 60);

  AdWithView? _ad;
  AdWithView? _pendingAd;
  AdSize? _adSize;

  /// Width the current ad (loaded or in flight) was requested for.
  int? _requestedWidth;

  /// Incremented on every load so late callbacks from a superseded request
  /// can recognise themselves and dispose their ad.
  int _generation = 0;
  bool _retried = false;

  String get _unitId =>
      widget.overrideUnitId ?? adsConfig.effectiveBannerAdUnitId;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!(useAdmob || useAdManager)) return;
    // sizeOf only rebuilds on size changes — not on insets/padding changes.
    final width = (MediaQuery.sizeOf(context).width - 2 * _insets).truncate();
    if (width <= 0 || width == _requestedWidth) return;
    _loadAd(width);
  }

  Future<void> _loadAd(int width) async {
    if (ref.read(isProProvider)) return;

    _releaseAd();
    _requestedWidth = width;
    final generation = ++_generation;

    // No request before the consent flow allows it.
    if (!await ref.read(adsServiceProvider).canLoadAds()) return;
    if (!mounted || generation != _generation) return;

    final size = AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(width);
    debugPrint('📺 Loading inline adaptive banner ($width px, $_unitId)');

    // A superseded or unmounted request was already disposed by _releaseAd,
    // so stale callbacks just return.
    bool isStale() => !mounted || generation != _generation;

    Future<void> onLoaded(Ad ad) async {
      final platformSize = ad is AdManagerBannerAd
          ? await ad.getPlatformAdSize()
          : await (ad as BannerAd).getPlatformAdSize();
      if (isStale()) return;
      if (platformSize == null) {
        debugPrint('❌ Banner: getPlatformAdSize() returned null');
        _pendingAd = null;
        ad.dispose();
        return;
      }
      setState(() {
        _ad = ad as AdWithView;
        _adSize = platformSize;
      });
    }

    void onFailed(Ad ad, LoadAdError error) {
      debugPrint('❌ Banner failed: ${error.code} - ${error.message}');
      if (isStale()) return;
      _pendingAd = null;
      ad.dispose();
      // Allow a single delayed retry; never hammer the ad server on no-fill.
      if (!_retried) {
        _retried = true;
        Future.delayed(_retryDelay, () {
          if (mounted && generation == _generation) {
            _requestedWidth = null;
            _loadAd(width);
          }
        });
      }
    }

    final AdWithView ad = useAdManager
        ? AdManagerBannerAd(
            adUnitId: _unitId,
            sizes: [size, AdSize.banner],
            request: const AdManagerAdRequest(),
            listener: AdManagerBannerAdListener(
              onAdLoaded: onLoaded,
              onAdFailedToLoad: onFailed,
            ),
          )
        : BannerAd(
            adUnitId: _unitId,
            size: size,
            request: const AdRequest(),
            listener: BannerAdListener(
              onAdLoaded: onLoaded,
              onAdFailedToLoad: onFailed,
            ),
          );
    // Track the in-flight ad so it is disposed if superseded or unmounted.
    _pendingAd = ad;
    ad.load();
  }

  void _releaseAd() {
    _generation++;
    final shown = _ad;
    final pending = _pendingAd;
    _ad = null;
    _adSize = null;
    _pendingAd = null;
    shown?.dispose();
    if (pending != null && !identical(pending, shown)) pending.dispose();
  }

  @override
  void dispose() {
    _releaseAd();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Release the banner as soon as the user becomes Pro.
    ref.listen<bool>(isProProvider, (_, isPro) {
      if (isPro && (_ad != null || _pendingAd != null)) {
        setState(_releaseAd);
      }
    });
    final isPro = ref.watch(isProProvider);
    final ad = _ad;
    final adSize = _adSize;
    if (isPro || ad == null || adSize == null) return const SizedBox.shrink();

    // Labelled and set apart from the content below: with only a small gap
    // above tappable cards, taps aimed at the first card landed on the ad.
    return Padding(
      padding: const EdgeInsets.only(bottom: _contentGap),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text(
              'Advertisement',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
          Align(
            child: SizedBox(
              width: MediaQuery.sizeOf(context).width - 2 * _insets,
              height: adSize.height.toDouble(),
              child: AdWidget(ad: ad),
            ),
          ),
        ],
      ),
    );
  }
}
