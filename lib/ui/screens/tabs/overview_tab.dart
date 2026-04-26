import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../core/providers.dart';
import '../../../features/sites/sites_provider.dart';
import '../../widgets/common_widgets.dart';

class OverviewTab extends ConsumerWidget {
  final String siteId;

  const OverviewTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final siteAsync = ref.watch(siteDetailProvider(siteId));

    return siteAsync.when(
      loading: () => const LoadingWidget(message: 'Loading site details...'),
      error: (err, _) => ErrorDisplay(
        message: err.toString(),
        onRetry: () => ref.invalidate(siteDetailProvider(siteId)),
      ),
      data: (site) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(siteDetailProvider(siteId)),
        color: AppTheme.primaryColor,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Ad banner
            const AdaptiveBanner(),
            const SizedBox(height: 12),

            // Site Info Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.language,
                              color: AppTheme.primaryColor, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                site.name ?? 'Unnamed',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              if (site.customDomain != null)
                                Text(
                                  site.customDomain!,
                                  style: const TextStyle(
                                      color: Colors.white54, fontSize: 14),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Divider(color: Colors.white12),
                    const SizedBox(height: 12),
                    _InfoRow(label: 'Site ID', value: site.id),
                    _InfoRow(
                        label: 'URL', value: site.sslUrl ?? site.url ?? 'N/A'),
                    _InfoRow(
                        label: 'Default Domain',
                        value: site.defaultDomain ?? 'N/A'),
                    _InfoRow(label: 'SSL', value: site.ssl == true ? 'Yes' : 'No'),
                    _InfoRow(
                        label: 'Managed DNS',
                        value: site.managedDns == true ? 'Yes' : 'No'),
                    if (site.createdAt != null)
                      _InfoRow(
                        label: 'Created',
                        value: _formatDate(site.createdAt!),
                      ),
                    if (site.updatedAt != null)
                      _InfoRow(
                        label: 'Last Updated',
                        value: _formatDate(site.updatedAt!),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Build Settings Card
            if (site.buildSettings != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.build, color: AppTheme.primaryColor, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Build Settings',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _InfoRow(
                          label: 'Repository', value: site.repoUrl ?? 'N/A'),
                      _InfoRow(
                          label: 'Branch', value: site.repoBranch ?? 'N/A'),
                      _InfoRow(
                          label: 'Build Command',
                          value: site.buildCommand ?? 'N/A'),
                      _InfoRow(
                          label: 'Publish Dir',
                          value: site.publishDir ?? 'N/A'),
                      _InfoRow(
                          label: 'Build Image',
                          value: site.buildImage ?? 'N/A'),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),

            // Quick Actions
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.flash_on, color: AppTheme.primaryColor, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Quick Actions',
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
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: site.sslUrl != null || site.url != null
                                ? () => _showAdThenLaunchUrl(site.sslUrl ?? site.url!, ref)
                                : null,
                            icon: const Icon(Icons.open_in_browser, size: 18),
                            label: const Text('Visit Site'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: site.adminUrl != null
                                ? () => _showAdThenLaunchUrl(site.adminUrl!, ref)
                                : null,
                            icon: const Icon(Icons.admin_panel_settings,
                                size: 18),
                            label: const Text('Admin'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAdThenLaunchUrl(String url, WidgetRef ref) async {
    // Show interstitial ad first, then launch URL
    final adsService = ref.read(adsServiceProvider);
    await adsService.showInterstitial();
    _launchUrl(url);
  }

  void _launchUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // URL could not be launched
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
