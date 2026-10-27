import 'package:flutter/material.dart';

import '../../core/home_widget_bridge.dart';
import '../../core/theme.dart';

/// Settings card for the home-screen monitoring widgets: lists the widgets
/// the user has placed, lets them change each widget's sites, and adds new
/// ones (on launchers that support pinning). Android only.
class HomeWidgetsCard extends StatefulWidget {
  const HomeWidgetsCard({super.key});

  @override
  State<HomeWidgetsCard> createState() => _HomeWidgetsCardState();
}

class _HomeWidgetsCardState extends State<HomeWidgetsCard>
    with WidgetsBindingObserver {
  List<HomeWidgetInfo> _widgets = const [];
  bool _canPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The launcher dialog and the site picker are separate activities, so the
  // list is re-read whenever the app comes back to the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final widgets = await HomeWidgetBridge.listWidgets();
    final canPin = await HomeWidgetBridge.canPinWidgets();
    if (!mounted) return;
    setState(() {
      _widgets = widgets;
      _canPin = canPin;
    });
  }

  Future<void> _add({required bool overview}) async {
    final ok = await HomeWidgetBridge.pinWidget(overview: overview);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Long-press your home screen → Widgets → Netlify Manager',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.widgets_rounded,
                  color: AppTheme.primaryColor,
                  size: 22,
                ),
                SizedBox(width: 8),
                Text(
                  'Home screen widgets',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Monitor deploys from your home screen. Add as many widgets as '
              'you like and point each one at different sites.',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (_widgets.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No widgets on your home screen yet.',
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
              )
            else
              for (final w in _widgets)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    w.isOverview
                        ? Icons.view_list_rounded
                        : Icons.monitor_heart_outlined,
                    color: Colors.white70,
                  ),
                  title: Text(
                    w.isOverview ? 'Sites overview' : 'Site status',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  subtitle: Text(
                    w.siteNames.isEmpty
                        ? 'Not set up yet'
                        : w.siteNames.join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: w.siteNames.isEmpty
                          ? AppTheme.warningColor
                          : Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: () => HomeWidgetBridge.configure(w.id),
                    child: Text(w.siteNames.isEmpty ? 'Set up' : 'Change'),
                  ),
                ),
            const SizedBox(height: 4),
            if (_canPin)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _add(overview: false),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Site status'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _add(overview: true),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Overview'),
                    ),
                  ),
                ],
              )
            else
              const Text(
                'To add one: long-press your home screen → Widgets → '
                'Netlify Manager.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
