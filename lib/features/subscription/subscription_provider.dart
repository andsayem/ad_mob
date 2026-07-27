import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/legacy.dart';
import 'subscription_service.dart';

/// Singleton subscription service provider.
final subscriptionServiceProvider = Provider<SubscriptionService>((ref) {
  final service = SubscriptionService();
  ref.onDispose(() => service.dispose());
  return service;
});

/// Whether the user has an active Pro subscription.
final isProProvider = StateProvider<bool>((ref) => false);
