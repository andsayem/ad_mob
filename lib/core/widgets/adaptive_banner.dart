import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:easy_audience_network/easy_audience_network.dart' as meta;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../features/subscription/subscription_provider.dart';
import '../../ads_config.dart';

/// Inline adaptive banner following Google's official implementation.
/// https://developers.google.com/ad-manager/mobile-ads-sdk/flutter/banner/inline-adaptive
class AdaptiveBanner extends ConsumerStatefulWidget {
  final String? overrideUnitId;
  const AdaptiveBanner({super.key, this.overrideUnitId});

  @override
  ConsumerState<AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends ConsumerState<AdaptiveBanner> {
  static const double _insets = 16.0;

  // AdMob / Ad Manager state
  AdWithView? _inlineAdaptiveAd;
  bool _isLoaded = false;
  AdSize? _adSize;
  late Orientation _currentOrientation;

  // Meta state
  Widget? _metaBannerAd;
  String? _metaPlacementId;
  bool _metaLoadFailed = false;

  double get _adWidth => MediaQuery.of(context).size.width - (2 * _insets);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _currentOrientation = MediaQuery.of(context).orientation;
    if (useAdmob || useAdManager) {
      _loadAd();
    } else {
      _ensureMetaBannerAd();
    }
  }

  @override
  void didUpdateWidget(covariant AdaptiveBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!useAdmob &&
        !useAdManager &&
        oldWidget.overrideUnitId != widget.overrideUnitId) {
      _ensureMetaBannerAd(forceRebuild: true);
    }
  }

  void _ensureMetaBannerAd({bool forceRebuild = false}) {
    final placementId = adsConfig.debug
        ? meta.BannerAd.testPlacementId
        : (widget.overrideUnitId ?? adsConfig.effectiveMetaBannerPlacementId);

    if (!forceRebuild &&
        _metaBannerAd != null &&
        _metaPlacementId == placementId) {
      return;
    }

    _metaPlacementId = placementId;
    _metaLoadFailed = false;
    _metaBannerAd = meta.BannerAd(
      placementId: placementId,
      bannerSize: meta.BannerSize.MEDIUM_RECTANGLE,
      listener: meta.BannerAdListener(
        onError: (code, message) {
          debugPrint('❌ Meta BannerAd error: $code - $message');
          if (!mounted) return;
          setState(() {
            _metaLoadFailed = true;
          });
        },
        onLoaded: () {
          if (!mounted) return;
          setState(() {
            _metaLoadFailed = false;
          });
        },
        onClicked: () {},
        onLoggingImpression: () {},
      ),
    );
  }

  void _loadAd() async {
    // Don't load ads for Pro users
    if (ref.read(isProProvider)) return;

    await _inlineAdaptiveAd?.dispose();
    setState(() {
      _inlineAdaptiveAd = null;
      _isLoaded = false;
    });

    // Get inline adaptive size for current orientation
    AdSize size = AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(
      _adWidth.truncate(),
    );

    debugPrint(
      '📺 Loading inline adaptive banner (useAdManager=$useAdManager):',
    );
    debugPrint('  - Width: ${_adWidth.truncate()}');
    debugPrint('  - Orientation: $_currentOrientation');
    debugPrint(
      '  - Unit ID: ${widget.overrideUnitId ?? adsConfig.effectiveBannerAdUnitId}',
    );

    if (useAdManager) {
      _inlineAdaptiveAd = AdManagerBannerAd(
        adUnitId: widget.overrideUnitId ?? adsConfig.effectiveBannerAdUnitId,
        sizes: [size, AdSize.banner, AdSize.fluid],
        request: const AdManagerAdRequest(),
        listener: AdManagerBannerAdListener(
          onAdLoaded: (Ad ad) async {
            debugPrint('✅ Ad Manager Inline adaptive banner loaded');
            AdManagerBannerAd bannerAd = (ad as AdManagerBannerAd);
            final AdSize? platformAdSize = await bannerAd.getPlatformAdSize();

            if (platformAdSize == null) {
              debugPrint('❌ Error: getPlatformAdSize() returned null');
              ad.dispose();
              return;
            }

            debugPrint(
              '  - Platform size: ${platformAdSize.width}x${platformAdSize.height}',
            );

            if (!mounted) return;
            setState(() {
              _inlineAdaptiveAd = bannerAd;
              _isLoaded = true;
              _adSize = platformAdSize;
            });
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            debugPrint(
              '❌ Ad Manager Inline adaptive banner failed: ${error.code} - ${error.message}',
            );
            ad.dispose();
          },
        ),
      );
    } else {
      _inlineAdaptiveAd = BannerAd(
        adUnitId: widget.overrideUnitId ?? adsConfig.effectiveBannerAdUnitId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (Ad ad) async {

            debugPrint('✅ Ad Manager Inline adaptive banner loaded');
            BannerAd bannerAd = (ad as BannerAd);
            final AdSize? platformAdSize = await bannerAd.getPlatformAdSize();

            if (platformAdSize == null) {
              debugPrint('❌ Error: getPlatformAdSize() returned null');
              ad.dispose();
              return;
            }

            debugPrint(
              '  - Platform size: ${platformAdSize.width}x${platformAdSize.height}',
            );

            if (!mounted) return;
            setState(() {
              _inlineAdaptiveAd = bannerAd;
              _isLoaded = true;
              _adSize = platformAdSize;
            });


            // debugPrint('✅ AdMob Inline adaptive banner loaded');
            // if (!mounted) return;
            // setState(() {
            //   _inlineAdaptiveAd = ad as BannerAd;
            //   _isLoaded = true;
            //   _adSize = size;
            // });
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            debugPrint(
              '❌ AdMob Inline adaptive banner failed: ${error.code} - ${error.message}',
            );
            ad.dispose();
          },
        ),
      );
    }
    await _inlineAdaptiveAd!.load();
  }

  @override
  void dispose() {
    _inlineAdaptiveAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(isProProvider);

    // For non-AdMob/AdManager providers (Meta)
    if (!useAdmob && !useAdManager) {
      if (isPro || _metaLoadFailed) return const SizedBox.shrink();
      _ensureMetaBannerAd();
      return SizedBox(
        height: 250,
        child: _metaBannerAd ?? const SizedBox.shrink(),
      );
    }

    // For AdMob/AdManager: handle orientation changes and display ad
    return OrientationBuilder(
      builder: (context, orientation) {
        if (_currentOrientation == orientation &&
            _inlineAdaptiveAd != null &&
            _isLoaded &&
            _adSize != null &&
            !isPro) {
          return Align(
            child: Container(
              width: _adWidth,
              height: _adSize!.height.toDouble(),
              child: AdWidget(ad: _inlineAdaptiveAd!),
            ),
          );
        }

        // Reload ad if orientation changes
        if (_currentOrientation != orientation) {
          _currentOrientation = orientation;
          _loadAd();
        }

        return const SizedBox.shrink();
      },
    );
  }
}
