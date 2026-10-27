import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/hooks/hooks_provider.dart';
import '../../../features/hooks/models/build_hook_model.dart';
import '../../../features/hooks/models/hook_model.dart';
import '../../../features/sites/sites_provider.dart';
import '../../widgets/action_helpers.dart';
import '../../../features/rewards/pro_feature.dart';

/// Notification types the app can configure; each takes a single target field.
const _notificationTypes = {'email': 'email', 'url': 'url', 'slack': 'url'};

class HooksTab extends ConsumerWidget {
  final String siteId;

  const HooksTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final buildHooksAsync = ref.watch(buildHooksProvider(siteId));
    final hooksAsync = ref.watch(hooksProvider(siteId));

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: AddFab(
        label: 'Add hook',
        onPressed: () => _chooseHookKind(context, ref),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _refresh(ref),
        color: AppTheme.primaryColor,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            const AdaptiveBanner(),
            const SizedBox(height: 16),
            const _SectionHeader(
              icon: Icons.construction,
              title: 'Build hooks',
              subtitle: 'URLs that start a new build when called',
            ),
            ..._section(
              buildHooksAsync,
              ref,
              empty: 'No build hooks',
              itemBuilder: (hook) => _BuildHookCard(
                hook: hook,
                onTrigger: () => _triggerBuildHook(context, ref, hook),
                onDelete: () => _deleteBuildHook(context, ref, hook),
              ),
            ),
            const SizedBox(height: 20),
            const _SectionHeader(
              icon: Icons.notifications_active,
              title: 'Deploy notifications',
              subtitle: 'Email, webhook and Slack alerts for site events',
            ),
            ..._section(
              hooksAsync,
              ref,
              empty: 'No notifications',
              itemBuilder: (hook) => _NotificationCard(
                hook: hook,
                onEnable: () => _enableHook(context, ref, hook),
                onDelete: () => _deleteHook(context, ref, hook),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _section<T>(
    AsyncValue<List<T>> async,
    WidgetRef ref, {
    required String empty,
    required Widget Function(T) itemBuilder,
  }) {
    return async.when(
      loading: () => const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor),
          ),
        ),
      ],
      error: (err, _) => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.error_outline, color: AppTheme.errorColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  err.toString(),
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              ),
              TextButton(
                onPressed: () => _refresh(ref),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ],
      data: (items) => items.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  empty,
                  style: const TextStyle(color: Colors.white38),
                ),
              ),
            ]
          : items.map(itemBuilder).toList(),
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(buildHooksProvider(siteId));
    ref.invalidate(hooksProvider(siteId));
  }

  Future<void> _chooseHookKind(BuildContext context, WidgetRef ref) async {
    final kind = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surfaceColor,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.construction,
                color: AppTheme.primaryColor,
              ),
              title: const Text('Build hook'),
              subtitle: const Text('A URL that triggers a build'),
              onTap: () => Navigator.pop(context, 'build'),
            ),
            ListTile(
              leading: const Icon(
                Icons.notifications_active,
                color: AppTheme.warningColor,
              ),
              title: const Text('Deploy notification'),
              subtitle: const Text('Email, webhook or Slack alert'),
              onTap: () => Navigator.pop(context, 'notification'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (kind == 'build')
      await _createBuildHook(context, ref);
    else if (kind == 'notification')
      await _createNotification(context, ref);
  }

  Future<void> _createBuildHook(BuildContext context, WidgetRef ref) async {
    final site = ref.read(siteDetailProvider(siteId)).value;
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _BuildHookDialog(defaultBranch: site?.repoBranch),
    );
    if (result == null || !context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.hooks,
      action: () => ref
          .read(hooksServiceProvider)
          .createBuildHook(siteId, title: result.$1, branch: result.$2),
      successMessage: 'Build hook created',
    );
    if (ok) ref.invalidate(buildHooksProvider(siteId));
  }

  Future<void> _triggerBuildHook(
    BuildContext context,
    WidgetRef ref,
    NetlifyBuildHook hook,
  ) async {
    if (hook.url == null) return;
    if (!await confirmAction(
      context,
      title: 'Trigger build hook',
      message:
          'Start a build of "${hook.branch ?? 'default branch'}" using "${hook.title ?? 'this hook'}"?',
      confirmLabel: 'Trigger',
      destructive: false,
    )) {
      return;
    }
    if (!context.mounted) return;
    await runProAction(
      context,
      ref,
      feature: ProFeature.hooks,
      action: () => ref.read(hooksServiceProvider).triggerBuildHook(hook),
      successMessage: 'Build triggered',
    );
  }

  Future<void> _deleteBuildHook(
    BuildContext context,
    WidgetRef ref,
    NetlifyBuildHook hook,
  ) async {
    if (!await confirmAction(
      context,
      title: 'Delete build hook',
      message:
          'Delete "${hook.title ?? 'this hook'}"? Anything calling its URL will stop working.',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.hooks,
      action: () =>
          ref.read(hooksServiceProvider).deleteBuildHook(siteId, hook.id),
      successMessage: 'Build hook deleted',
    );
    if (ok) ref.invalidate(buildHooksProvider(siteId));
  }

  Future<void> _createNotification(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<_NotificationInput>(
      context: context,
      builder: (_) => const _NotificationDialog(),
    );
    if (result == null || !context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.hooks,
      action: () => ref
          .read(hooksServiceProvider)
          .createHook(
            siteId,
            type: result.type,
            event: result.event,
            data: {_notificationTypes[result.type]!: result.target},
          ),
      successMessage: 'Notification created',
    );
    if (ok) ref.invalidate(hooksProvider(siteId));
  }

  Future<void> _enableHook(
    BuildContext context,
    WidgetRef ref,
    NetlifyHook hook,
  ) async {
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.hooks,
      action: () => ref.read(hooksServiceProvider).enableHook(hook.id),
      successMessage: 'Notification re-enabled',
    );
    if (ok) ref.invalidate(hooksProvider(siteId));
  }

  Future<void> _deleteHook(
    BuildContext context,
    WidgetRef ref,
    NetlifyHook hook,
  ) async {
    if (!await confirmAction(
      context,
      title: 'Delete notification',
      message: 'Delete this ${hook.type ?? ''} notification?',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.hooks,
      action: () => ref.read(hooksServiceProvider).deleteHook(hook.id),
      successMessage: 'Notification deleted',
    );
    if (ok) ref.invalidate(hooksProvider(siteId));
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primaryColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BuildHookCard extends StatelessWidget {
  final NetlifyBuildHook hook;
  final VoidCallback onTrigger;
  final VoidCallback onDelete;

  const _BuildHookCard({
    required this.hook,
    required this.onTrigger,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hook.title ?? 'Untitled hook',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.call_split,
                        size: 14,
                        color: Colors.white38,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        hook.branch ?? 'default branch',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  if (hook.url != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      hook.url!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white24,
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Trigger build',
              onPressed: onTrigger,
              icon: const Icon(
                Icons.play_circle_fill,
                color: AppTheme.primaryColor,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Build hook actions',
              icon: const Icon(Icons.more_vert, color: Colors.white38),
              onSelected: (action) {
                if (action == 'copy' && hook.url != null) {
                  copyToClipboard(context, hook.url!, label: 'Hook URL copied');
                } else if (action == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (_) => [
                menuItem('copy', Icons.copy, 'Copy URL'),
                menuItem(
                  'delete',
                  Icons.delete_outline,
                  'Delete',
                  color: AppTheme.errorColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final NetlifyHook hook;
  final VoidCallback onEnable;
  final VoidCallback onDelete;

  const _NotificationCard({
    required this.hook,
    required this.onEnable,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = hook.disabled != true;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                hook.type == 'email' ? Icons.email : Icons.webhook,
                color: AppTheme.primaryColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _humanize(hook.event ?? hook.type ?? 'Unknown'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    [hook.type, hook.target].whereType<String>().join(' → '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (enabled)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Active',
                  style: TextStyle(
                    color: AppTheme.successColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              TextButton(
                onPressed: onEnable,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.warningColor,
                ),
                child: const Text('Disabled · Re-enable'),
              ),
            IconButton(
              tooltip: 'Delete notification',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, color: Colors.white38),
            ),
          ],
        ),
      ),
    );
  }
}

String _humanize(String value) {
  final words = value.replaceAll('_', ' ');
  return words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);
}

class _BuildHookDialog extends StatefulWidget {
  final String? defaultBranch;

  const _BuildHookDialog({this.defaultBranch});

  @override
  State<_BuildHookDialog> createState() => _BuildHookDialogState();
}

class _BuildHookDialogState extends State<_BuildHookDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  late final _branchController = TextEditingController(
    text: widget.defaultBranch ?? 'main',
  );

  @override
  void dispose() {
    _titleController.dispose();
    _branchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New build hook'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _titleController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. CMS publish',
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _branchController,
              decoration: const InputDecoration(labelText: 'Branch to build'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Branch is required' : null,
            ),
          ],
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
            Navigator.pop(context, (
              _titleController.text.trim(),
              _branchController.text.trim(),
            ));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _NotificationInput {
  final String type;
  final String event;
  final String target;

  _NotificationInput(this.type, this.event, this.target);
}

/// Picks a notification type and event from `/hooks/types`.
class _NotificationDialog extends ConsumerStatefulWidget {
  const _NotificationDialog();

  @override
  ConsumerState<_NotificationDialog> createState() =>
      _NotificationDialogState();
}

class _NotificationDialogState extends ConsumerState<_NotificationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _targetController = TextEditingController();
  String _type = 'email';
  String? _event;

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typesAsync = ref.watch(hookTypesProvider);
    return AlertDialog(
      title: const Text('New notification'),
      content: typesAsync.when(
        loading: () => const SizedBox(
          height: 80,
          child: Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor),
          ),
        ),
        error: (err, _) => Text(
          'Could not load notification types: $err',
          style: const TextStyle(color: AppTheme.errorColor),
        ),
        data: (types) {
          final available = types
              .where((t) => _notificationTypes.containsKey(t.name))
              .toList();
          final events =
              available.where((t) => t.name == _type).firstOrNull?.events ??
              const <String>[];
          if (!events.contains(_event)) _event = events.firstOrNull;
          final isEmail = _type == 'email';
          return Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: available
                        .map(
                          (t) => DropdownMenuItem(
                            value: t.name,
                            child: Text(_humanize(t.name)),
                          ),
                        )
                        .toList(),
                    onChanged: (t) => setState(() => _type = t ?? _type),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_type),
                    initialValue: _event,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Event'),
                    items: events
                        .map(
                          (e) => DropdownMenuItem(
                            value: e,
                            child: Text(_humanize(e)),
                          ),
                        )
                        .toList(),
                    onChanged: (e) => setState(() => _event = e),
                    validator: (e) => e == null ? 'Pick an event' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _targetController,
                    keyboardType: isEmail
                        ? TextInputType.emailAddress
                        : TextInputType.url,
                    decoration: InputDecoration(
                      labelText: isEmail
                          ? 'Email address'
                          : _type == 'slack'
                          ? 'Slack incoming webhook URL'
                          : 'Webhook URL',
                    ),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Required';
                      if (isEmail && !value.contains('@')) {
                        return 'Enter a valid email';
                      }
                      if (!isEmail && !value.startsWith('https://')) {
                        return 'Enter an https:// URL';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: typesAsync.hasValue
              ? () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    _NotificationInput(
                      _type,
                      _event!,
                      _targetController.text.trim(),
                    ),
                  );
                }
              : null,
          child: const Text('Create'),
        ),
      ],
    );
  }
}
