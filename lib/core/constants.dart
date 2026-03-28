class AppConstants {
  AppConstants._();

  // API
  static const String baseUrl = 'https://api.netlify.com/api/v1';
  static const String tokenKey = 'netlify_access_token';

  // Rate limit
  static const int rateLimitWarningThreshold = 5;

  // Deploy polling
  static const Duration deployPollInterval = Duration(seconds: 5);
}
