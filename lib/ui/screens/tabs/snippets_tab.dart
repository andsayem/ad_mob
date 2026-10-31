import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/snippets/models/snippet_model.dart';
import '../../../features/snippets/snippets_provider.dart';
import '../../widgets/action_helpers.dart';
import '../../widgets/common_widgets.dart';
import '../../../features/rewards/pro_feature.dart';

class SnippetsTab extends ConsumerWidget {
  final String siteId;

  const SnippetsTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snippetsAsync = ref.watch(snippetsProvider(siteId));

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: AddFab(
        label: 'Add snippet',
        onPressed: () => _showEditor(context, ref),
      ),
      body: snippetsAsync.when(
        loading: () => const LoadingWidget(message: 'Loading snippets...'),
        error: (err, _) => ErrorDisplay(
          message: err.toString(),
          onRetry: () => ref.invalidate(snippetsProvider(siteId)),
        ),
        data: (snippets) {
          if (snippets.isEmpty) {
            return const BannerAbove(
              child: EmptyStateWidget(
                icon: Icons.code,
                title: 'No snippets found',
                subtitle:
                    'Tap "Add snippet" to inject a script into every page',
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(snippetsProvider(siteId)),
            color: AppTheme.primaryColor,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: snippets.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: AdaptiveBanner(),
                  );
                }
                final snippet = snippets[index - 1];
                return _SnippetCard(
                  snippet: snippet,
                  onEdit: () => _showEditor(context, ref, snippet: snippet),
                  onDelete: () => _delete(context, ref, snippet),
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
    NetlifySnippet? snippet,
  }) async {
    final result = await showDialog<_SnippetInput>(
      context: context,
      builder: (_) => _SnippetDialog(snippet: snippet),
    );
    if (result == null || !context.mounted) return;

    final service = ref.read(snippetsServiceProvider);
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.snippets,
      action: () => snippet?.id == null
          ? service.createSnippet(
              siteId,
              title: result.title,
              content: result.content,
              position: result.position,
            )
          : service.updateSnippet(
              siteId,
              snippet!.id!,
              title: result.title,
              content: result.content,
              position: result.position,
            ),
      successMessage: snippet == null ? 'Snippet created' : 'Snippet updated',
    );
    if (ok) ref.invalidate(snippetsProvider(siteId));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    NetlifySnippet snippet,
  ) async {
    if (snippet.id == null) return;
    if (!await confirmAction(
      context,
      title: 'Delete snippet',
      message: 'Delete "${snippet.title ?? 'Untitled Snippet'}"?',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.snippets,
      action: () =>
          ref.read(snippetsServiceProvider).deleteSnippet(siteId, snippet.id!),
      successMessage: 'Snippet deleted',
    );
    if (ok) ref.invalidate(snippetsProvider(siteId));
  }
}

class _SnippetCard extends StatelessWidget {
  final NetlifySnippet snippet;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SnippetCard({
    required this.snippet,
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
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.code, color: AppTheme.primaryColor, size: 20),
        ),
        title: Text(
          snippet.title ?? 'Untitled Snippet',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.white,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          _positionLabel(snippet.generalPosition),
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Snippet actions',
          icon: const Icon(Icons.more_vert, color: Colors.white38),
          onSelected: (action) => action == 'edit' ? onEdit() : onDelete(),
          itemBuilder: (_) => [
            menuItem('edit', Icons.edit, 'Edit'),
            menuItem(
              'delete',
              Icons.delete_outline,
              'Delete',
              color: AppTheme.errorColor,
            ),
          ],
        ),
        children: [
          if (snippet.generalContent != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                snippet.generalContent!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: AppTheme.accentColor,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _positionLabel(String? position) =>
    position == 'head' ? 'Inserted before </head>' : 'Inserted before </body>';

class _SnippetInput {
  final String title;
  final String content;
  final String position;

  _SnippetInput(this.title, this.content, this.position);
}

class _SnippetDialog extends StatefulWidget {
  final NetlifySnippet? snippet;

  const _SnippetDialog({this.snippet});

  @override
  State<_SnippetDialog> createState() => _SnippetDialogState();
}

class _SnippetDialogState extends State<_SnippetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.snippet?.title ?? '',
  );
  late final _contentController = TextEditingController(
    text: widget.snippet?.generalContent ?? '',
  );
  late String _position = widget.snippet?.generalPosition == 'head'
      ? 'head'
      : 'footer';

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.snippet == null ? 'New snippet' : 'Edit snippet'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                autofocus: widget.snippet == null,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _position,
                decoration: const InputDecoration(labelText: 'Insert'),
                items: const [
                  DropdownMenuItem(
                    value: 'head',
                    child: Text('Before </head>'),
                  ),
                  DropdownMenuItem(
                    value: 'footer',
                    child: Text('Before </body>'),
                  ),
                ],
                onChanged: (p) => setState(() => _position = p ?? _position),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _contentController,
                minLines: 4,
                maxLines: 10,
                decoration: const InputDecoration(
                  labelText: 'HTML',
                  hintText: '<script>...</script>',
                  alignLabelWithHint: true,
                ),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Content is required' : null,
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
              _SnippetInput(
                _titleController.text.trim(),
                _contentController.text,
                _position,
              ),
            );
          },
          child: Text(widget.snippet == null ? 'Create' : 'Save'),
        ),
      ],
    );
  }
}
