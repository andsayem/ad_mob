import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:netlify_manager/core/widgets/adaptive_banner.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme.dart';
import '../../../features/sites/sites_provider.dart';
import '../../../features/deploys/deploys_provider.dart';
import '../../../features/deploys/models/deploy_model.dart';
import '../../../features/env/env_provider.dart';
import '../../../features/forms/forms_provider.dart';
import '../../../features/hooks/hooks_provider.dart';
import '../../../features/snippets/snippets_provider.dart';
import '../../widgets/common_widgets.dart';
import 'env_tab.dart';
import 'forms_tab.dart';
import 'hooks_tab.dart';
import 'snippets_tab.dart';

class DashboardTab extends ConsumerWidget {
  final String siteId;

  const DashboardTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deploysAsync = ref.watch(deploysProvider(siteId));
    final envAsync = ref.watch(envVarsProvider(siteId));
    final formsAsync = ref.watch(formsProvider(siteId));
    final hooksAsync = ref.watch(hooksProvider(siteId));
    final snippetsAsync = ref.watch(snippetsProvider(siteId));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(siteDetailProvider(siteId));
        ref.invalidate(deploysProvider(siteId));
        ref.invalidate(envVarsProvider(siteId));
        ref.invalidate(formsProvider(siteId));
        ref.invalidate(hooksProvider(siteId));
        ref.invalidate(snippetsProvider(siteId));
      },
      color: AppTheme.primaryColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _DeployStatsCard(deploysAsync: deploysAsync),
          const SizedBox(height: 12),

          const AdaptiveBanner(),
          const SizedBox(height: 12),
          _StatsGrid(
            envAsync: envAsync,
            formsAsync: formsAsync,
            hooksAsync: hooksAsync,
            snippetsAsync: snippetsAsync,
          ),
          const SizedBox(height: 12),
          _SiteHeaderCard(siteId: siteId),
          const SizedBox(height: 20),
          const Row(
            children: [
              Icon(
                Icons.grid_view_rounded,
                color: AppTheme.primaryColor,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'Quick Access',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _LinkCard(
            title: 'Environment Variables',
            subtitle: _countLabel(envAsync, 'variable'),
            icon: Icons.vpn_key_rounded,
            color: AppTheme.primaryColor,
            onTap: () =>
                _push(context, 'Environment Variables', EnvTab(siteId: siteId)),
          ),
          const SizedBox(height: 10),
          _LinkCard(
            title: 'Forms',
            subtitle: _countLabel(formsAsync, 'form'),
            icon: Icons.dynamic_form_rounded,
            color: AppTheme.accentColor,
            onTap: () => _push(context, 'Forms', FormsTab(siteId: siteId)),
          ),
          const SizedBox(height: 10),
          _LinkCard(
            title: 'Hooks',
            subtitle: _countLabel(hooksAsync, 'hook'),
            icon: Icons.webhook_rounded,
            color: AppTheme.warningColor,
            onTap: () => _push(context, 'Hooks', HooksTab(siteId: siteId)),
          ),
          const SizedBox(height: 10),
          _LinkCard(
            title: 'Snippets',
            subtitle: _countLabel(snippetsAsync, 'snippet'),
            icon: Icons.code_rounded,
            color: AppTheme.successColor,
            onTap: () =>
                _push(context, 'Snippets', SnippetsTab(siteId: siteId)),
          ),
        ],
      ),
    );
  }

  String _countLabel(AsyncValue<dynamic> async, String noun) {
    return async.when(
      data: (list) {
        final count = (list as List).length;
        return '$count ${count == 1 ? noun : "${noun}s"}';
      },
      loading: () => 'Loading...',
      error: (_, __) => 'Failed to load',
    );
  }

  void _push(BuildContext context, String title, Widget child) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SiteSectionPage(title: title, child: child),
      ),
    );
  }
}

// --- Site Header Card ---

class _SiteHeaderCard extends ConsumerWidget {
  final String siteId;
  const _SiteHeaderCard({required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final siteAsync = ref.watch(siteDetailProvider(siteId));
    return siteAsync.when(
      loading: () => const _CardSkeleton(height: 130),
      error: (_, __) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: const [
              Icon(Icons.error_outline, color: AppTheme.errorColor),
              SizedBox(width: 8),
              Text(
                'Failed to load site info',
                style: TextStyle(color: AppTheme.errorColor),
              ),
            ],
          ),
        ),
      ),
      data: (site) => Card(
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
                      size: 22,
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
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          site.customDomain ??
                              site.defaultDomain ??
                              site.sslUrl ??
                              'No domain',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (site.ssl == true)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            color: AppTheme.successColor,
                            size: 12,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'SSL',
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
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Colors.white10),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      label: 'Visit Site',
                      icon: Icons.open_in_browser_rounded,
                      color: AppTheme.primaryColor,
                      enabled: site.sslUrl != null || site.url != null,
                      onTap: () {
                        final url = site.sslUrl ?? site.url;
                        if (url != null) _launchWithAd(context, ref, url);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ActionButton(
                      label: 'Admin',
                      icon: Icons.admin_panel_settings_rounded,
                      color: AppTheme.accentColor,
                      enabled: site.adminUrl != null,
                      onTap: () {
                        if (site.adminUrl != null) {
                          _launchWithAd(context, ref, site.adminUrl!);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launchWithAd(
    BuildContext context,
    WidgetRef ref,
    String url,
  ) async {
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AdLoadingDialog(),
    );
    // try {
    //   await ref.read(adsServiceProvider).loadInterstitial(adsShow: true);
    // } catch (_) {}
    if (context.mounted) Navigator.of(context).pop();
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
}

// --- Deploy Stats Card ---

class _DeployStatsCard extends StatelessWidget {
  final AsyncValue<List<NetlifyDeploy>> deploysAsync;
  const _DeployStatsCard({required this.deploysAsync});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.rocket_launch_rounded,
                  color: AppTheme.primaryColor,
                  size: 18,
                ),
                SizedBox(width: 8),
                Text(
                  'Deploy Activity',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            deploysAsync.when(
              loading: () => const SizedBox(
                height: 80,
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: AppTheme.primaryColor,
                      strokeWidth: 2,
                    ),
                  ),
                ),
              ),
              error: (_, __) => const Text(
                'Failed to load deploy data',
                style: TextStyle(color: AppTheme.errorColor, fontSize: 12),
              ),
              data: (deploys) => _DeployContent(deploys: deploys),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeployContent extends StatelessWidget {
  final List<NetlifyDeploy> deploys;
  const _DeployContent({required this.deploys});

  @override
  Widget build(BuildContext context) {
    if (deploys.isEmpty) {
      return const Text(
        'No deploys yet',
        style: TextStyle(color: Colors.white38, fontSize: 13),
      );
    }
    final ready = deploys.where((d) => d.state == 'ready').length;
    final failed = deploys.where((d) => d.state == 'error').length;
    final building = deploys.where((d) => d.isBuilding).length;
    final total = deploys.length;
    final latest = deploys.first;
    final successRate = total > 0 ? (ready / total) : 0.0;
    final rateColor = successRate >= 0.8
        ? AppTheme.successColor
        : successRate >= 0.5
        ? AppTheme.warningColor
        : AppTheme.errorColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _StatPill(value: '$total', label: 'Total', color: Colors.white38),
            const SizedBox(width: 8),
            _StatPill(
              value: '$ready',
              label: 'Published',
              color: AppTheme.successColor,
            ),
            const SizedBox(width: 8),
            _StatPill(
              value: '$failed',
              label: 'Failed',
              color: AppTheme.errorColor,
            ),
            if (building > 0) ...[
              const SizedBox(width: 8),
              _StatPill(
                value: '$building',
                label: 'Building',
                color: AppTheme.warningColor,
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text(
              'Latest: ',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
            StatusBadge(status: latest.state ?? 'unknown'),
            const Spacer(),
            if (latest.createdAt != null)
              Text(
                _timeAgo(latest.createdAt!),
                style: const TextStyle(color: Colors.white24, fontSize: 11),
              ),
          ],
        ),
        if (latest.branch != null) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.account_tree_rounded,
                color: Colors.white24,
                size: 12,
              ),
              const SizedBox(width: 4),
              Text(
                latest.branch!,
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            const Text(
              'Success rate',
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            const Spacer(),
            Text(
              '${(successRate * 100).toStringAsFixed(0)}%',
              style: TextStyle(
                color: rateColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: successRate,
            backgroundColor: Colors.white10,
            valueColor: AlwaysStoppedAnimation<Color>(rateColor),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Last 20 deploys',
          style: TextStyle(color: Colors.white38, fontSize: 11),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 44,
          child: _DeployBarChart(deploys: deploys.take(20).toList()),
        ),
      ],
    );
  }

  static String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 30) return '${(diff.inDays / 30).floor()}mo ago';
    if (diff.inDays >= 1) return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}

class _DeployBarChart extends StatelessWidget {
  final List<NetlifyDeploy> deploys;
  const _DeployBarChart({required this.deploys});

  @override
  Widget build(BuildContext context) {
    final reversed = deploys.reversed.toList();
    final maxTime = reversed.fold<int>(
      0,
      (m, d) => (d.deployTime != null && d.deployTime! > m) ? d.deployTime! : m,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: reversed.map((deploy) {
        Color color;
        if (deploy.state == 'ready') {
          color = AppTheme.successColor;
        } else if (deploy.state == 'error')
          color = AppTheme.errorColor;
        else if (deploy.isBuilding)
          color = AppTheme.warningColor;
        else
          color = Colors.white12;
        final h = (maxTime > 0 && (deploy.deployTime ?? 0) > 0)
            ? ((deploy.deployTime! / maxTime) * 36).clamp(4.0, 44.0)
            : 16.0;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                height: h,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// --- Stats Grid ---

class _StatsGrid extends StatelessWidget {
  final AsyncValue<dynamic> envAsync;
  final AsyncValue<dynamic> formsAsync;
  final AsyncValue<dynamic> hooksAsync;
  final AsyncValue<dynamic> snippetsAsync;

  const _StatsGrid({
    required this.envAsync,
    required this.formsAsync,
    required this.hooksAsync,
    required this.snippetsAsync,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.4,
      children: [
        _MiniStatCard(
          label: 'Env Vars',
          icon: Icons.vpn_key_rounded,
          color: AppTheme.primaryColor,
          async: envAsync,
        ),
        _MiniStatCard(
          label: 'Forms',
          icon: Icons.dynamic_form_rounded,
          color: AppTheme.accentColor,
          async: formsAsync,
        ),
        _MiniStatCard(
          label: 'Hooks',
          icon: Icons.webhook_rounded,
          color: AppTheme.warningColor,
          async: hooksAsync,
        ),
        _MiniStatCard(
          label: 'Snippets',
          icon: Icons.code_rounded,
          color: AppTheme.successColor,
          async: snippetsAsync,
        ),
      ],
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final AsyncValue<dynamic> async;

  const _MiniStatCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.async,
  });

  @override
  Widget build(BuildContext context) {
    final count = async.when(
      data: (list) => '${(list as List).length}',
      loading: () => '—',
      error: (_, __) => '!',
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  count,
                  style: TextStyle(
                    color: color,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.0,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --- Shared Widgets ---

class _StatPill extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  const _StatPill({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: color.withOpacity(0.7), fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: enabled ? onTap : null,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: enabled ? color : Colors.white12),
        disabledForegroundColor: Colors.white24,
        padding: const EdgeInsets.symmetric(vertical: 10),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _AdLoadingDialog extends StatelessWidget {
  const _AdLoadingDialog();

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppTheme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 28, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: AppTheme.primaryColor,
                strokeWidth: 3,
              ),
              SizedBox(height: 16),
              Text(
                'Loading...',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              SizedBox(height: 4),
              Text(
                'Opening link shortly',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  final double height;
  const _CardSkeleton({required this.height});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SizedBox(
        height: height,
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              color: AppTheme.primaryColor,
              strokeWidth: 2,
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _LinkCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white24,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SiteSectionPage extends StatelessWidget {
  final String title;
  final Widget child;
  const SiteSectionPage({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppTheme.surfaceColor,
      ),
      body: child,
    );
  }
}
