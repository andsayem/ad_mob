import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/adaptive_banner.dart';
import '../../../features/env/env_provider.dart';
import '../../widgets/common_widgets.dart';

class EnvTab extends ConsumerWidget {
  final String siteId;

  const EnvTab({super.key, required this.siteId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envAsync = ref.watch(envVarsProvider(siteId));

    return envAsync.when(
      loading: () =>
          const LoadingWidget(message: 'Loading environment variables...'),
      error: (err, _) => ErrorDisplay(
        message: err.toString(),
        onRetry: () => ref.invalidate(envVarsProvider(siteId)),
      ),
      data: (envVars) {
        if (envVars.isEmpty) {
          return const EmptyStateWidget(
            icon: Icons.vpn_key_off,
            title: 'No environment variables',
            subtitle: 'Add environment variables in the Netlify dashboard',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(envVarsProvider(siteId)),
          color: AppTheme.primaryColor,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: envVars.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: AdaptiveBanner(),
                );
              }
              final envVar = envVars[index - 1];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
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
                  children: envVar.values.map((val) {
                    return Padding(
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
                    );
                  }).toList(),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
