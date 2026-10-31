import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/env/env_provider.dart';
import '../../../features/env/models/env_model.dart';
import '../../widgets/action_helpers.dart';
import '../../widgets/common_widgets.dart';
import '../../../features/rewards/pro_feature.dart';

class EnvTab extends ConsumerWidget {
  final String siteId;

  const EnvTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envAsync = ref.watch(envVarsProvider(siteId));

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: AddFab(
        label: 'Add variable',
        onPressed: () => _showEditor(context, ref),
      ),
      body: envAsync.when(
        loading: () =>
            const LoadingWidget(message: 'Loading environment variables...'),
        error: (err, _) => ErrorDisplay(
          message: err.toString(),
          onRetry: () => ref.invalidate(envVarsProvider(siteId)),
        ),
        data: (envVars) {
          if (envVars.isEmpty) {
            return const BannerAbove(
              child: EmptyStateWidget(
                icon: Icons.vpn_key_off,
                title: 'No environment variables',
                subtitle: 'Tap "Add variable" to create one',
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(envVarsProvider(siteId)),
            color: AppTheme.primaryColor,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: envVars.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: AdaptiveBanner(),
                  );
                }
                final envVar = envVars[index - 1];
                return _EnvVarCard(
                  envVar: envVar,
                  onEdit: () => _showEditor(context, ref, envVar: envVar),
                  onDelete: () => _delete(context, ref, envVar),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _showEditor(
    BuildContext context,
    WidgetRef ref, {
    NetlifyEnvVar? envVar,
  }) async {
    final result = await showDialog<_EnvVarInput>(
      context: context,
      builder: (_) => _EnvVarDialog(envVar: envVar),
    );
    if (result == null || !context.mounted) return;

    final service = ref.read(envServiceProvider);
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.envVars,
      action: () async {
        final accountId = await ref.read(siteAccountIdProvider(siteId).future);
        if (envVar == null) {
          await service.createEnvVar(
            accountId,
            siteId,
            key: result.key,
            value: result.value,
            context: result.context,
          );
        } else {
          await service.setEnvVarValue(
            accountId,
            siteId,
            envVar: envVar,
            value: result.value,
            context: result.context,
          );
        }
      },
      successMessage: envVar == null
          ? 'Variable ${result.key} created'
          : 'Variable ${result.key} updated',
    );
    if (ok) ref.invalidate(envVarsProvider(siteId));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    NetlifyEnvVar envVar,
  ) async {
    if (!await confirmAction(
      context,
      title: 'Delete variable',
      message:
          'Delete ${envVar.key} and all of its values? Builds that rely on it may fail.',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.envVars,
      action: () async {
        final accountId = await ref.read(siteAccountIdProvider(siteId).future);
        await ref
            .read(envServiceProvider)
            .deleteEnvVar(accountId, siteId, envVar.key);
      },
      successMessage: 'Variable ${envVar.key} deleted',
    );
    if (ok) ref.invalidate(envVarsProvider(siteId));
  }
}

class _EnvVarCard extends StatelessWidget {
  final NetlifyEnvVar envVar;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EnvVarCard({
    required this.envVar,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.only(left: 16, right: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: const Icon(
          Icons.vpn_key,
          color: AppTheme.primaryColor,
          size: 20,
        ),
        title: Text(
          envVar.key,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        subtitle: Text(
          '${envVar.values.length} value(s)',
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Variable actions',
          icon: const Icon(Icons.more_vert, color: Colors.white38),
          onSelected: (action) {
            switch (action) {
              case 'edit':
                onEdit();
              case 'copy':
                copyToClipboard(context, envVar.key, label: 'Key copied');
              case 'delete':
                onDelete();
            }
          },
          itemBuilder: (_) => [
            menuItem('edit', Icons.edit, 'Set value'),
            menuItem('copy', Icons.copy, 'Copy key'),
            menuItem(
              'delete',
              Icons.delete_outline,
              'Delete',
              color: AppTheme.errorColor,
            ),
          ],
        ),
        children: envVar.values.map((val) {
          return InkWell(
            onTap: val.value == null
                ? null
                : () => copyToClipboard(
                    context,
                    val.value!,
                    label: 'Value copied',
                  ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (val.context != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        val.context!,
                        style: const TextStyle(
                          color: AppTheme.primaryColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      val.value ?? '••••••••',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _EnvVarInput {
  final String key;
  final String value;
  final String context;

  _EnvVarInput(this.key, this.value, this.context);
}

/// Creates a variable, or sets one context's value when [envVar] is given.
class _EnvVarDialog extends StatefulWidget {
  final NetlifyEnvVar? envVar;

  const _EnvVarDialog({this.envVar});

  @override
  State<_EnvVarDialog> createState() => _EnvVarDialogState();
}

class _EnvVarDialogState extends State<_EnvVarDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _keyController;
  late final TextEditingController _valueController;
  late String _context;

  bool get _isEdit => widget.envVar != null;

  @override
  void initState() {
    super.initState();
    final first = widget.envVar?.values.firstOrNull;
    _context = envContexts.contains(first?.context) ? first!.context! : 'all';
    _keyController = TextEditingController(text: widget.envVar?.key ?? '');
    _valueController = TextEditingController(text: _valueFor(_context));
  }

  String _valueFor(String context) {
    return widget.envVar?.values
            .where((v) => v.context == context)
            .firstOrNull
            ?.value ??
        '';
  }

  @override
  void dispose() {
    _keyController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Set value' : 'New variable'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _keyController,
                enabled: !_isEdit,
                autofocus: !_isEdit,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Key'),
                style: const TextStyle(fontFamily: 'monospace'),
                validator: (v) {
                  final key = v?.trim() ?? '';
                  if (key.isEmpty) return 'Key is required';
                  if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(key)) {
                    return 'Use letters, digits and underscores';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _context,
                decoration: const InputDecoration(labelText: 'Deploy context'),
                items: envContexts
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (c) {
                  if (c == null) return;
                  setState(() {
                    _context = c;
                    if (_isEdit) _valueController.text = _valueFor(c);
                  });
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _valueController,
                autofocus: _isEdit,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(labelText: 'Value'),
                style: const TextStyle(fontFamily: 'monospace'),
                validator: (v) =>
                    (v ?? '').isEmpty ? 'Value is required' : null,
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
              _EnvVarInput(
                _keyController.text.trim(),
                _valueController.text,
                _context,
              ),
            );
          },
          child: Text(_isEdit ? 'Save' : 'Create'),
        ),
      ],
    );
  }
}
