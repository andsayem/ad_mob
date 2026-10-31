import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'analytics_service.dart';
import '../features/auth/auth_provider.dart';
import '../features/subscription/subscription_provider.dart';
import '../ui/screens/auth_screen.dart';
import '../ui/screens/sites_list_screen.dart';
import '../ui/screens/site_detail_screen.dart';
import '../ui/screens/more_apps_screen.dart';
import '../ui/screens/notification_settings_screen.dart';
import '../ui/screens/notifications_screen.dart';
import '../ui/screens/privacy_policy_screen.dart';
import '../ui/screens/settings_screen.dart';
import '../ui/screens/onboarding_screen.dart';
import 'providers.dart';
import 'ads/ads.dart';

// A ChangeNotifier that listens to the auth state stream and notifies GoRouter to refresh
class _GoRouterRefreshNotifier extends ChangeNotifier {
  _GoRouterRefreshNotifier(Stream<AuthState> stream) {
    stream.listen((_) => notifyListeners());
  }
}

/// Shared key for the root navigator. Lets code outside the widget tree
/// (e.g. app lifecycle handlers in `main.dart`) obtain a context that sits
/// *under* the Navigator — required to push full-screen overlays like the
/// ad countdown.
final navigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = ref.read(authProvider.notifier);
  final adsService = ref.read(adsServiceProvider);

  return GoRouter(
    navigatorKey: ref.read(navigatorKeyProvider),
    initialLocation: '/onboarding',
    refreshListenable: _GoRouterRefreshNotifier(authNotifier.stream),
    observers: [
      AnalyticsRouteObserver(),
      InterstitialRouteObserver(
        adsService: adsService,
        isPro: () => ref.read(isProProvider),
      ),
    ],
    redirect: (context, state) async {
      // Use ProviderScope.containerOf(context) to read providers from the widget tree
      final container = ProviderScope.containerOf(context);
      final prefs = await container.read(sharedPreferencesProvider.future);
      final onboardingCompleted =
          prefs.getBool('onboarding_completed') ?? false;
      final authState = container.read(authProvider);
      final isAuth = authState.status == AuthStatus.authenticated;
      final isOnAuth = state.matchedLocation == '/auth';
      final isOnOnboarding = state.matchedLocation == '/onboarding';

      // First: if onboarding not completed, force to onboarding (unless already there)
      if (!onboardingCompleted && !isOnOnboarding) return '/onboarding';

      // Second: if onboarding completed but auth status is still loading, don't redirect
      if (authState.status == AuthStatus.loading) return null;

      // Third: if onboarding completed but not authenticated, force to auth (unless already there)
      if (onboardingCompleted && !isAuth && !isOnAuth) return '/auth';

      // Fourth: if authenticated and on auth or onboarding, go to sites
      if (isAuth && (isOnAuth || isOnOnboarding)) return '/sites';

      return null;
    },
    routes: [
      GoRoute(
        name: 'onboarding',
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        name: 'auth',
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        name: 'sites_list',
        path: '/sites',
        builder: (context, state) => const SitesListScreen(),
      ),
      GoRoute(
        name: 'site_detail',
        path: '/sites/:siteId',
        builder: (context, state) {
          final siteId = state.pathParameters['siteId']!;
          final siteName = state.uri.queryParameters['name'] ?? 'Site Details';
          return SiteDetailScreen(
            siteId: siteId,
            siteName: siteName,
            openDeploys: state.uri.queryParameters['tab'] == 'deploys',
            openForms: state.uri.queryParameters['section'] == 'forms',
          );
        },
      ),
      GoRoute(
        name: 'notifications',
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        name: 'notification_settings',
        path: '/notifications/settings',
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        name: 'privacy_policy',
        path: '/privacy-policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
      GoRoute(
        name: 'more_apps',
        path: '/more-apps',
        builder: (context, state) => const MoreAppsScreen(),
      ),
      GoRoute(
        name: 'settings',
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});
