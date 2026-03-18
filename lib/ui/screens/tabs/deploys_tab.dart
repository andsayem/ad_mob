import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme.dart';
import '../../../features/deploys/deploys_provider.dart';
import '../../../features/deploys/models/deploy_model.dart';
import '../../../subscription/subscription_provider.dart';
import '../../widgets/common_widgets.dart';

class DeploysTab extends ConsumerStatefulWidget {
  final String siteId;

  const DeploysTab({super.key, required this.siteId});

  @override
  ConsumerState<DeploysTab> createState() => _DeploysTabState();
}

class _DeploysTabState extends ConsumerState<DeploysTab> {
  bool _isUploading = false;

  @override
  Widget build(BuildContext context) {
    final deploysAsync = ref.watch(deploysProvider(widget.siteId));
    final isPremium = ref.watch(isPremiumProvider);
    final pollingDeploy = ref.watch(deployPollingProvider);

    return Column(
      children: [
        // Deploy actions — visible always, gated for free users
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : isPremium
                              ? () => _triggerDeploy()
                              : () => context.push('/subscription'),
                      icon: Icon(
                        isPremium ? Icons.rocket_launch : Icons.lock,
                        size: 18,
                      ),
                      label: const Text('Trigger Deploy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : isPremium
                              ? () => _uploadDeploy()
                              : () => context.push('/subscription'),
                      icon: Icon(
                        isPremium ? Icons.upload_file : Icons.lock,
                        size: 18,
                      ),
                      label: const Text('Upload ZIP'),
                    ),
                  ),
                ],
              ),
              if (!isPremium)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.workspace_premium,
                          size: 14, color: Colors.amber),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => context.push('/subscription'),
                        child: const Text(
                          'Upgrade to Pro to use deploy actions',
                          style: TextStyle(
                            color: Colors.amber,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),

        // Upload progress
        if (_isUploading)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Consumer(
              builder: (context, ref, _) {
                final progress = ref.watch(uploadProgressProvider);
                return Column(
                  children: [
                    LinearProgressIndicator(
                      value: progress,
                      backgroundColor: AppTheme.cardColor,
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(progress * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                          color: Colors.white54, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                  ],
                );
              },
            ),
          ),

        // Polling status banner
        if (pollingDeploy != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppTheme.warningColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.warningColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.warningColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Deploy ${pollingDeploy.id.substring(0, 8)}... is ${pollingDeploy.state ?? "processing"}',
                    style: const TextStyle(
                        color: AppTheme.warningColor, fontSize: 13),
                  ),
                ),
                StatusBadge(status: pollingDeploy.state ?? 'unknown'),
              ],
            ),
          ),

        // Deploys list
        Expanded(
          child: deploysAsync.when(
            loading: () =>
                const LoadingWidget(message: 'Loading deploys...'),
            error: (err, _) => ErrorDisplay(
              message: err.toString(),
              onRetry: () =>
                  ref.invalidate(deploysProvider(widget.siteId)),
            ),
            data: (deploys) {
              if (deploys.isEmpty) {
                return const EmptyStateWidget(
                  icon: Icons.cloud_off,
                  title: 'No deploys found',
                  subtitle: 'Deploy your site to see history here',
                );
              }
              return RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(deploysProvider(widget.siteId)),
                color: AppTheme.primaryColor,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: deploys.length,
                  itemBuilder: (context, index) =>
                      _DeployCard(
                        deploy: deploys[index],
                        isPremium: isPremium,
                        onDelete: () => isPremium
                            ? _deleteDeploy(deploys[index].id)
                            : context.push('/subscription'),
                      ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _triggerDeploy() async {
    try {
      final service = ref.read(deploysServiceProvider);
      final deploy = await service.triggerDeploy(widget.siteId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Deploy triggered successfully!')),
        );
      }

      // Start polling
      ref.read(deployPollingProvider.notifier).startPolling(deploy.id);
      ref.invalidate(deploysProvider(widget.siteId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to trigger deploy: $e')),
        );
      }
    }
  }

  Future<void> _uploadDeploy() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['zip'],
      );

      if (result == null || result.files.single.path == null) return;

      setState(() => _isUploading = true);

      final file = File(result.files.single.path!);
      final service = ref.read(deploysServiceProvider);

      final deploy = await service.uploadDeploy(
        widget.siteId,
        file,
        onProgress: (sent, total) {
          ref.read(uploadProgressProvider.notifier).state =
              total > 0 ? sent / total : 0;
        },
      );

      setState(() => _isUploading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Deploy uploaded successfully!')),
        );
      }

      ref.read(deployPollingProvider.notifier).startPolling(deploy.id);
      ref.invalidate(deploysProvider(widget.siteId));
    } catch (e) {
      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      }
    }
  }

  Future<void> _deleteDeploy(String deployId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Deploy'),
        content: const Text('Are you sure you want to delete this deploy?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete',
                style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final service = ref.read(deploysServiceProvider);
      await service.deleteDeploy(deployId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Deploy deleted')),
        );
      }
      ref.invalidate(deploysProvider(widget.siteId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete deploy: $e')),
        );
      }
    }
  }
}

class _DeployCard extends StatelessWidget {
  final NetlifyDeploy deploy;
  final bool isPremium;
  final VoidCallback? onDelete;

  const _DeployCard({
    required this.deploy,
    required this.isPremium,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusBadge(status: deploy.state ?? 'unknown'),
                const Spacer(),
                if (deploy.deployTime != null)
                  Text(
                    '${deploy.deployTime}s',
                    style:
                        const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                if (onDelete != null) ...[
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: onDelete,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.delete_outline,
                          size: 18, color: Colors.white24),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              deploy.id.length > 12
                  ? '${deploy.id.substring(0, 12)}...'
                  : deploy.id,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                fontFamily: 'monospace',
              ),
            ),
            if (deploy.title != null) ...[
              const SizedBox(height: 4),
              Text(
                deploy.title!,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (deploy.commitMessage != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.commit, size: 14, color: Colors.white38),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      deploy.commitMessage!,
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            if (deploy.branch != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.call_split, size: 14, color: Colors.white38),
                  const SizedBox(width: 4),
                  Text(
                    deploy.branch!,
                    style:
                        const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ],
            if (deploy.context != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.info_outline,
                      size: 14, color: Colors.white38),
                  const SizedBox(width: 4),
                  Text(
                    deploy.context!,
                    style:
                        const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ],
            if (deploy.createdAt != null) ...[
              const SizedBox(height: 6),
              Text(
                _formatDate(deploy.createdAt!),
                style: const TextStyle(color: Colors.white24, fontSize: 11),
              ),
            ],
            if (deploy.errorMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.errorColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  deploy.errorMessage!,
                  style: const TextStyle(
                      color: AppTheme.errorColor, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
