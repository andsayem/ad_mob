import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/forms/forms_provider.dart';
import '../../widgets/common_widgets.dart';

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
          return const EmptyStateWidget(
            icon: Icons.dynamic_form,
            title: 'No forms found',
            subtitle: 'Add Netlify Forms to your site to manage submissions',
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
                  contentPadding: const EdgeInsets.all(16),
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
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.accentColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${form.submissionCount ?? 0}',
                      style: const TextStyle(
                        color: AppTheme.accentColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
