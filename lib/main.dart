import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:netlify_manager/ads_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upgrader/upgrader.dart';
import 'firebase_options.dart';
import 'core/theme.dart';
import 'core/router.dart';
import 'core/providers.dart';
import 'core/ads/ads.dart';
import 'core/home_widget_bridge.dart';
import 'features/auth/auth_provider.dart';
import 'features/subscription/subscription_provider.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Initialize in main()');
});

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize SharedPreferences
  final prefs = await SharedPreferences.getInstance();
  // await prefs.setBool('onboarding_completed', false);
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const NetlifyManagerApp(),
    ),
  );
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
    if (AdsConfig.isGoogleAds) {
      MobileAds.instance.initialize();
    }
    // Check authentication status
    Future.microtask(() {
      ref.read(authProvider.notifier).checkAuth();
    });

    // Home-screen widget taps open their site once signed in.
    HomeWidgetBridge.onOpenSite((id, name) {
      _pendingWidgetSite = (id: id, name: name);
      _openPendingWidgetSite();
    });
    ref.listenManual<AuthState>(authProvider, (_, next) {
      if (next.status == AuthStatus.authenticated) _openPendingWidgetSite();
    });
    Future.microtask(() async {
      final site = await HomeWidgetBridge.takeLaunchSite();
      if (site == null) return;
      _pendingWidgetSite = site;
      _openPendingWidgetSite();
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

      // 3. Preload app open ad for first resume (non-Pro only)
      final isPro = ref.read(isProProvider);
      if (!isPro) {
        unawaited(ads.loadAppOpenAdWithRetry(isPro: isPro));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  ({String id, String name})? _pendingWidgetSite;

  void _openPendingWidgetSite() {
    final site = _pendingWidgetSite;
    if (site == null) return;
    if (ref.read(authProvider).status != AuthStatus.authenticated) return;
    _pendingWidgetSite = null;
    // After the frame, so the auth redirect has settled on /sites first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = ref.read(routerProvider);
      router.go('/sites');
      router.push(
        '/sites/${Uri.encodeComponent(site.id)}'
        '?name=${Uri.encodeQueryComponent(site.name)}',
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// When the app last moved to the background. Used to show app-open ads on
  /// resume only — never in response to an in-app tap (which causes accidental
  /// clicks and an inflated CTR that Google flags as invalid traffic).
  DateTime? _appBackgroundedAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Record the start of backgrounding (don't overwrite on later states).
      if (_appBackgroundedAt == null) {
        _appBackgroundedAt = DateTime.now();
        // Bring home-screen widgets up to date with what was just done here.
        HomeWidgetBridge.refresh();
      }
    } else if (state == AppLifecycleState.resumed) {
      final backgroundedAt = _appBackgroundedAt;
      _appBackgroundedAt = null;
      if (backgroundedAt == null) return;

      final away = DateTime.now().difference(backgroundedAt);
      final ads = ref.read(adsServiceProvider);
      final isPro = ref.read(isProProvider);
      debugPrint('🔄 App resumed after $away backgrounded');

      if (ads.canShowAppOpenOnResume(isPro: isPro, backgroundedFor: away)) {
        // Give the current screen a moment to settle, then run the countdown
        // and show the app-open ad. Any failure path degrades gracefully.
        unawaited(
          Future.delayed(AdPolicy.resumeSettleDelay).then((_) {
            if (!mounted) return;
            // This State's own context sits ABOVE MaterialApp.router and
            // therefore has no Navigator ancestor — pushing the countdown
            // from it throws. Use the router's root navigator context.
            final navigatorContext = ref
                .read(navigatorKeyProvider)
                .currentContext;
            if (navigatorContext == null || !navigatorContext.mounted) return;
            ads.showAppOpenAd(
              context: navigatorContext,
              isPro: isPro,
              cancelOnInteraction: true,
            );
          }),
        );
      }
      // Always make sure an ad is loaded/loading for the NEXT resume —
      // regardless of whether one was shown now. Previously the reload only
      // ran inside the gate above, so once the cache went empty the gate
      // could never pass again and no ad ever showed.
      ads.loadAppOpenAdWithRetry(isPro: isPro);
    } else if (state == AppLifecycleState.detached) {
      // App is being terminated; invalidate cached app-open so a stale native
      // object isn't shown on next cold start.
      ref.read(adsServiceProvider).handleAppDetached();
    }
  }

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
          return UpgradeAlert(child: child ?? const SizedBox.shrink());
        },
      ),
    );
  }
}
