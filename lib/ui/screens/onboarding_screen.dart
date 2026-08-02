import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../features/subscription/subscription_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static final List<OnboardingPage> _pages = [
    OnboardingPage(
      title: 'Manage Your Sites',
      description:
          'View and manage all your Netlify sites in one place. Monitor deployments, check status, and access site details.',
      icon: Icons.dashboard_rounded,
      illustration: 'assets/onboarding_sites.png',
    ),
    OnboardingPage(
      title: 'Track Deployments',
      description:
          'Get real-time updates on your deployments. See build logs, preview deployments, and track deployment history.',
      icon: Icons.rocket_launch_rounded,
      illustration: 'assets/onboarding_deploys.png',
    ),
    OnboardingPage(
      title: 'Environment Variables',
      description:
          'Manage environment variables and secrets across all your sites. Secure and organized.',
      icon: Icons.settings_applications_rounded,
      illustration: 'assets/onboarding_env.png',
    ),
    OnboardingPage(
      title: 'Webhooks & Forms',
      description:
          'Monitor form submissions and webhook events. Never miss important notifications from your sites.',
      icon: Icons.webhook_rounded,
      illustration: 'assets/onboarding_webhooks.png',
    ),
    OnboardingPage(
      title: 'Get Started',
      description:
          'Connect your Netlify account using a Personal Access Token to start managing your sites.',
      icon: Icons.key_rounded,
      illustration: 'assets/onboarding_auth.png',
      isLastPage: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Pre-load app-open ad during onboarding so it's ready when the user
    // completes onboarding. No arbitrary delay needed — _preloadAppOpenAd
    // awaits AdsService.initialized, which is why the ad previously only
    // loaded "sometimes" (it raced against ads.initialize() finishing).
    Future.microtask(_preloadAppOpenAd);
  }

  Future<void> _preloadAppOpenAd() async {
    debugPrint('Preloading app-open ad...');
    try {
      final container = ProviderScope.containerOf(context);
      final adsService = container.read(adsServiceProvider);

      // Wait until the Ads SDK is initialized. Without this, loadAppOpenAd
      // bails out early via its `!_initialized` guard whenever init hasn't
      // finished yet — the root cause of the intermittent loading.
      await adsService.initialized;

      final prefs = await container.read(sharedPreferencesProvider.future);
      final onboardingCompleted =
          prefs.getBool('onboarding_completed') ?? false;
      if (!onboardingCompleted) {
        // Read via the container (not `ref`) so this still works if the widget
        // is disposed while we were awaiting initialization above.
        final isPro = container.read(isProProvider);
        debugPrint('isPro: $isPro, adsService: $adsService');
        // Retry up to 3 times — ad loads can fail transiently (network blip,
        // momentary no-fill), so a single attempt is often not enough.
        await adsService.loadAppOpenAdWithRetry(
          adsShow: false,
          isPro: isPro,
          maxAttempts: 3,
        );
        debugPrint('App-open ad preload completed');
      }
    } catch (e) {
      debugPrint('Error preloading app-open ad: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  Future<void> _completeOnboarding() async {
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setBool('onboarding_completed', true);
    if (!mounted) return;

    // Show pre-loaded app-open ad before navigating to auth
    debugPrint('Showing pre-loaded app-open ad...');
    final adsService = ref.read(adsServiceProvider);
    final isPro = ref.read(isProProvider);
    debugPrint('isPro: $isPro');
    await adsService.showAppOpenAd(hasSubscription: isPro);
    debugPrint('App-open ad shown (or skipped)');

    if (mounted) {
      context.go('/auth');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.backgroundColor, AppTheme.surfaceColor],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Skip button
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextButton(
                    onPressed: _completeOnboarding,
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
              // PageView
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    return _OnboardingPageContent(page: _pages[index]);
                  },
                ),
              ),
              // Page indicators
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pages.length, (index) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentPage == index ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _currentPage == index
                          ? AppTheme.primaryColor
                          : Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 32),
              // Next/Get Started button
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 24,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _nextPage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 4,
                      shadowColor: AppTheme.primaryColor.withOpacity(0.4),
                    ),
                    child: Text(
                      _currentPage == _pages.length - 1
                          ? 'Get Started'
                          : 'Next',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingPage {
  final String title;
  final String description;
  final IconData icon;
  final String illustration;
  final bool isLastPage;

  const OnboardingPage({
    required this.title,
    required this.description,
    required this.icon,
    required this.illustration,
    this.isLastPage = false,
  });
}

class _OnboardingPageContent extends StatelessWidget {
  final OnboardingPage page;

  const _OnboardingPageContent({required this.page});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Illustration/Icon
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              gradient: AppTheme.headerGradient,
              borderRadius: BorderRadius.circular(40),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.3),
                  blurRadius: 30,
                  offset: const Offset(0, 15),
                ),
              ],
            ),
            child: Icon(page.icon, size: 72, color: Colors.white),
          ),
          const SizedBox(height: 48),
          // Title
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 16),
          // Description
          Text(
            page.description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withOpacity(0.7),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
