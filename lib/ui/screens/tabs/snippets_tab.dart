import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/snippets/snippets_provider.dart';
import '../../widgets/common_widgets.dart';

class SnippetsTab extends ConsumerWidget {
  final String siteId;

  const SnippetsTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snippetsAsync = ref.watch(snippetsProvider(siteId));

    return snippetsAsync.when(
      loading: () => const LoadingWidget(message: 'Loading snippets...'),
      error: (err, _) => ErrorDisplay(
        message: err.toString(),
        onRetry: () => ref.invalidate(snippetsProvider(siteId)),
      ),
      data: (snippets) {
        if (snippets.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.code,
            title: 'No snippets found',
            subtitle: 'Add script injection snippets in the Netlify dashboard',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(snippetsProvider(siteId)),
          color: AppTheme.primaryColor,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snippets.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: AdaptiveBanner(),
                );
              }
              final snippet = snippets[index - 1];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.code,
                      color: AppTheme.primaryColor,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    snippet.title ?? 'Untitled Snippet',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: snippet.goal != null
                      ? Text(
                          snippet.goal!,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 12,
                          ),
                        )
                      : null,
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
                    if (snippet.generalPosition != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Text(
                            'Position: ',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            snippet.generalPosition == 0
                                ? 'Before </head>'
                                : 'Before </body>',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
