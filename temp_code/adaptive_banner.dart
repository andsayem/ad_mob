import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:easy_audience_network/easy_audience_network.dart' as meta;
import 'package:shared_preferences/shared_preferences.dart';
import '../providers.dart';
import '../../ads_config.dart';

/// Adaptive Banner Ad widget (used on the Dashboard).
///
/// AdMob path : loads a 250 px BannerAd via AdsService.
/// Meta path  : renders a Meta NativeAd in NATIVE_BANNER_AD mode (250 px height),
///              which is the closest Meta equivalent to a large adaptive banner.
class AdaptiveBanner extends ConsumerStatefulWidget {
  final String? overrideUnitId;
  const AdaptiveBanner({super.key, this.overrideUnitId});

  @override
  ConsumerState<AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends ConsumerState<AdaptiveBanner> {
  // AdMob state
  BannerAd? _bannerAd;
  bool _loaded = false;
  bool _loading = false;
  bool? _lastRemoved;
  Widget? _metaBannerAd;
  String? _metaPlacementId;
  bool _metaLoadFailed = false;

  @override
  void initState() {
    super.initState();
    if (useAdmob) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _createAndLoadAdmobBanner();
      });
    } else {
      _ensureMetaBannerAd();
    }
  }

  @override
  void didUpdateWidget(covariant AdaptiveBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!useAdmob && oldWidget.overrideUnitId != widget.overrideUnitId) {
      _ensureMetaBannerAd(forceRebuild: true);
    }
  }

  void _ensureMetaBannerAd({bool forceRebuild = false}) {
    final placementId = adsConfig.debug
        ? meta.NativeAd.testPlacementId
        : (widget.overrideUnitId ?? adsConfig.effectiveMetaBannerPlacementId);
    if (!forceRebuild && _metaBannerAd != null && _metaPlacementId == placementId) {
      return;
    }

    _metaPlacementId = placementId;
    _metaLoadFailed = false;
    _metaBannerAd = meta.BannerAd(
        placementId: placementId,
        bannerSize: meta.BannerSize.MEDIUM_RECTANGLE,
        listener: meta.BannerAdListener(
          onError: (code, message) {
            print('❌ Meta BannerAd error: $code - $message');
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

  Future<void> _createAndLoadAdmobBanner() async {
    if (_loading || _loaded) return;
    _loading = true;

    final prefs = await SharedPreferences.getInstance();
    final removedFlag =
        prefs.getBool('ads_removed') ?? ref.read(adsRemovedProvider);
    if (removedFlag == true) {
      _loading = false;
      return;
    }

    try {
      final ads = ref.read(adsServiceProvider);
      final width = MediaQuery.of(context).size.width.toInt() - 40;
      AdSize adSize;
      try {
        adSize = AdSize(width: width, height: 250);
      } catch (_) {
        adSize = AdSize.mediumRectangle;
      }

      final BannerAd created = ads.createBannerAd(
        size: adSize,
        overrideUnitId: widget.overrideUnitId,
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted) return;
            setState(() {
              _bannerAd = ad as BannerAd;
              _loaded = true;
            });
            _loading = false;
          },
          onAdFailedToLoad: (ad, err) {
            try {
              ad.dispose();
            } catch (_) {}
            if (!mounted) return;
            print(
              '❌ AdaptiveBanner failed: Code ${err.code} - ${err.message}',
            );
            setState(() {
              _loaded = false;
              _bannerAd = null;
            });
            _loading = false;
          },
        ),
      );
      await created.load();
    } catch (e) {
      print('❌ AdaptiveBanner error: $e');
      _bannerAd = null;
      _loaded = false;
      _loading = false;
    }
  }

  @override
  void dispose() {
    try {
      _bannerAd?.dispose();
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final removed = ref.watch(adsRemovedProvider);

    // ── Meta path ──────────────────────────────────────────────────────────
    if (!useAdmob) {
      if (removed || _metaLoadFailed) return const SizedBox.shrink();
      _ensureMetaBannerAd();
      return SizedBox(
        height: 250,
        child: _metaBannerAd!,
      );
    }

    // ── AdMob path ─────────────────────────────────────────────────────────
    if (_lastRemoved != removed) {
      _lastRemoved = removed;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (removed == true) {
          try {
            _bannerAd?.dispose();
          } catch (_) {}
          _bannerAd = null;
          if (mounted) {
            setState(() {
              _loaded = false;
              _loading = false;
            });
          }
        } else {
          if (_bannerAd == null && !_loading) {
            Future.microtask(() => _createAndLoadAdmobBanner());
          }
        }
      });
    }

    if (!_loaded || _bannerAd == null) return const SizedBox.shrink();
    return SizedBox(height: 250, child: AdWidget(ad: _bannerAd!));
  }
}
