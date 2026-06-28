import 'package:easy_audience_network/easy_audience_network.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:netlify_manager/ads_config.dart';
import 'package:upgrader/upgrader.dart';
import 'firebase_options.dart';
import 'core/theme.dart';
import 'core/router.dart';
import 'core/providers.dart';
import 'features/auth/auth_provider.dart';
import 'features/subscription/subscription_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const ProviderScope(child: NetlifyManagerApp()));
}

class NetlifyManagerApp extends ConsumerStatefulWidget {
  const NetlifyManagerApp({super.key});

  @override
  ConsumerState<NetlifyManagerApp> createState() => _NetlifyManagerAppState();
}

class _NetlifyManagerAppState extends ConsumerState<NetlifyManagerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (useAdmob || useAdManager) {
      MobileAds.instance.initialize();
    } else {
      // For Meta, initialization is handled inside AdsService and the ad widgets (no need to change anything here for testing).
      EasyAudienceNetwork.init(
        testingId: "130bdcb7-6d0f-40b0-9d27-b066bc3041c2",
        testMode: adsConfig.debug,
      );
    }
    // Check authentication status
    Future.microtask(() {
      ref.read(authProvider.notifier).checkAuth();
    });

    // Initialize subscription first, then ads — so isPro is known before loading app open ad
    Future.microtask(() async {
      // 1. Init subscription and sync isPro
      final subService = ref.read(subscriptionServiceProvider);
      await subService.initialize();
      subService.isPro.addListener(() {
        ref.read(isProProvider.notifier).state = subService.isPro.value;
      });
      ref.read(isProProvider.notifier).state = subService.isPro.value;

      // 2. Init ads — skip app open ad entirely if user is Pro
      final ads = ref.read(adsServiceProvider);
      await ads.initialize();

      if (!subService.isPro.value) {
        ads.loadAppOpenAd(adsShow: true, isPro: false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // @override
  // void didChangeAppLifecycleState(AppLifecycleState state) {
  //   if (state == AppLifecycleState.resumed) {
  //     final isPro = ref.read(isProProvider);
  //     if (!isPro) {
  //       ref.read(adsServiceProvider).showAppOpenAd();
  //     }
  //   }
  // }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Netlify Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: router,
      builder: EasyLoading.init(
        builder: (context, child) {
          return UpgradeAlert(
            upgrader: Upgrader(minAppVersion: '3.2.0'),
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
    );
  }
}
