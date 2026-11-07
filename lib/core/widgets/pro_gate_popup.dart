import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:intl/intl.dart';
import '../../core/theme.dart';
import '../../features/subscription/subscription_provider.dart';
import '../../features/subscription/subscription_service.dart';
import '../../features/rewards/pro_feature.dart';
import '../../features/rewards/reward_unlock_button.dart';
import '../../features/rewards/reward_unlocks.dart';

/// Build with `--dart-define=FORCE_PRO=true` to unlock Pro actions when testing
/// against a real account without a purchase. Off in normal builds.
const bool forcePro = bool.fromEnvironment('FORCE_PRO');

const _gold = Color(0xFFFFD700);

/// Shows a Pro subscription popup. Returns `true` if user is Pro (or just
/// subscribed), or [feature] is unlocked by a rewarded ad (already, or from
/// the sheet); `false` if they dismissed / chose "Remind Me Later".
Future<bool> showProGate(
  BuildContext context,
  WidgetRef ref, {
  ProFeature? feature,
}) async {
  final isPro = ref.read(isProProvider);
  if (isPro || forcePro) return true;
  if (feature != null && ref.read(rewardUnlocksProvider).isUnlocked(feature)) {
    return true;
  }

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ProGateSheet(feature: feature),
  );

  return result == true;
}

bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Apple's standard licence agreement, used as the app's Terms of Use.
const String _termsUrl =
    'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';

class _ProGateSheet extends ConsumerStatefulWidget {
  const _ProGateSheet({this.feature});

  /// The feature the user tried to use; enables the rewarded-ad unlock.
  final ProFeature? feature;

  @override
  ConsumerState<_ProGateSheet> createState() => _ProGateSheetState();
}

class _ProGateSheetState extends ConsumerState<_ProGateSheet> {
  late final SubscriptionService _subService = ref.read(
    subscriptionServiceProvider,
  );
  bool _purchasing = false;
  String? _purchaseError;
  String _selectedPlanId = SubscriptionService.yearlyId;

  @override
  void initState() {
    super.initState();
    // Prices may have failed to load at launch, e.g. when offline.
    if (_subService.products.isEmpty) {
      _subService.loadProducts().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plans = _Plan.fromProducts(_subService.products);
    final selected = plans.firstWhere(
      (plan) => plan.id == _selectedPlanId,
      orElse: () => plans.first,
    );

    final feature = widget.feature;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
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
          const _FeatureRow(
            Icons.notifications_active,
            'Faster alerts, digests & quiet hours',
          ),
          const _FeatureRow(Icons.dynamic_form, 'Form submissions & snippets'),
          const SizedBox(height: 24),

          // Rewarded unlock for just the feature the user tried to use
          if (feature != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.accentColor.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(feature.icon, size: 20, color: AppTheme.accentColor),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Just need ${feature.label.toLowerCase()}?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Watch a short ad to unlock it free for '
                    '${RewardPolicy.unlockDuration.inMinutes} minutes.',
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  RewardUnlockButton(
                    feature: feature,
                    onUnlocked: () {
                      if (mounted) Navigator.pop(context, true);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'or go Pro for everything',
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
            const SizedBox(height: 12),
          ],

          // Plan picker
          for (final plan in plans)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PlanCard(
                plan: plan,
                selected: plan.id == selected.id,
                onTap: _purchasing
                    ? null
                    : () => setState(() {
                        _selectedPlanId = plan.id;
                        _purchaseError = null;
                      }),
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _purchasing ? null : () => _purchase(selected.id),
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: Colors.black,
                disabledBackgroundColor: _gold.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _purchasing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.black,
                      ),
                    )
                  : Text(
                      selected.price == null
                          ? 'Get ${selected.name}'
                          : 'Get ${selected.name} · ${selected.price}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _purchaseError ??
                (selected.isSubscription
                    ? (_isIOS
                          ? 'Payment is charged to your Apple ID at confirmation. '
                                'The subscription renews automatically at the same '
                                'price unless cancelled at least 24 hours before the '
                                'end of the current period. Manage or cancel in '
                                'your App Store account settings.'
                          : 'Renews automatically until you cancel in Google Play.')
                    : 'One payment. No subscription.'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _purchaseError != null
                  ? AppTheme.errorColor
                  : Colors.white38,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          // Required on the paywall by App Store guideline 3.1.2.
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: () => launchUrl(
                  Uri.parse(_termsUrl),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text(
                  'Terms of Use',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/privacy-policy'),
                child: const Text(
                  'Privacy Policy',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
              TextButton(
                onPressed: _purchasing ? null : _restore,
                child: const Text(
                  'Restore Purchases',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),
            ],
          ),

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
      ),
    );
  }

  Future<void> _purchase(String productId) async {
    setState(() {
      _purchasing = true;
      _purchaseError = null;
    });
    _subService.isPro.addListener(_onProChanged);
    _subService.isLoading.addListener(_onPurchaseSettled);
    final started = await _subService.buySubscription(productId);
    if (started || !mounted) return;
    _stopListening();
    setState(() {
      _purchasing = false;
      _purchaseError =
          "Purchases aren't available right now. Please try again in a moment.";
    });
  }

  Future<void> _restore() async {
    await _subService.restorePurchases();
    if (!mounted) return;
    if (_subService.isPro.value) {
      ref.read(isProProvider.notifier).state = true;
      Navigator.pop(context, true);
    } else {
      setState(() => _purchaseError = 'No previous purchases were found.');
    }
  }

  void _onProChanged() {
    if (!_subService.isPro.value) return;
    ref.read(isProProvider.notifier).state = true;
    _stopListening();
    if (mounted) Navigator.pop(context, true);
  }

  /// The purchase flow ended without Pro: the user cancelled or it failed.
  void _onPurchaseSettled() {
    if (_subService.isLoading.value || _subService.isPro.value) return;
    _stopListening();
    if (!mounted) return;
    setState(() {
      _purchasing = false;
      if (_subService.error.value != null) {
        _purchaseError = 'Purchase failed. Please try again.';
      }
    });
  }

  void _stopListening() {
    _subService.isPro.removeListener(_onProChanged);
    _subService.isLoading.removeListener(_onPurchaseSettled);
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }
}

/// A purchase option, with its wording worked out from the store's prices.
class _Plan {
  const _Plan({
    required this.id,
    required this.name,
    required this.note,
    required this.isSubscription,
    this.price,
    this.period,
    this.badge,
  });

  final String id;
  final String name;
  final String note;
  final bool isSubscription;

  /// Null until the store has returned prices.
  final String? price;
  final String? period;
  final String? badge;

  /// Plans the store offers, or all of them (unpriced) if nothing has loaded.
  static List<_Plan> fromProducts(List<ProductDetails> products) {
    ProductDetails? find(String id) {
      for (final product in products) {
        if (product.id == id) return product;
      }
      return null;
    }

    final monthly = find(SubscriptionService.monthlyId);
    final yearly = find(SubscriptionService.yearlyId);
    final lifetime = find(SubscriptionService.lifetimeId);

    final plans = [
      _Plan(
        id: SubscriptionService.monthlyId,
        name: 'Monthly',
        note: 'Billed monthly, cancel anytime',
        isSubscription: true,
        price: monthly?.price,
        period: 'per month',
      ),
      _Plan(
        id: SubscriptionService.yearlyId,
        name: 'Yearly',
        note: _yearlyNote(monthly, yearly),
        isSubscription: true,
        price: yearly?.price,
        period: 'per year',
        badge: 'Best value',
      ),
      _Plan(
        id: SubscriptionService.lifetimeId,
        name: 'Lifetime',
        note: 'Pay once, keep Pro forever',
        isSubscription: false,
        price: lifetime?.price,
        period: 'one time',
      ),
    ];
    if (products.isEmpty) return plans;
    final available = plans.where((plan) => plan.price != null).toList();
    return available.isEmpty ? plans : available;
  }

  /// "BDT 45.83/month · Save 61%" when the prices are comparable.
  static String _yearlyNote(ProductDetails? monthly, ProductDetails? yearly) {
    const fallback = 'Billed yearly, cancel anytime';
    if (monthly == null ||
        yearly == null ||
        monthly.currencyCode != yearly.currencyCode ||
        monthly.rawPrice <= 0) {
      return fallback;
    }
    final saving = ((1 - yearly.rawPrice / (monthly.rawPrice * 12)) * 100)
        .floor();
    if (saving <= 0) return fallback;
    // Reuses the store's formatting, so the currency stays as it displays it.
    final perMonth = yearly.price.replaceFirst(
      RegExp(r'\d[\d.,\s]*'),
      NumberFormat('#,##0.00').format(yearly.rawPrice / 12),
    );
    return '$perMonth/month · Save $saving%';
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final _Plan plan;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final price = plan.price;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? _gold.withValues(alpha: 0.08) : AppTheme.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? _gold : Colors.white12,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 22,
                  color: selected ? _gold : Colors.white38,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            plan.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (plan.badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _gold,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                plan.badge!,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        plan.note,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (price != null) ...[
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        price,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        plan.period ?? '',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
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
          Icon(icon, size: 20, color: _gold),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
