import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/auth_provider.dart';
import '../ui/screens/auth_screen.dart';
import '../ui/screens/sites_list_screen.dart';
import '../ui/screens/site_detail_screen.dart';
import '../ui/screens/subscription_screen.dart';
import '../ui/screens/privacy_policy_screen.dart';
import '../ui/screens/settings_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/auth',
    redirect: (context, state) {
      final isAuth = authState.status == AuthStatus.authenticated;
      final isOnAuth = state.matchedLocation == '/auth';

      if (!isAuth && !isOnAuth) return '/auth';
      if (isAuth && isOnAuth) return '/sites';
      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/sites',
        builder: (context, state) => const SitesListScreen(),
      ),
      GoRoute(
        path: '/sites/:siteId',
        builder: (context, state) {
          final siteId = state.pathParameters['siteId']!;
          final siteName = state.uri.queryParameters['name'] ?? 'Site Details';
          return SiteDetailScreen(siteId: siteId, siteName: siteName);
        },
      ),
      GoRoute(
        path: '/subscription',
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: '/privacy-policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});
