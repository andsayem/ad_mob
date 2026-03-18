class AppConstants {
  AppConstants._();

  // API
  static const String baseUrl = 'https://api.netlify.com/api/v1';
  static const String tokenKey = 'netlify_access_token';
  static const String premiumKey = 'is_premium_user';

  // Subscription Product IDs
  static const String monthlyProductId = 'netlify_manager_monthly';
  static const String yearlyProductId = 'netlify_manager_yearly';

  // Ads
  static const String bannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111'; // Test
  static const String appOpenAdUnitId = 'ca-app-pub-3940256099942544/9257395921'; // Test

  // Free tier limits
  static const int freeTierMaxSites = 2;

  // Rate limit
  static const int rateLimitWarningThreshold = 5;

  // Deploy polling
  static const Duration deployPollInterval = Duration(seconds: 5);
}
