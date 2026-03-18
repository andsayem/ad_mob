import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../features/auth/auth_provider.dart';
import '../../subscription/subscription_provider.dart';
import '../widgets/common_widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final isPremium = ref.watch(isPremiumProvider);

    return Scaffold(
      appBar: const GradientAppBar(
        title: 'Settings',
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Account Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.person, color: AppTheme.primaryColor, size: 22),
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Status: ',
                        style: TextStyle(color: Colors.white38, fontSize: 14),
                      ),
                      if (isPremium)
                        const PremiumBadge()
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'FREE',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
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

          // Subscription
          if (!isPremium)
            Card(
              child: ListTile(
                leading:
                    const Icon(Icons.workspace_premium, color: Colors.amber),
                title: const Text('Upgrade to Pro',
                    style: TextStyle(color: Colors.white)),
                subtitle: const Text('Unlock all features',
                    style: TextStyle(color: Colors.white38, fontSize: 12)),
                trailing: const Icon(Icons.chevron_right, color: Colors.white24),
                onTap: () => context.push('/subscription'),
              ),
            ),
          const SizedBox(height: 12),

          // Links
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined,
                      color: AppTheme.primaryColor),
                  title: const Text('Privacy Policy',
                      style: TextStyle(color: Colors.white)),
                  trailing:
                      const Icon(Icons.chevron_right, color: Colors.white24),
                  onTap: () => context.push('/privacy-policy'),
                ),
                const Divider(color: Colors.white12, height: 0),
                ListTile(
                  leading: const Icon(Icons.cancel_outlined,
                      color: AppTheme.primaryColor),
                  title: const Text('Cancel Subscription',
                      style: TextStyle(color: Colors.white)),
                  subtitle: const Text(
                    'Manage in Google Play Store',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                  trailing:
                      const Icon(Icons.chevron_right, color: Colors.white24),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Cancel Subscription'),
                        content: const Text(
                          'To cancel your subscription:\n\n'
                          '1. Open the Google Play Store app\n'
                          '2. Tap your profile icon\n'
                          '3. Go to Payments & subscriptions\n'
                          '4. Select Subscriptions\n'
                          '5. Find Netlify Manager\n'
                          '6. Tap Cancel subscription',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Logout
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: AppTheme.errorColor),
              title: const Text('Logout',
                  style: TextStyle(color: AppTheme.errorColor)),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Logout'),
                    content: const Text(
                        'Are you sure you want to disconnect your Netlify account?'),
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
                        child: const Text('Logout',
                            style: TextStyle(color: AppTheme.errorColor)),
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
}
