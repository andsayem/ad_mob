import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/ads/ad_consent.dart';
import '../../core/theme.dart';
import '../../core/widgets/pro_gate_popup.dart';
import '../../features/account/account_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/subscription/subscription_provider.dart';
import '../../features/subscription/subscription_service.dart';
import '../../features/rewards/reward_unlock_button.dart';
import '../../core/home_widget_bridge.dart';
import '../../features/notifications/notification_bridge.dart';
import '../widgets/home_widgets_card.dart';
import '../widgets/common_widgets.dart';

const String _feedbackUrl = 'https://github.com/oradevs/netlify-manager/issues';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final isPro = ref.watch(isProProvider);

    return Scaffold(
      appBar: const GradientAppBar(title: 'Settings', showBackButton: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Subscription Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isPro ? Icons.workspace_premium : Icons.star_border,
                        color: isPro
                            ? const Color(0xFFFFD700)
                            : AppTheme.primaryColor,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Subscription',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isPro
                              ? const Color(0xFFFFD700).withValues(alpha: 0.15)
                              : Colors.white12,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isPro ? 'PRO' : 'FREE',
                          style: TextStyle(
                            color: isPro
                                ? const Color(0xFFFFD700)
                                : Colors.white54,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (isPro) ...[
                    _SubscriptionInfoRow(ref: ref),
                    const SizedBox(height: 12),
                    if (ref
                            .read(subscriptionServiceProvider)
                            .activeSubscriptionId !=
                        SubscriptionService.lifetimeId)
                      Text(
                        defaultTargetPlatform == TargetPlatform.iOS
                            ? 'To cancel your subscription, go to Settings → Apple ID → Subscriptions on your device.'
                            : 'To cancel your subscription, manage it through Google Play Store → Subscriptions.',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                  ] else ...[
                    const Text(
                      'Upgrade to Pro for ad-free experience and to manage deploys, environment variables, hooks, forms and snippets.',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => showProGate(context, ref),
                        icon: const Icon(Icons.workspace_premium, size: 18),
                        label: const Text('Upgrade to Pro'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFD700),
                          foregroundColor: Colors.black,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _restorePurchases(context, ref),
                      icon: const Icon(Icons.restore, size: 18),
                      label: const Text('Restore Purchases'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Rewarded-ad unlocks (free users only)
          if (!isPro) ...[
            const RewardUnlocksCard(),
            const SizedBox(height: 12),
          ],

          if (NotificationBridge.isSupported) ...[
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.notifications_none_rounded,
                  color: AppTheme.primaryColor,
                ),
                title: const Text(
                  'Notifications',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: const Text(
                  'Choose what you hear about, by device and email',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: Colors.white38,
                ),
                onTap: () => context.push('/notifications/settings'),
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (HomeWidgetBridge.isSupported) ...[
            const HomeWidgetsCard(),
            const SizedBox(height: 12),
          ],

          // Account Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.person,
                        color: AppTheme.primaryColor,
                        size: 22,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Account',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ref
                      .watch(currentUserProvider)
                      .when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (user) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (user.fullName != null)
                                Text(
                                  user.fullName!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (user.email != null)
                                Text(
                                  user.email!,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 13,
                                  ),
                                ),
                              if (user.siteCount != null)
                                Text(
                                  '${user.siteCount} site${user.siteCount == 1 ? '' : 's'}',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  Row(
                    children: [
                      const Text(
                        'Token: ',
                        style: TextStyle(color: Colors.white38, fontSize: 14),
                      ),
                      Expanded(
                        child: Text(
                          authState.maskedToken ?? '••••••••',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Ad consent choices — shown only where the law requires it.
          if (!isPro)
            FutureBuilder<bool>(
              future: AdConsent.isPrivacyOptionsRequired(),
              builder: (context, snapshot) {
                if (snapshot.data != true) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.privacy_tip_outlined,
                        color: AppTheme.primaryColor,
                      ),
                      title: const Text(
                        'Privacy Options',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Review or change your ad consent choices',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: Colors.white38,
                      ),
                      onTap: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final error = await AdConsent.showPrivacyOptions();
                        if (error != null) {
                          messenger.showSnackBar(
                            SnackBar(content: Text(error)),
                          );
                        }
                      },
                    ),
                  ),
                );
              },
            ),

          // More Apps — the list links to Google Play, which Apple rejects
          // (guideline 2.3.10), so it is Android only.
          if (defaultTargetPlatform == TargetPlatform.android) Card(
            child: ListTile(
              leading: const Icon(Icons.apps, color: AppTheme.primaryColor),
              title: const Text(
                'More Apps',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Other apps by OraDevs',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white38),
              onTap: () => context.push('/more-apps'),
            ),
          ),
          const SizedBox(height: 12),

          // Feedback & Support
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.rate_review_outlined,
                color: AppTheme.primaryColor,
              ),
              title: const Text(
                'Feedback & Support',
                style: TextStyle(color: Colors.white),
              ),
              subtitle: const Text(
                'Report a bug or request a feature on GitHub',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              trailing: const Icon(Icons.open_in_new, color: Colors.white38),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final opened = await launchUrl(
                  Uri.parse(_feedbackUrl),
                  mode: LaunchMode.externalApplication,
                );
                if (!opened) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Could not open GitHub')),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 12),

          // Logout
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: AppTheme.errorColor),
              title: const Text(
                'Logout',
                style: TextStyle(color: AppTheme.errorColor),
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Logout'),
                    content: const Text(
                      'Are you sure you want to disconnect your Netlify account?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          ref.read(authProvider.notifier).logout();
                        },
                        child: const Text(
                          'Logout',
                          style: TextStyle(color: AppTheme.errorColor),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // App version
          const Center(
            child: Text(
              'Netlify Manager v1.0.0',
              style: TextStyle(color: Colors.white24, fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Powered by the official Netlify API',
              style: TextStyle(color: Colors.white12, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  void _restorePurchases(BuildContext context, WidgetRef ref) async {
    final subService = ref.read(subscriptionServiceProvider);
    await subService.restorePurchases();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            subService.isPro.value
                ? 'Pro subscription restored!'
                : 'No active subscription found.',
          ),
        ),
      );
    }
  }
}

class _SubscriptionInfoRow extends StatelessWidget {
  final WidgetRef ref;
  const _SubscriptionInfoRow({required this.ref});

  @override
  Widget build(BuildContext context) {
    final subService = ref.read(subscriptionServiceProvider);
    final activeId = subService.activeSubscriptionId;
    final label = activeId == SubscriptionService.yearlyId
        ? 'Yearly Plan'
        : activeId == SubscriptionService.monthlyId
        ? 'Monthly Plan'
        : activeId == SubscriptionService.lifetimeId
        ? 'Lifetime Plan'
        : 'Active';

    return Row(
      children: [
        const Icon(Icons.check_circle, size: 16, color: Color(0xFFFFD700)),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
      ],
    );
  }
}
