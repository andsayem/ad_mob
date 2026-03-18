import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../subscription/subscription_provider.dart';
import 'tabs/overview_tab.dart';
import 'tabs/deploys_tab.dart';
import 'tabs/env_tab.dart';
import 'tabs/forms_tab.dart';
import 'tabs/hooks_tab.dart';
import 'tabs/snippets_tab.dart';

class SiteDetailScreen extends ConsumerWidget {
  final String siteId;
  final String siteName;

  const SiteDetailScreen({
    super.key,
    required this.siteId,
    required this.siteName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium = ref.watch(isPremiumProvider);

    const tabs = <Tab>[
      Tab(text: 'Overview'),
      Tab(text: 'Deploys'),
      Tab(text: 'Env'),
      Tab(text: 'Forms'),
      Tab(text: 'Hooks'),
      Tab(text: 'Snippets'),
    ];

    final tabViews = <Widget>[
      OverviewTab(siteId: siteId),
      DeploysTab(siteId: siteId),
      EnvTab(siteId: siteId),
      FormsTab(siteId: siteId),
      HooksTab(siteId: siteId),
      SnippetsTab(siteId: siteId),
    ];

    return DefaultTabController(
      length: tabs.length, // always 6
      child: Scaffold(
        appBar: AppBar(
          title: Text(siteName),
          backgroundColor: AppTheme.surfaceColor,
          leading: const BackButton(),
          actions: [
            if (!isPremium)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton.icon(
                  onPressed: () => context.push('/subscription'),
                  icon: const Icon(Icons.workspace_premium,
                      color: Colors.amber, size: 18),
                  label: const Text('Pro',
                      style: TextStyle(
                          color: Colors.amber, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
          bottom: const TabBar(
            tabs: tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
          ),
        ),
        body: TabBarView(children: tabViews),
      ),
    );
  }
}
