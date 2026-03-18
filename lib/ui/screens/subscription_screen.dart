import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../subscription/subscription_provider.dart';
import '../widgets/common_widgets.dart';

class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subState = ref.watch(subscriptionProvider);

    return Scaffold(
      appBar: const GradientAppBar(
        title: 'Upgrade to Pro',
        showBackButton: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Premium header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: AppTheme.premiumGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                children: [
                  Icon(Icons.workspace_premium, size: 48, color: Colors.white),
                  SizedBox(height: 12),
                  Text(
                    'Netlify Manager Pro',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Unlock the full power of Netlify management',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Feature comparison
            const Text(
              'What you get with Pro',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),

            _FeatureRow(
              icon: Icons.language,
              title: 'Unlimited Sites',
              freeValue: '2 sites',
              proValue: 'Unlimited',
            ),
            _FeatureRow(
              icon: Icons.rocket_launch,
              title: 'Trigger Deploy',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            _FeatureRow(
              icon: Icons.delete,
              title: 'Delete Deploy',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            _FeatureRow(
              icon: Icons.vpn_key,
              title: 'Environment Variables',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            _FeatureRow(
              icon: Icons.webhook,
              title: 'View Hooks',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            _FeatureRow(
              icon: Icons.code,
              title: 'View Snippets',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            _FeatureRow(
              icon: Icons.upload_file,
              title: 'Upload ZIP Deploy',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            _FeatureRow(
              icon: Icons.block,
              title: 'No Ads',
              freeValue: 'Ads shown',
              proValue: 'Ad-free',
            ),
            _FeatureRow(
              icon: Icons.poll,
              title: 'Deploy Polling',
              freeValue: 'No',
              proValue: 'Yes',
            ),
            const SizedBox(height: 24),

            // Pricing cards
            if (subState.isLoading)
              const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryColor),
              )
            else if (subState.products.isEmpty) ...[
              // Fallback pricing display
              _PricingCard(
                title: 'Monthly',
                price: '\$2.99/month',
                description: 'Billed monthly. Cancel anytime.',
                isHighlighted: false,
                onTap: () {},
              ),
              const SizedBox(height: 12),
              _PricingCard(
                title: 'Yearly',
                price: '\$24.99/year',
                description: 'Save 30%! Best value.',
                isHighlighted: true,
                onTap: () {},
              ),
            ] else
              ...subState.products.map((product) {
                final isYearly = product.id.contains('yearly');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _PricingCard(
                    title: isYearly ? 'Yearly' : 'Monthly',
                    price: product.price,
                    description: isYearly
                        ? 'Best Value! Save more with yearly.'
                        : 'Billed monthly. Cancel anytime.',
                    isHighlighted: isYearly,
                    onTap: () {
                      ref
                          .read(subscriptionProvider.notifier)
                          .purchaseProduct(product);
                    },
                  ),
                );
              }),

            // Error
            if (subState.error != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  color: AppTheme.warningColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  subState.error!,
                  style: const TextStyle(
                      color: AppTheme.warningColor, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),

            const SizedBox(height: 16),

            // Restore purchases
            TextButton(
              onPressed: () {
                ref.read(subscriptionProvider.notifier).restorePurchases();
              },
              child: const Text(
                'Restore Purchases',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            const SizedBox(height: 8),

            // Terms
            const Text(
              'Subscriptions auto-renew unless cancelled at least 24 hours before the end of the current period. '
              'Manage subscriptions in your Google Play account settings.',
              style: TextStyle(color: Colors.white24, fontSize: 11),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String freeValue;
  final String proValue;

  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.freeValue,
    required this.proValue,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryColor),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              title,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              freeValue,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              proValue,
              style: const TextStyle(
                color: AppTheme.primaryColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _PricingCard extends StatelessWidget {
  final String title;
  final String price;
  final String description;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _PricingCard({
    required this.title,
    required this.price,
    required this.description,
    required this.isHighlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: isHighlighted ? null : AppTheme.cardColor,
          gradient: isHighlighted ? AppTheme.premiumGradient : null,
          border: isHighlighted
              ? null
              : Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color:
                              isHighlighted ? Colors.white : Colors.white70,
                        ),
                      ),
                      if (isHighlighted) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Best Value',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      color: isHighlighted ? Colors.white70 : Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              price,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: isHighlighted ? Colors.white : AppTheme.primaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
