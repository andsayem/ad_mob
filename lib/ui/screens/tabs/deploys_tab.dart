import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../core/widgets/pro_gate_popup.dart';
import '../../../features/deploys/deploys_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../features/deploys/models/deploy_model.dart';
import '../../../features/sites/sites_provider.dart';
import '../../widgets/action_helpers.dart';
import '../../widgets/common_widgets.dart';
import '../../../features/rewards/pro_feature.dart';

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
    final pollingDeploy = ref.watch(deployPollingProvider);
    final site = ref.watch(siteDetailProvider(widget.siteId)).value;
    ref.listen(deployPollingProvider, (previous, next) {
      final finished = next != null && (next.isReady || next.isError);
      if (finished && previous?.state != next.state) _refresh();
    });

    return Column(
      children: [
        // Deploy actions
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isUploading ? null : () => _triggerDeploy(),
                      icon: const Icon(Icons.rocket_launch, size: 18),
                      label: const Text('Trigger Deploy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isUploading
                          ? null
                          : () => _triggerDeploy(clearCache: true),
                      icon: const Icon(Icons.cleaning_services, size: 18),
                      label: const Text('Clear Cache'),
                    ),
                  ),
                  // Expanded(
                  //   child: OutlinedButton.icon(
                  //     onPressed: _isUploading ? null : () => _uploadDeploy(),
                  //     icon: const Icon(Icons.upload_file, size: 18),
                  //     label: const Text('Upload ZIP'),
                  //   ),
                  // ),
                ],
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
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                );
              },
            ),
          ),

        if (site?.publishedDeployLocked == true)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            decoration: BoxDecoration(
              color: AppTheme.warningColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.warningColor.withOpacity(0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock, size: 16, color: AppTheme.warningColor),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Auto publishing is locked. New deploys will not go live until you unlock.',
                    style: TextStyle(
                      color: AppTheme.warningColor,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Polling status banner
        if (pollingDeploy != null &&
            !pollingDeploy.isReady &&
            !pollingDeploy.isError)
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
                      color: AppTheme.warningColor,
                      fontSize: 13,
                    ),
                  ),
                ),
                StatusBadge(status: pollingDeploy.state ?? 'unknown'),
              ],
            ),
          ),

        // Deploys list
        Expanded(
          child: deploysAsync.when(
            loading: () => const LoadingWidget(message: 'Loading deploys...'),
            error: (err, _) => ErrorDisplay(
              message: err.toString(),
              onRetry: () => ref.invalidate(deploysProvider(widget.siteId)),
            ),
            data: (deploys) {
              if (deploys.isEmpty) {
                return const BannerAbove(
                  child: EmptyStateWidget(
                    icon: Icons.cloud_off,
                    title: 'No deploys found',
                    subtitle: 'Deploy your site to see history here',
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _refresh(),
                color: AppTheme.primaryColor,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: deploys.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: AdaptiveBanner(),
                      );
                    }
                    final deploy = deploys[index - 1];
                    final isPublished = deploy.id == site?.publishedDeployId;
                    return _DeployCard(
                      deploy: deploy,
                      isPublished: isPublished,
                      isLocked:
                          isPublished && site?.publishedDeployLocked == true,
                      onAction: (action) => _onDeployAction(action, deploy),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _refresh() {
    ref.invalidate(deploysProvider(widget.siteId));
    ref.invalidate(siteDetailProvider(widget.siteId));
  }

  Future<void> _triggerDeploy({bool clearCache = false}) async {
    if (clearCache &&
        !await confirmAction(
          context,
          title: 'Clear cache and deploy',
          message:
              'Start a new build from the linked repository with a fresh build cache?',
          confirmLabel: 'Deploy',
          destructive: false,
        )) {
      return;
    }
    if (!mounted) return;
    String? deployId;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.deploys,
      action: () async {
        deployId = await ref
            .read(deploysServiceProvider)
            .triggerBuild(widget.siteId, clearCache: clearCache);
      },
      successMessage: clearCache
          ? 'Build started with a cleared cache'
          : 'Build started',
      errorPrefix: 'Failed to trigger deploy',
    );
    if (!ok || deployId == null) return;
    ref.read(deployPollingProvider.notifier).startPolling(deployId!);
    _refresh();
  }

  Future<void> _onDeployAction(
    _DeployAction action,
    NetlifyDeploy deploy,
  ) async {
    final service = ref.read(deploysServiceProvider);
    switch (action) {
      case _DeployAction.open:
        final url = deploy.deploySslUrl ?? deploy.deployUrl;
        if (url != null) {
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        }
        return;
      case _DeployAction.copyId:
        await copyToClipboard(context, deploy.id, label: 'Deploy ID copied');
        return;
      case _DeployAction.publish:
        if (!await confirmAction(
          context,
          title: 'Publish deploy',
          message:
              'Make this deploy the live version of the site? Visitors will see it immediately.',
          confirmLabel: 'Publish',
          destructive: false,
        )) {
          return;
        }
        if (!mounted) return;
        await runProAction(
          context,
          ref,
          feature: ProFeature.deploys,
          action: () => service.restoreDeploy(widget.siteId, deploy.id),
          successMessage: 'Deploy published',
        );
        // The site's published deploy switches over a few seconds after the
        // restore call returns, so refresh again once it has settled.
        Future.delayed(const Duration(seconds: 4), () {
          if (mounted) _refresh();
        });
      case _DeployAction.cancel:
        if (!await confirmAction(
          context,
          title: 'Cancel deploy',
          message: 'Stop this deploy? It will be marked as cancelled.',
          confirmLabel: 'Stop deploy',
        )) {
          return;
        }
        if (!mounted) return;
        await runProAction(
          context,
          ref,
          feature: ProFeature.deploys,
          action: () => service.cancelDeploy(deploy.id),
          successMessage: 'Deploy cancelled',
        );
        ref.read(deployPollingProvider.notifier).stopPolling();
      case _DeployAction.lock:
      case _DeployAction.unlock:
        final lock = action == _DeployAction.lock;
        await runProAction(
          context,
          ref,
          feature: ProFeature.deploys,
          action: () => service.setDeployLocked(deploy.id, lock),
          successMessage: lock
              ? 'Auto publishing locked'
              : 'Auto publishing unlocked',
        );
      case _DeployAction.delete:
        await _deleteDeploy(deploy.id);
        return;
    }
    _refresh();
  }

  // Future<void> _uploadDeploy() async {
  //   final allowed = await showProGate(context, ref);
  //   if (!allowed) return;

  //   try {
  //     final result = await FilePicker.platform.pickFiles(
  //       type: FileType.custom,
  //       allowedExtensions: ['zip'],
  //     );

  //     if (result == null || result.files.single.path == null) return;

  //     setState(() => _isUploading = true);

  //     final file = File(result.files.single.path!);
  //     final service = ref.read(deploysServiceProvider);

  //     final deploy = await service.uploadDeploy(
  //       widget.siteId,
  //       file,
  //       onProgress: (sent, total) {
  //         ref.read(uploadProgressProvider.notifier).state = total > 0
  //             ? sent / total
  //             : 0;
  //       },
  //     );

  //     setState(() => _isUploading = false);

  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         const SnackBar(content: Text('Deploy uploaded successfully!')),
  //       );
  //     }

  //     ref.read(deployPollingProvider.notifier).startPolling(deploy.id);
  //     ref.invalidate(deploysProvider(widget.siteId));
  //   } catch (e) {
  //     setState(() => _isUploading = false);
  //     if (mounted) {
  //       ScaffoldMessenger.of(
  //         context,
  //       ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
  //     }
  //   }
  // }

  Future<void> _deleteDeploy(String deployId) async {
    if (!await confirmAction(
      context,
      title: 'Delete Deploy',
      message: 'Are you sure you want to delete this deploy?',
    )) {
      return;
    }
    if (!mounted) return;
    await runProAction(
      context,
      ref,
      feature: ProFeature.deploys,
      action: () => ref.read(deploysServiceProvider).deleteDeploy(widget.siteId, deployId),
      successMessage: 'Deploy deleted',
      errorPrefix: 'Failed to delete deploy',
    );
    _refresh();
  }
}

enum _DeployAction { open, copyId, publish, cancel, lock, unlock, delete }

class _DeployCard extends StatelessWidget {
  final NetlifyDeploy deploy;
  final bool isPublished;
  final bool isLocked;
  final ValueChanged<_DeployAction> onAction;

  const _DeployCard({
    required this.deploy,
    required this.onAction,
    this.isPublished = false,
    this.isLocked = false,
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
                if (isPublished) ...[
                  const SizedBox(width: 6),
                  _Tag(
                    label: 'LIVE',
                    icon: isLocked ? Icons.lock : Icons.public,
                    color: AppTheme.accentColor,
                  ),
                ],
                const Spacer(),
                if (deploy.deployTime != null)
                  Text(
                    '${deploy.deployTime}s',
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                SizedBox(
                  width: 32,
                  height: 28,
                  child: PopupMenuButton<_DeployAction>(
                    padding: EdgeInsets.zero,
                    tooltip: 'Deploy actions',
                    icon: const Icon(
                      Icons.more_vert,
                      size: 18,
                      color: Colors.white38,
                    ),
                    onSelected: onAction,
                    itemBuilder: (_) => [
                      if (deploy.deploySslUrl != null ||
                          deploy.deployUrl != null)
                        menuItem(
                          _DeployAction.open,
                          Icons.open_in_new,
                          'Open deploy preview',
                        ),
                      menuItem(
                        _DeployAction.copyId,
                        Icons.copy,
                        'Copy deploy ID',
                      ),
                      if (deploy.isReady && !isPublished)
                        menuItem(
                          _DeployAction.publish,
                          Icons.publish,
                          'Publish deploy',
                        ),
                      if (deploy.isCancellable)
                        menuItem(
                          _DeployAction.cancel,
                          Icons.stop_circle_outlined,
                          'Cancel deploy',
                        ),
                      if (isPublished && !isLocked)
                        menuItem(
                          _DeployAction.lock,
                          Icons.lock_outline,
                          'Lock (stop auto publishing)',
                        ),
                      if (isPublished && isLocked)
                        menuItem(
                          _DeployAction.unlock,
                          Icons.lock_open,
                          'Unlock auto publishing',
                        ),
                      if (!isPublished && !deploy.isCancellable)
                        menuItem(
                          _DeployAction.delete,
                          Icons.delete_outline,
                          'Delete deploy',
                          color: AppTheme.errorColor,
                        ),
                    ],
                  ),
                ),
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
                        color: Colors.white38,
                        fontSize: 12,
                      ),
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
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ],
            if (deploy.context != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 14,
                    color: Colors.white38,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    deploy.context!,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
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
                    color: AppTheme.errorColor,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day}/${local.month}/${local.year} ${local.hour}:${local.minute.toString().padLeft(2, '0')}';
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _Tag({required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
