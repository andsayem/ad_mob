import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'core/theme.dart';
import 'core/router.dart';
import 'features/auth/auth_provider.dart';
import 'ads/ad_service.dart';
import 'subscription/subscription_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MobileAds.instance.initialize();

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

    // Load app open ad for free users
    Future.microtask(() {
      final isPremium = ref.read(isPremiumProvider);
      if (!isPremium) {
        ref.read(adServiceProvider).loadAppOpenAd();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Netlify Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: router,
    );
  }
}
