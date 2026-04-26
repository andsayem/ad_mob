import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../features/subscription/subscription_provider.dart';
import '../providers.dart';

/// Adaptive Banner Ad widget.
/// Automatically computes optimal size based on device width.
/// Fixed height of 250 for consistent layout.
class AdaptiveBanner extends ConsumerStatefulWidget {
  final String? overrideUnitId;
  const AdaptiveBanner({super.key, this.overrideUnitId});

  @override
  ConsumerState<AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends ConsumerState<AdaptiveBanner> {
  BannerAd? _bannerAd;
  bool _loaded = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _createAndLoad();
    });
  }

  Future<void> _createAndLoad() async {
    if (_loading || _loaded) return;
    // Don't load ads for Pro users
    if (ref.read(isProProvider)) return;
    _loading = true;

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
            debugPrint('$ad loaded: ${ad.responseInfo?.mediationAdapterClassName}');
            print('Ad response info: ${ad.responseInfo}');
            if (!mounted) return;
            setState(() {
              _bannerAd = ad as BannerAd;
              _loaded = true;
            });
            _loading = false;
          },
          onAdFailedToLoad: (ad, err) {
            try { ad.dispose(); } catch (_) {}
            if (!mounted) return;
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
      _bannerAd = null;
      _loaded = false;
      _loading = false;
    }
  }

  @override
  void dispose() {
    try { _bannerAd?.dispose(); } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPro = ref.watch(isProProvider);
    if (isPro || !_loaded || _bannerAd == null) return const SizedBox.shrink();
    return SizedBox(height: 250, child: AdWidget(ad: _bannerAd!));
  }
}
