import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'analytics_service.dart';
import '../features/auth/auth_provider.dart';
import '../ui/screens/auth_screen.dart';
import '../ui/screens/sites_list_screen.dart';
import '../ui/screens/site_detail_screen.dart';
import '../ui/screens/more_apps_screen.dart';
import '../ui/screens/privacy_policy_screen.dart';
import '../ui/screens/settings_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/auth',
    observers: [AnalyticsRouteObserver()],
    redirect: (context, state) {
      final isAuth = authState.status == AuthStatus.authenticated;
      final isOnAuth = state.matchedLocation == '/auth';

      if (!isAuth && !isOnAuth) return '/auth';
      if (isAuth && isOnAuth) return '/sites';
      return null;
    },
    routes: [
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
          return SiteDetailScreen(siteId: siteId, siteName: siteName);
        },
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
