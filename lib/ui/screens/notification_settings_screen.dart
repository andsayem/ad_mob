import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme.dart';
import '../../core/widgets/pro_gate_popup.dart';
import '../../features/account/account_provider.dart';
import '../../features/notifications/notification_bridge.dart';
import '../../features/notifications/notification_models.dart';
import '../../features/notifications/notifications_provider.dart';
import '../widgets/action_helpers.dart';
import '../widgets/common_widgets.dart';

const _gold = Color(0xFFFFD700);

/// Which notifications to get, how, and how often.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const GradientAppBar(
        title: 'Notification settings',
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _DeviceAlertsCard(),
          _TypesCard(),
          _EmailCard(),
          _SitesCard(),
          _ScheduleCard(),
          _TestCard(),
        ],
      ),
    );
  }
}

class _ProBadge extends StatelessWidget {
  const _ProBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'PRO',
        style: TextStyle(
          color: _gold,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppTheme.primaryColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _DeviceAlertsCard extends StatefulWidget {
  const _DeviceAlertsCard();

  @override
  State<_DeviceAlertsCard> createState() => _DeviceAlertsCardState();
}

class _DeviceAlertsCardState extends State<_DeviceAlertsCard>
    with WidgetsBindingObserver {
  bool? _enabled;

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
    final enabled = await NotificationBridge.alertsEnabled();
    if (mounted) setState(() => _enabled = enabled);
  }

  Future<void> _fix() async {
    final granted = await NotificationBridge.requestPermission();
    if (!granted) await NotificationBridge.openSystemSettings();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    if (enabled == null) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          enabled
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          color: enabled ? AppTheme.successColor : AppTheme.warningColor,
        ),
        title: Text(
          enabled ? 'Device alerts are on' : 'Device alerts are off',
          style: const TextStyle(color: Colors.white, fontSize: 15),
        ),
        subtitle: Text(
          enabled
              ? 'Fine-tune sounds per category in Android settings'
              : 'You will only see updates inside the app',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        trailing: TextButton(
          onPressed: enabled ? NotificationBridge.openSystemSettings : _fix,
          child: Text(enabled ? 'Manage' : 'Turn on'),
        ),
      ),
    );
  }
}

class _TypesCard extends ConsumerWidget {
  const _TypesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider);
    final isPro = ref.watch(notificationsProProvider);
    return _Section(
      icon: Icons.tune_rounded,
      title: 'What to notify you about',
      subtitle: 'Choose how you hear about each event.',
      children: [
        for (final type in NotificationType.values)
          _TypeRow(
            type: type,
            channels: prefs.channelsFor(type),
            locked: type.isPro && !isPro,
          ),
      ],
    );
  }
}

class _TypeRow extends ConsumerWidget {
  const _TypeRow({
    required this.type,
    required this.channels,
    required this.locked,
  });

  final NotificationType type;
  final NotificationChannels channels;
  final bool locked;

  void _set(WidgetRef ref, NotificationChannels next) {
    ref.read(notificationPrefsProvider.notifier).setChannels(type, next);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                type.icon,
                size: 20,
                color: locked ? Colors.white24 : type.color,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            type.label,
                            style: TextStyle(
                              color: locked ? Colors.white54 : Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (type.isPro) ...[
                          const SizedBox(width: 6),
                          const _ProBadge(),
                        ],
                      ],
                    ),
                    Text(
                      type.description,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (locked)
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: _gold,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => showProGate(context, ref),
                icon: const Icon(Icons.lock_outline, size: 16),
                label: const Text('Upgrade to turn on'),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Wrap(
                spacing: 6,
                children: [
                  _ChannelChip(
                    label: 'In-app',
                    icon: Icons.inbox_outlined,
                    selected: channels.inApp,
                    onChanged: (v) => _set(ref, channels.copyWith(inApp: v)),
                  ),
                  _ChannelChip(
                    label: 'Device',
                    icon: Icons.phone_android_rounded,
                    selected: channels.push,
                    onChanged: (v) => _set(ref, channels.copyWith(push: v)),
                  ),
                  if (type.supportsEmail)
                    _ChannelChip(
                      label: 'Email',
                      icon: Icons.email_outlined,
                      selected: channels.email,
                      onChanged: (v) => _set(ref, channels.copyWith(email: v)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChannelChip extends StatelessWidget {
  const _ChannelChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      avatar: selected ? null : Icon(icon, size: 16, color: Colors.white54),
      selected: selected,
      showCheckmark: true,
      visualDensity: VisualDensity.compact,
      onSelected: onChanged,
    );
  }
}

class _EmailCard extends ConsumerStatefulWidget {
  const _EmailCard();

  @override
  ConsumerState<_EmailCard> createState() => _EmailCardState();
}

class _EmailCardState extends ConsumerState<_EmailCard> {
  TextEditingController? _address;
  bool _addressEdited = false;
  bool _saving = false;
  bool _isDemo = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      // Debug builds allow it, since testing relies on the demo account.
      final demo = prefs.getBool(demoSessionKey) == true && !kDebugMode;
      if (mounted && demo) setState(() => _isDemo = true);
    });
  }

  @override
  void dispose() {
    _address?.dispose();
    super.dispose();
  }

  bool _validAddress(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);

  Future<void> _apply() async {
    final notifier = ref.read(notificationPrefsProvider.notifier);
    final address = _address?.text.trim() ?? '';
    final frequency = ref.read(notificationPrefsProvider).emailFrequency;
    if (frequency != EmailFrequency.off && !_validAddress(address)) {
      showSnack(context, 'Enter a valid email address');
      return;
    }
    if (address.isNotEmpty) notifier.setEmailAddress(address);
    setState(() => _saving = true);
    final result = await notifier.applyEmailSettings();
    if (!mounted) return;
    setState(() => _saving = false);
    showSnack(
      context,
      result.failedSites == 0
          ? 'Email settings saved'
          : 'Could not update ${result.failedSites} of ${result.sites} '
                'sites. Check your connection and try again.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(notificationPrefsProvider);
    final isPro = ref.watch(notificationsProProvider);
    final account = ref.watch(currentUserProvider).value?.email;
    final notifier = ref.read(notificationPrefsProvider.notifier);

    final address = _address ??= TextEditingController();
    if (!_addressEdited && address.text.isEmpty) {
      final initial = prefs.emailAddress ?? account;
      if (initial != null) address.text = initial;
    }

    if (_isDemo) {
      return const _Section(
        icon: Icons.email_outlined,
        title: 'Email',
        subtitle:
            'Email notifications are not available on the shared demo '
            'account. Sign in with your own Netlify token to use them.',
        children: [],
      );
    }

    final frequency = prefs.emailFrequency;
    final dirty =
        notifier.emailHasUnsavedChanges ||
        (frequency != EmailFrequency.off &&
            address.text.trim() != (prefs.applied?.address ?? ''));

    return _Section(
      icon: Icons.email_outlined,
      title: 'Email',
      subtitle: 'Pick the events with the Email option above, then how often.',
      children: [
        RadioGroup<EmailFrequency>(
          groupValue: frequency,
          onChanged: (value) {
            if (value != null) notifier.setEmailFrequency(value);
          },
          child: Column(
            children: [
              for (final option in EmailFrequency.values)
                if (option.isPro && !isPro)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(Icons.lock_outline, color: _gold),
                    title: Row(
                      children: [
                        Text(
                          option.label,
                          style: const TextStyle(color: Colors.white54),
                        ),
                        const SizedBox(width: 6),
                        const _ProBadge(),
                      ],
                    ),
                    subtitle: Text(
                      option.description,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => showProGate(context, ref),
                  )
                else
                  RadioListTile<EmailFrequency>(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: option,
                    title: Text(
                      option.label,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      option.description,
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                  ),
            ],
          ),
        ),
        if (frequency != EmailFrequency.off) ...[
          const SizedBox(height: 8),
          TextField(
            controller: address,
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) => setState(() => _addressEdited = true),
            decoration: const InputDecoration(labelText: 'Send to'),
          ),
          const SizedBox(height: 8),
          Text(
            frequency == EmailFrequency.instant
                ? 'Netlify sends these, with links to the deploy, and keeps '
                      'sending after you sign out until you set this to Off.'
                : 'Your phone prepares the digest and shows it as a '
                      'notification. Tap "Email it" to send it from your '
                      'email app.',
            style: const TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ],
        if (dirty) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saving ? null : _apply,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save email settings'),
            ),
          ),
        ],
      ],
    );
  }
}

class _SitesCard extends ConsumerWidget {
  const _SitesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider);
    final isPro = ref.watch(notificationsProProvider);
    final watched = prefs.watchedSites(isPro: isPro).map((s) => s.id).toSet();
    final limit = isPro
        ? NotificationPolicy.proSiteLimit
        : NotificationPolicy.freeSiteLimit;
    final notifier = ref.read(notificationPrefsProvider.notifier);

    return _Section(
      icon: Icons.language_rounded,
      title: 'Sites to watch',
      subtitle: isPro
          ? 'Up to $limit sites.'
          : 'Up to $limit sites on the free plan. Pro watches up to '
                '${NotificationPolicy.proSiteLimit}.',
      children: [
        if (prefs.knownSites.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Open My Sites first to load your sites.',
              style: TextStyle(color: Colors.white38, fontSize: 13),
            ),
          ),
        for (final site in prefs.knownSites)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: watched.contains(site.id),
            title: Text(
              site.name,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            onChanged: (value) {
              if (value == true && watched.length >= limit) {
                if (isPro) {
                  showSnack(context, 'You can watch up to $limit sites');
                } else {
                  showProGate(context, ref);
                }
                return;
              }
              notifier.setSiteWatched(site.id, value == true);
            },
          ),
      ],
    );
  }
}

class _ScheduleCard extends ConsumerWidget {
  const _ScheduleCard();

  String _hourLabel(BuildContext context, int hour) =>
      TimeOfDay(hour: hour, minute: 0).format(context);

  Future<void> _pickHour(
    BuildContext context,
    WidgetRef ref, {
    required int current,
    required void Function(int hour) onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current, minute: 0),
      helpText: 'Quiet hours change on the hour',
    );
    if (picked != null) onPicked(picked.hour);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider);
    final isPro = ref.watch(notificationsProProvider);
    final notifier = ref.read(notificationPrefsProvider.notifier);

    return _Section(
      icon: Icons.schedule_rounded,
      title: 'Timing',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text(
            'Background checks',
            style: TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            isPro
                ? 'About every ${NotificationPolicy.proCheckMinutes} minutes'
                : 'About every hour. Pro checks every '
                      '${NotificationPolicy.proCheckMinutes} minutes.',
            style: const TextStyle(color: Colors.white38, fontSize: 12),
          ),
          trailing: isPro ? null : const _ProBadge(),
          onTap: isPro ? null : () => showProGate(context, ref),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: isPro && prefs.quietHours,
          title: Row(
            children: [
              const Text('Quiet hours', style: TextStyle(color: Colors.white)),
              if (!isPro) ...[const SizedBox(width: 6), const _ProBadge()],
            ],
          ),
          subtitle: const Text(
            'Hold device alerts, then send one summary afterwards',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
          onChanged: (value) async {
            if (!isPro) {
              await showProGate(context, ref);
              return;
            }
            notifier.setQuietHours(enabled: value);
          },
        ),
        if (isPro && prefs.quietHours)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickHour(
                    context,
                    ref,
                    current: prefs.quietStart,
                    onPicked: (hour) => notifier.setQuietHours(start: hour),
                  ),
                  child: Text('From ${_hourLabel(context, prefs.quietStart)}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _pickHour(
                    context,
                    ref,
                    current: prefs.quietEnd,
                    onPicked: (hour) => notifier.setQuietHours(end: hour),
                  ),
                  child: Text('To ${_hourLabel(context, prefs.quietEnd)}'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _TestCard extends ConsumerWidget {
  const _TestCard();

  Future<void> _send(BuildContext context, String type) async {
    if (!await NotificationBridge.alertsEnabled()) {
      await NotificationBridge.requestPermission();
    }
    await NotificationBridge.sendTest(type);
    if (context.mounted) showSnack(context, 'Test notification sent');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _send(context, 'test'),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('Send a test notification'),
          ),
        ),
        // Every kind of notification, with its action buttons.
        if (kDebugMode)
          Wrap(
            spacing: 6,
            children: [
              for (final type in [
                ...NotificationType.values.map((t) => t.name),
                'digest',
              ])
                ActionChip(
                  label: Text(type, style: const TextStyle(fontSize: 11)),
                  onPressed: () => _send(context, type),
                ),
            ],
          ),
      ],
    );
  }
}
