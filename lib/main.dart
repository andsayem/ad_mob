import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:upgrader/upgrader.dart';
import 'core/theme.dart';
import 'core/router.dart';
import 'core/providers.dart';
import 'features/auth/auth_provider.dart';
import 'features/subscription/subscription_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
        ads.loadAppOpenAd(adsShow: true);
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
      builder: (context, child) {
        return UpgradeAlert(
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
