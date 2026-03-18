import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/constants.dart';
import '../subscription/subscription_provider.dart';

class AdService {
  BannerAd? bannerAd;
  AppOpenAd? appOpenAd;
  bool _isBannerLoaded = false;
  bool _isAppOpenAdLoaded = false;

  bool get isBannerLoaded => _isBannerLoaded;
  bool get isAppOpenAdLoaded => _isAppOpenAdLoaded;

  void loadBannerAd({VoidCallback? onLoaded}) {
    bannerAd = BannerAd(
      adUnitId: AppConstants.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          _isBannerLoaded = true;
          onLoaded?.call();
        },
        onAdFailedToLoad: (ad, error) {
          _isBannerLoaded = false;
          ad.dispose();
          bannerAd = null;
        },
      ),
    )..load();
  }

  void loadAppOpenAd({VoidCallback? onLoaded}) {
    AppOpenAd.load(
      adUnitId: AppConstants.appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          appOpenAd = ad;
          _isAppOpenAdLoaded = true;
          onLoaded?.call();
        },
        onAdFailedToLoad: (error) {
          _isAppOpenAdLoaded = false;
        },
      ),
    );
  }

  void showAppOpenAd() {
    if (appOpenAd != null && _isAppOpenAdLoaded) {
      appOpenAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          ad.dispose();
          appOpenAd = null;
          _isAppOpenAdLoaded = false;
          loadAppOpenAd();
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          ad.dispose();
          appOpenAd = null;
          _isAppOpenAdLoaded = false;
          loadAppOpenAd();
        },
      );
      appOpenAd!.show();
    }
  }

  void dispose() {
    bannerAd?.dispose();
    appOpenAd?.dispose();
  }
}

final adServiceProvider = Provider<AdService>((ref) {
  final service = AdService();
  ref.onDispose(() => service.dispose());
  return service;
});

class BannerAdWidget extends ConsumerStatefulWidget {
  const BannerAdWidget({super.key});

  @override
  ConsumerState<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends ConsumerState<BannerAdWidget> {
  @override
  void initState() {
    super.initState();
    final isPremium = ref.read(isPremiumProvider);
    if (!isPremium) {
      ref.read(adServiceProvider).loadBannerAd(
            onLoaded: () => setState(() {}),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPremium = ref.watch(isPremiumProvider);
    final adService = ref.watch(adServiceProvider);

    if (isPremium || !adService.isBannerLoaded || adService.bannerAd == null) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: adService.bannerAd!.size.height.toDouble(),
      width: adService.bannerAd!.size.width.toDouble(),
      child: AdWidget(ad: adService.bannerAd!),
    );
  }
}
