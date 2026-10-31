import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import 'tabs/dashboard_tab.dart';
import 'tabs/overview_tab.dart';
import 'tabs/deploys_tab.dart';
import 'tabs/forms_tab.dart';

class SiteDetailScreen extends ConsumerStatefulWidget {
  final String siteId;
  final String siteName;

  /// Opens on the deploys tab, for links from notifications.
  final bool openDeploys;

  /// Opens the forms page on top, for links from notifications.
  final bool openForms;

  const SiteDetailScreen({
    super.key,
    required this.siteId,
    required this.siteName,
    this.openDeploys = false,
    this.openForms = false,
  });

  @override
  ConsumerState<SiteDetailScreen> createState() => _SiteDetailScreenState();
}

class _SiteDetailScreenState extends ConsumerState<SiteDetailScreen> {
  static const _deploysTab = 2;

  late int _selectedIndex = widget.openDeploys ? _deploysTab : 0;

  /// Tabs are built on first visit only. An IndexedStack otherwise builds all
  /// of them up front, so every hidden tab requested its own banner ad the
  /// moment the screen opened.
  late final Set<int> _visitedTabs = {_selectedIndex};

  @override
  void initState() {
    super.initState();
    if (widget.openForms) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SiteSectionPage(
              title: 'Forms',
              child: FormsTab(siteId: widget.siteId),
            ),
          ),
        );
      });
    }
  }

  static const _navItems = [
    _NavItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    _NavItem(icon: Icons.bar_chart_rounded, label: 'Overview'),
    _NavItem(icon: Icons.rocket_launch_rounded, label: 'Deploys'),
    _NavItem(icon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardTab(siteId: widget.siteId),
      OverviewTab(siteId: widget.siteId),
      DeploysTab(siteId: widget.siteId),
    ];
    final children = [
      for (var i = 0; i < pages.length; i++)
        _visitedTabs.contains(i) ? pages[i] : const SizedBox.shrink(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.siteName),
        backgroundColor: AppTheme.surfaceColor,
        leading: const BackButton(),
      ),
      body: IndexedStack(index: _selectedIndex, children: children),
      bottomNavigationBar: _BottomButtonBar(
        items: _navItems,
        selectedIndex: _selectedIndex,
        onTap: (index) {
          if (index == 3) {
            context.push('/settings');
          } else {
            setState(() {
              _selectedIndex = index;
              _visitedTabs.add(index);
            });
          }
        },
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;

  const _NavItem({required this.icon, required this.label});
}

class _BottomButtonBar extends StatelessWidget {
  final List<_NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const _BottomButtonBar({
    required this.items,
    required this.selectedIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        border: const Border(top: BorderSide(color: Colors.white10, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = index == selectedIndex;
              final isSettings = index == items.length - 1;

              return Expanded(
                child: GestureDetector(
                  onTap: () => onTap(index),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppTheme.primaryColor.withOpacity(0.15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 22,
                          color: isSelected
                              ? AppTheme.primaryColor
                              : isSettings
                              ? Colors.white38
                              : Colors.white38,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isSelected
                                ? AppTheme.primaryColor
                                : Colors.white38,
                          ),
                        ),
                        if (isSelected)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            width: 20,
                            height: 3,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
