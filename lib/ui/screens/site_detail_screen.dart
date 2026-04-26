import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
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
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(siteName),
          backgroundColor: AppTheme.surfaceColor,
          leading: const BackButton(),
          bottom: const TabBar(
            tabs: tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
          ),
          actions: [
            IconButton(
            icon: const Icon(Icons.settings, color: Colors.white70),
            // settings
            onPressed: () => context.push('/settings'),
          ),
          ],
        ),
        body: TabBarView(children: tabViews),
      ),
    );
  }
}
