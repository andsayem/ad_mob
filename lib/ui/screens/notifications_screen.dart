import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/widgets/adaptive_banner.dart';
import '../../features/notifications/notification_actions.dart';
import '../../features/notifications/notification_models.dart';
import '../../features/notifications/notifications_provider.dart';
import '../widgets/action_helpers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/notification_permission_card.dart';

enum _Filter { all, unread, failures }

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  _Filter _filter = _Filter.all;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final inbox = ref.read(notificationInboxProvider.notifier);
      inbox.refresh();
      inbox.check(ifStale: true);
    });
  }

  bool _matches(AppNotification item) => switch (_filter) {
    _Filter.all => true,
    _Filter.unread => !item.read,
    _Filter.failures => item.kind == NotificationType.deployFailed,
  };

  Future<void> _confirmClear() async {
    final confirmed = await confirmAction(
      context,
      title: 'Clear notifications',
      message: 'Remove every notification from this list?',
      confirmLabel: 'Clear',
    );
    if (confirmed) {
      await ref.read(notificationInboxProvider.notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(notificationInboxProvider);
    final unread = ref.watch(unreadNotificationCountProvider);
    final visible = items.where(_matches).toList();

    final rows = <Widget>[
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: AdaptiveBanner(),
      ),
      const NotificationPermissionCard(),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 8,
          children: [
            for (final filter in _Filter.values)
              ChoiceChip(
                label: Text(switch (filter) {
                  _Filter.all => 'All',
                  _Filter.unread => unread > 0 ? 'Unread ($unread)' : 'Unread',
                  _Filter.failures => 'Failures',
                }),
                selected: _filter == filter,
                onSelected: (_) => setState(() => _filter = filter),
              ),
          ],
        ),
      ),
    ];

    String? lastDay;
    for (final item in visible) {
      final day = _dayLabel(item.createdAt);
      if (day != lastDay) {
        lastDay = day;
        rows.add(_DayHeader(day));
      }
      rows.add(_NotificationTile(key: ValueKey(item.id), item: item));
    }

    return Scaffold(
      appBar: GradientAppBar(
        title: 'Notifications',
        showBackButton: true,
        actions: [
          if (unread > 0)
            IconButton(
              tooltip: 'Mark all as read',
              icon: const Icon(Icons.done_all_rounded, color: Colors.white70),
              onPressed: () =>
                  ref.read(notificationInboxProvider.notifier).markAllRead(),
            ),
          IconButton(
            tooltip: 'Notification settings',
            icon: const Icon(Icons.tune_rounded, color: Colors.white70),
            onPressed: () => context.push('/notifications/settings'),
          ),
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert, color: Colors.white70),
            enabled: items.isNotEmpty,
            onSelected: (_) => _confirmClear(),
            itemBuilder: (_) => [
              menuItem(
                'clear',
                Icons.delete_sweep_outlined,
                'Clear all',
                color: AppTheme.errorColor,
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(notificationInboxProvider.notifier).check(),
        color: AppTheme.primaryColor,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            ...rows,
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: _EmptyInbox(filtered: items.isNotEmpty),
              ),
          ],
        ),
      ),
    );
  }
}

String _dayLabel(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final days = today.difference(day).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return DateFormat.MMMd().format(date);
}

String _timeLabel(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return DateFormat.jm().format(date);
}

class _DayHeader extends StatelessWidget {
  const _DayHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox({required this.filtered});

  final bool filtered;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Icon(
          Icons.notifications_none_rounded,
          size: 56,
          color: Colors.white24,
        ),
        const SizedBox(height: 12),
        Text(
          filtered ? 'Nothing here' : 'No notifications yet',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          filtered
              ? 'Try another filter'
              : 'Deploy updates for your sites will show up here',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white38, fontSize: 13),
        ),
      ],
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({super.key, required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = actionsFor(item);
    final isDigest = item.type == 'digest';
    return Dismissible(
      key: ValueKey('dismiss-${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppTheme.errorColor.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: AppTheme.errorColor),
      ),
      onDismissed: (_) =>
          ref.read(notificationInboxProvider.notifier).remove(item.id),
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context, ref),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: item.color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.icon, color: item.color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: item.read
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.body,
                            maxLines: isDigest ? 12 : 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _timeLabel(item.createdAt),
                            style: const TextStyle(
                              color: Colors.white30,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!item.read)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(left: 8, top: 4),
                        decoration: const BoxDecoration(
                          color: AppTheme.primaryColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                if (actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 44),
                    child: Wrap(
                      spacing: 4,
                      children: [
                        for (final action in actions)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed: () => performNotificationAction(
                              context,
                              ref,
                              item,
                              action.id,
                            ),
                            icon: Icon(action.icon, size: 16),
                            label: Text(
                              action.label,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref) {
    ref.read(notificationInboxProvider.notifier).markRead(item.id);
    final location = notificationLocation(item);
    if (location != null) context.push(location);
  }
}
