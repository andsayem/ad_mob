import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../features/subscription/subscription_provider.dart';
import '../../features/subscription/subscription_service.dart';

/// Build with `--dart-define=FORCE_PRO=true` to unlock Pro actions when testing
/// against a real account without a purchase. Off in normal builds.
const bool _forcePro = bool.fromEnvironment('FORCE_PRO');

/// Shows a Pro subscription popup. Returns `true` if user is Pro (or just subscribed),
/// `false` if they dismissed / chose "Remind Me Later".
Future<bool> showProGate(BuildContext context, WidgetRef ref) async {
  final isPro = ref.read(isProProvider);
  if (isPro || _forcePro) return true;

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _ProGateSheet(),
  );

  return result == true;
}

class _ProGateSheet extends ConsumerStatefulWidget {
  const _ProGateSheet();

  @override
  ConsumerState<_ProGateSheet> createState() => _ProGateSheetState();
}

class _ProGateSheetState extends ConsumerState<_ProGateSheet> {
  bool _purchasing = false;

  @override
  Widget build(BuildContext context) {
    final subService = ref.read(subscriptionServiceProvider);
    final products = [...subService.products]..sort(
      (a, b) => _productOrder(a.id).compareTo(_productOrder(b.id)),
    );

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 24),

          // Crown icon
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: AppTheme.premiumGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.workspace_premium,
              size: 40,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'Upgrade to Pro',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Unlock powerful features',
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 24),

          // Feature list
          const _FeatureRow(Icons.block, 'Ad-free experience'),
          const _FeatureRow(
            Icons.rocket_launch,
            'Trigger, publish & roll back deploys',
          ),
          const _FeatureRow(Icons.vpn_key, 'Manage environment variables'),
          const _FeatureRow(Icons.webhook, 'Build hooks & notifications'),
          const _FeatureRow(Icons.dynamic_form, 'Form submissions & snippets'),
          const SizedBox(height: 24),

          // Subscription buttons
          if (products.isNotEmpty) ...[
            for (final product in products)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _purchasing ? null : () => _purchase(product.id),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          product.id == SubscriptionService.lifetimeId ||
                              product.id == SubscriptionService.yearlyId
                          ? const Color(0xFFFFD700)
                          : AppTheme.primaryColor,
                      foregroundColor:
                          product.id == SubscriptionService.lifetimeId ||
                              product.id == SubscriptionService.yearlyId
                          ? Colors.black
                          : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _purchasing
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            product.id == SubscriptionService.lifetimeId
                                ? '${product.title} — ${product.price} (Lifetime)'
                                : '${product.title} — ${product.price}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ),
              ),
          ] else ...[
            // Fallback when products haven't loaded (e.g. emulator)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _purchasing
                    ? null
                    : () => _purchase(SubscriptionService.monthlyId),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _purchasing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Subscribe Monthly',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _purchasing
                    ? null
                    : () => _purchase(SubscriptionService.yearlyId),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD700),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _purchasing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Subscribe Yearly',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _purchasing
                    ? null
                    : () => _purchase(SubscriptionService.lifetimeId),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD700),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _purchasing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Buy Lifetime',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Remind me later
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Remind Me Later',
              style: TextStyle(color: Colors.white38, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _purchase(String productId) async {
    setState(() => _purchasing = true);
    try {
      final subService = ref.read(subscriptionServiceProvider);
      await subService.buySubscription(productId);

      // Listen for isPro change
      subService.isPro.addListener(_onProChanged);
    } catch (_) {
      setState(() => _purchasing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Purchase failed. Please try again.')),
        );
      }
    }
  }

  int _productOrder(String id) {
    if (id == SubscriptionService.monthlyId) return 0;
    if (id == SubscriptionService.yearlyId) return 1;
    if (id == SubscriptionService.lifetimeId) return 2;
    return 3;
  }

  void _onProChanged() {
    final subService = ref.read(subscriptionServiceProvider);
    if (subService.isPro.value) {
      ref.read(isProProvider.notifier).state = true;
      subService.isPro.removeListener(_onProChanged);
      if (mounted) Navigator.pop(context, true);
    } else {
      setState(() => _purchasing = false);
    }
  }

  @override
  void dispose() {
    try {
      ref.read(subscriptionServiceProvider).isPro.removeListener(_onProChanged);
    } catch (_) {}
    super.dispose();
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFFFFD700)),
          const SizedBox(width: 12),
          Text(
            text,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
