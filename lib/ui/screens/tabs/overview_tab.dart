import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/sites/models/site_model.dart';
import '../../../features/sites/sites_provider.dart';
import '../../widgets/action_helpers.dart';
import '../../widgets/common_widgets.dart';
import '../../../features/rewards/pro_feature.dart';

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
                          child: const Icon(
                            Icons.language,
                            color: AppTheme.primaryColor,
                            size: 28,
                          ),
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
                                    color: Colors.white54,
                                    fontSize: 14,
                                  ),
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
                      label: 'URL',
                      value: site.sslUrl ?? site.url ?? 'N/A',
                    ),
                    _InfoRow(
                      label: 'Default Domain',
                      value: site.defaultDomain ?? 'N/A',
                    ),
                    _InfoRow(
                      label: 'SSL',
                      value: site.ssl == true ? 'Yes' : 'No',
                    ),
                    _InfoRow(
                      label: 'Managed DNS',
                      value: site.managedDns == true ? 'Yes' : 'No',
                    ),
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

            // Site actions
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _editSite(context, ref, site),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit settings'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _purgeCache(context, ref),
                        icon: const Icon(Icons.cached, size: 18),
                        label: const Text('Clear CDN cache'),
                      ),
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
                          Icon(
                            Icons.build,
                            color: AppTheme.primaryColor,
                            size: 20,
                          ),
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
                        label: 'Repository',
                        value: site.repoUrl ?? 'N/A',
                      ),
                      _InfoRow(
                        label: 'Branch',
                        value: site.repoBranch ?? 'N/A',
                      ),
                      _InfoRow(
                        label: 'Build Command',
                        value: site.buildCommand ?? 'N/A',
                      ),
                      _InfoRow(
                        label: 'Publish Dir',
                        value: site.publishDir ?? 'N/A',
                      ),
                      _InfoRow(
                        label: 'Build Image',
                        value: site.buildImage ?? 'N/A',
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

  Future<void> _editSite(
    BuildContext context,
    WidgetRef ref,
    NetlifySite site,
  ) async {
    final result = await showDialog<_SiteSettingsInput>(
      context: context,
      builder: (_) => _SiteSettingsDialog(site: site),
    );
    if (result == null || !context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.siteSettings,
      action: () => ref
          .read(sitesServiceProvider)
          .updateSite(
            siteId,
            name: result.name != site.name ? result.name : null,
            buildCommand: result.buildCommand != (site.buildCommand ?? '')
                ? result.buildCommand
                : null,
            publishDir: result.publishDir != (site.publishDir ?? '')
                ? result.publishDir
                : null,
          ),
      successMessage: 'Site settings saved',
    );
    if (ok) {
      ref.invalidate(siteDetailProvider(siteId));
      ref.invalidate(sitesProvider);
    }
  }

  Future<void> _purgeCache(BuildContext context, WidgetRef ref) async {
    if (!await confirmAction(
      context,
      title: 'Clear CDN cache',
      message:
          'Purge cached responses for this site from the Netlify CDN? The next requests will be served fresh.',
      confirmLabel: 'Clear cache',
      destructive: false,
    )) {
      return;
    }
    if (!context.mounted) return;
    await runProAction(
      context,
      ref,
      feature: ProFeature.siteSettings,
      action: () => ref.read(sitesServiceProvider).purgeCache(siteId),
      successMessage: 'CDN cache cleared',
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year} ${local.hour}:${local.minute.toString().padLeft(2, '0')}';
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
              style: const TextStyle(color: Colors.white38, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteSettingsInput {
  final String name;
  final String buildCommand;
  final String publishDir;

  _SiteSettingsInput(this.name, this.buildCommand, this.publishDir);
}

class _SiteSettingsDialog extends StatefulWidget {
  final NetlifySite site;

  const _SiteSettingsDialog({required this.site});

  @override
  State<_SiteSettingsDialog> createState() => _SiteSettingsDialogState();
}

class _SiteSettingsDialogState extends State<_SiteSettingsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.site.name ?? '',
  );
  late final _cmdController = TextEditingController(
    text: widget.site.buildCommand ?? '',
  );
  late final _dirController = TextEditingController(
    text: widget.site.publishDir ?? '',
  );

  @override
  void dispose() {
    _nameController.dispose();
    _cmdController.dispose();
    _dirController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Site settings'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Site name',
                  helperText: 'Also changes the .netlify.app subdomain',
                ),
                validator: (v) {
                  final name = v?.trim() ?? '';
                  if (name.isEmpty) return 'Name is required';
                  if (!RegExp(
                    r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?$',
                  ).hasMatch(name)) {
                    return 'Lowercase letters, digits and hyphens only';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cmdController,
                decoration: const InputDecoration(labelText: 'Build command'),
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _dirController,
                decoration: const InputDecoration(
                  labelText: 'Publish directory',
                ),
                style: const TextStyle(fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _SiteSettingsInput(
                _nameController.text.trim(),
                _cmdController.text.trim(),
                _dirController.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
