import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/widgets/adaptive_banner.dart';
import '../../core/providers.dart';
import '../../features/sites/sites_provider.dart';
import '../../features/sites/models/site_model.dart';
import '../../features/subscription/subscription_provider.dart';
import '../widgets/common_widgets.dart';

class SitesListScreen extends ConsumerWidget {
  const SitesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sitesAsync = ref.watch(sitesProvider);
    final rateLimitRemaining = ref.watch(rateLimitRemainingProvider);
    final rateLimitLimit = ref.watch(rateLimitLimitProvider);
    
    return Scaffold(
      appBar: GradientAppBar(
        title: 'My Sites',
        actions: [
          RateLimitIndicator(
            remaining: rateLimitRemaining,
            limit: rateLimitLimit,
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white70),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Rate limit warning
          if (rateLimitRemaining != null &&
              rateLimitRemaining < AppConstants.rateLimitWarningThreshold)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: AppTheme.warningColor.withOpacity(0.15),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber,
                    size: 18,
                    color: AppTheme.warningColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'API rate limit low: $rateLimitRemaining requests remaining',
                    style: const TextStyle(
                      color: AppTheme.warningColor,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

          // Sites list
          Expanded(
            child: sitesAsync.when(
              loading: () => const LoadingWidget(message: 'Loading sites...'),
              error: (err, _) => ErrorDisplay(
                message: err.toString(),
                onRetry: () => ref.invalidate(sitesProvider),
              ),
              data: (sites) {
                if (sites.isEmpty) {
                  return const EmptyStateWidget(
                    icon: Icons.web_asset_off,
                    title: 'No sites found',
                    subtitle: 'Create a site on Netlify to get started',
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(sitesProvider),
                  color: AppTheme.primaryColor,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: sites.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: AdaptiveBanner(),
                        );
                      }
                      return _SiteCard(site: sites[index - 1]);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteCard extends ConsumerWidget {
  final NetlifySite site;

  const _SiteCard({required this.site});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          // Load interstitial ad before navigating to dashboard
          final isPro = ref.read(isProProvider);
          ref
              .read(adsServiceProvider)
              .loadInterstitial(adsShow: true, isPro: isPro);

          context.push(
            '/sites/${site.id}?name=${Uri.encodeComponent(site.name ?? "Site")}',
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.language,
                      color: AppTheme.primaryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          site.name ?? 'Unnamed Site',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          site.customDomain ??
                              site.defaultDomain ??
                              site.url ??
                              '',
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white24),
                ],
              ),
              if (site.repoUrl != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.code, size: 14, color: Colors.white38),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        site.repoUrl!,
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              if (site.updatedAt != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 14,
                      color: Colors.white24,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDate(site.updatedAt!),
                      style: const TextStyle(
                        color: Colors.white24,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
              if (site.ssl == true) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.successColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock, size: 12, color: AppTheme.successColor),
                      SizedBox(width: 4),
                      Text(
                        'HTTPS',
                        style: TextStyle(
                          color: AppTheme.successColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}
