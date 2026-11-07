import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upgrader/upgrader.dart';
import 'firebase_options.dart';
import 'core/theme.dart';
import 'core/router.dart';
import 'core/providers.dart';
import 'core/ads/ads.dart';
import 'core/home_widget_bridge.dart';
import 'features/auth/auth_provider.dart';
import 'features/notifications/notification_actions.dart';
import 'features/notifications/notification_bridge.dart';
import 'features/notifications/notification_models.dart';
import 'features/notifications/notifications_provider.dart';
import 'features/subscription/subscription_provider.dart';

/// Debug builds only: `--dart-define=SCREENSHOT_MODE=true` treats the user as
/// Pro so App Store screenshots show no test ads.
const bool _screenshotMode =
    kDebugMode && bool.fromEnvironment('SCREENSHOT_MODE');

final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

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
    // Check authentication status
    Future.microtask(() {
      ref.read(authProvider.notifier).checkAuth();
    });

    // Home-screen widget taps open their site once signed in.
    HomeWidgetBridge.onOpenSite((id, name) {
      _openedForTarget = true;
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

    // Notifications: tapping one opens its target or runs its action.
    ref.read(notificationPrefsProvider);
    final inbox = ref.read(notificationInboxProvider.notifier);
    NotificationBridge.setHandlers(
      onInboxChanged: inbox.refresh,
      onOpen: (open) {
        _openedForTarget = true;
        _pendingNotification = open;
        _handlePendingNotification();
      },
    );
    ref.listenManual<AuthState>(authProvider, (_, next) {
      if (next.status == AuthStatus.authenticated) {
        _handlePendingNotification();
        inbox.refresh();
        _startForegroundChecks();
      } else {
        _foregroundChecks?.cancel();
      }
    });
    Future.microtask(() async {
      final open = await NotificationBridge.takeLaunchOpen();
      if (open == null) return;
      _pendingNotification = open;
      _handlePendingNotification();
    });

    // Initialize subscription first, then ads — so isPro is known before loading app open ad
    Future.microtask(() async {
      // 1. Init subscription and sync isPro
      final subService = ref.read(subscriptionServiceProvider);
      await subService.initialize();
      subService.isPro.addListener(() {
        ref.read(isProProvider.notifier).state =
          subService.isPro.value || _screenshotMode;
      });
      ref.read(isProProvider.notifier).state =
          subService.isPro.value || _screenshotMode;

      // 2. Init ads — asks for consent first (UMP) where the law requires it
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
    _foregroundChecks?.cancel();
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

  NotificationOpen? _pendingNotification;
  Timer? _foregroundChecks;

  /// Set when a notification or widget tap brought the app forward, so that
  /// resume doesn't put an app-open ad in front of what was just tapped.
  bool _openedForTarget = false;

  /// Runs a tapped notification once signed in. Actions run over the current
  /// screen; a plain tap goes to where the notification points.
  void _handlePendingNotification() {
    final open = _pendingNotification;
    if (open == null) return;
    if (ref.read(authProvider).status != AuthStatus.authenticated) return;
    _pendingNotification = null;
    // After the frame, so the auth redirect has settled on /sites first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = ref.read(routerProvider);
      final item = open.item;
      final action = open.action;
      final context = ref.read(navigatorKeyProvider).currentContext;
      if (item != null && action != null && context != null) {
        performNotificationAction(context, ref, item, action);
        return;
      }
      if (item != null) {
        ref.read(notificationInboxProvider.notifier).markRead(item.id);
      }
      final location = item == null ? null : notificationLocation(item);
      router.push(location ?? '/notifications');
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// While the app is open, the list stays current without any system alerts.
  void _startForegroundChecks() {
    _foregroundChecks?.cancel();
    _checkForNotifications();
    _foregroundChecks = Timer.periodic(
      NotificationPolicy.foregroundCheck,
      (_) => _checkForNotifications(),
    );
  }

  /// A failure is worth a brief mention; anything else just updates the badge.
  Future<void> _checkForNotifications() async {
    final fresh = await ref
        .read(notificationInboxProvider.notifier)
        .check(ifStale: true);
    final failed = fresh
        .where((item) => item.kind == NotificationType.deployFailed)
        .toList();
    if (failed.isEmpty || !mounted) return;
    rootMessengerKey.currentState?.showSnackBar(
      SnackBar(
        // A snackbar with an action otherwise stays until it is dismissed.
        persist: false,
        duration: const Duration(seconds: 5),
        content: Text(
          failed.length == 1
              ? failed.first.title
              : '${failed.length} deploys failed',
        ),
        action: SnackBarAction(
          label: 'View',
          textColor: AppTheme.accentColor,
          onPressed: () => ref.read(routerProvider).push('/notifications'),
        ),
      ),
    );
  }

  /// When the app last moved to the background. Used to show app-open ads on
  /// resume only — never in response to an in-app tap (which causes accidental
  /// clicks and an inflated CTR that Google flags as invalid traffic).
  DateTime? _appBackgroundedAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _foregroundChecks?.cancel();
      // Record the start of backgrounding (don't overwrite on later states).
      if (_appBackgroundedAt == null) {
        _appBackgroundedAt = DateTime.now();
        // Bring home-screen widgets up to date with what was just done here.
        HomeWidgetBridge.refresh();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (ref.read(authProvider).status == AuthStatus.authenticated) {
        _startForegroundChecks();
      }
      final backgroundedAt = _appBackgroundedAt;
      _appBackgroundedAt = null;
      if (backgroundedAt == null) {
        _openedForTarget = false;
        return;
      }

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
            // The user came back to look at something specific.
            if (_openedForTarget) {
              _openedForTarget = false;
              return;
            }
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
      scaffoldMessengerKey: rootMessengerKey,
      builder: EasyLoading.init(
        builder: (context, child) {
          return UpgradeAlert(child: child ?? const SizedBox.shrink());
        },
      ),
    );
  }
}
