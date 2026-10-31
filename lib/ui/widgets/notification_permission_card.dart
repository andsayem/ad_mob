import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../features/notifications/notification_bridge.dart';

const _dismissedKey = 'notification_permission_dismissed';

/// Asks for the notification permission where its value is obvious, instead
/// of with a system prompt at launch. "Not now" hides it for good; the choice
/// can still be changed from the notification settings.
class NotificationPermissionCard extends StatefulWidget {
  const NotificationPermissionCard({super.key});

  @override
  State<NotificationPermissionCard> createState() =>
      _NotificationPermissionCardState();
}

class _NotificationPermissionCardState extends State<NotificationPermissionCard>
    with WidgetsBindingObserver {
  bool _visible = false;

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    if (!NotificationBridge.isSupported) return;
    final prefs = await SharedPreferences.getInstance();
    final enabled = await NotificationBridge.alertsEnabled();
    if (!mounted) return;
    setState(() => _visible = !enabled && prefs.getBool(_dismissedKey) != true);
  }

  Future<void> _dismiss() async {
    setState(() => _visible = false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dismissedKey, true);
  }

  Future<void> _turnOn() async {
    final granted = await NotificationBridge.requestPermission();
    if (!mounted) return;
    if (granted) {
      setState(() => _visible = false);
    } else {
      // Android stops showing the prompt after it is declined twice.
      await NotificationBridge.openSystemSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  color: AppTheme.primaryColor,
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Know when a deploy fails',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text(
                'Allow alerts on this device, even with the app closed. You '
                'choose exactly which ones in settings.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _dismiss,
                  child: const Text(
                    'Not now',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
                TextButton(onPressed: _turnOn, child: const Text('Turn on')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
