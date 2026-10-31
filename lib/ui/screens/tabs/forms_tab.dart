import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/forms/forms_provider.dart';
import '../../../features/forms/models/form_model.dart';
import '../../../features/forms/models/submission_model.dart';
import '../../widgets/action_helpers.dart';
import '../../widgets/common_widgets.dart';
import '../../../features/rewards/pro_feature.dart';

class FormsTab extends ConsumerWidget {
  final String siteId;

  const FormsTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formsAsync = ref.watch(formsProvider(siteId));

    return formsAsync.when(
      loading: () => const LoadingWidget(message: 'Loading forms...'),
      error: (err, _) => ErrorDisplay(
        message: err.toString(),
        onRetry: () => ref.invalidate(formsProvider(siteId)),
      ),
      data: (forms) {
        if (forms.isEmpty) {
          return const BannerAbove(
            child: EmptyStateWidget(
              icon: Icons.dynamic_form,
              title: 'No forms found',
              subtitle: 'Add Netlify Forms to your site to manage submissions',
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(formsProvider(siteId)),
          color: AppTheme.primaryColor,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: forms.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: AdaptiveBanner(),
                );
              }
              final form = forms[index - 1];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SubmissionsScreen(form: form),
                    ),
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.article,
                      color: AppTheme.primaryColor,
                      size: 22,
                    ),
                  ),
                  title: Text(
                    form.name ?? 'Unnamed Form',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(
                        '${form.submissionCount ?? 0} submissions',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 13,
                        ),
                      ),
                      if (form.createdAt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Created: ${_formatDate(form.createdAt!)}',
                          style: const TextStyle(
                            color: Colors.white24,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Form actions',
                    icon: const Icon(Icons.more_vert, color: Colors.white38),
                    onSelected: (_) => _deleteForm(context, ref, form),
                    itemBuilder: (_) => [
                      menuItem(
                        'delete',
                        Icons.delete_outline,
                        'Delete form',
                        color: AppTheme.errorColor,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _deleteForm(
    BuildContext context,
    WidgetRef ref,
    NetlifyForm form,
  ) async {
    if (!await confirmAction(
      context,
      title: 'Delete form',
      message:
          'Delete "${form.name ?? 'this form'}" and all ${form.submissionCount ?? 0} of its submissions? This cannot be undone.',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.forms,
      action: () => ref.read(formsServiceProvider).deleteForm(siteId, form.id),
      successMessage: 'Form deleted',
    );
    if (ok) ref.invalidate(formsProvider(siteId));
  }
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day}/${local.month}/${local.year} ${local.hour}:${local.minute.toString().padLeft(2, '0')}';
}

class SubmissionsScreen extends ConsumerWidget {
  final NetlifyForm form;

  const SubmissionsScreen({super.key, required this.form});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final submissionsAsync = ref.watch(submissionsProvider(form.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(form.name ?? 'Submissions'),
        backgroundColor: AppTheme.surfaceColor,
      ),
      body: submissionsAsync.when(
        loading: () => const LoadingWidget(message: 'Loading submissions...'),
        error: (err, _) => ErrorDisplay(
          message: err.toString(),
          onRetry: () => ref.invalidate(submissionsProvider(form.id)),
        ),
        data: (submissions) {
          if (submissions.isEmpty) {
            return const BannerAbove(
              child: EmptyStateWidget(
                icon: Icons.inbox,
                title: 'No submissions yet',
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(submissionsProvider(form.id)),
            color: AppTheme.primaryColor,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: submissions.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: AdaptiveBanner(),
                  );
                }
                final submission = submissions[index - 1];
                return _SubmissionCard(
                  submission: submission,
                  onDelete: () => _delete(context, ref, submission),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    NetlifySubmission submission,
  ) async {
    if (!await confirmAction(
      context,
      title: 'Delete submission',
      message: 'Permanently delete this submission?',
    )) {
      return;
    }
    if (!context.mounted) return;
    final ok = await runProAction(
      context,
      ref,
      feature: ProFeature.forms,
      action: () =>
          ref.read(formsServiceProvider).deleteSubmission(submission.id),
      successMessage: 'Submission deleted',
    );
    if (ok) {
      ref.invalidate(submissionsProvider(form.id));
      if (form.siteId != null) ref.invalidate(formsProvider(form.siteId!));
    }
  }
}

class _SubmissionCard extends StatelessWidget {
  final NetlifySubmission submission;
  final VoidCallback onDelete;

  const _SubmissionCard({required this.submission, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final fields = submission.fields;
    final title =
        submission.name ??
        submission.email ??
        (submission.number != null ? '#${submission.number}' : 'Submission');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.only(left: 16, right: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          [
            if (submission.createdAt != null)
              _formatDate(submission.createdAt!),
            if (submission.summary != null) submission.summary!,
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        trailing: IconButton(
          tooltip: 'Delete submission',
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline, color: Colors.white38),
        ),
        children: fields.entries.map((e) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 100,
                  child: Text(
                    e.key,
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    e.value,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
