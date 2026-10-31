import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/widgets/pro_gate_popup.dart';
import '../account/account_provider.dart';
import '../auth/auth_provider.dart';
import '../hooks/hooks_provider.dart';
import '../sites/models/site_model.dart';
import '../subscription/subscription_provider.dart';
import 'notification_bridge.dart';
import 'notification_models.dart';

const _prefsKey = 'notification_prefs_v1';

/// Pref set by the demo login. The demo account is shared by everyone who
/// uses it, so an address saved there would be visible to all of them.
const demoSessionKey = 'demo_session';

/// Pro status for notification settings, including the test override.
final notificationsProProvider = Provider<bool>(
  (ref) => ref.watch(isProProvider) || forcePro,
);

/// Outcome of sending email settings to Netlify.
class EmailApplyResult {
  const EmailApplyResult({required this.sites, required this.failedSites});

  final int sites;
  final int failedSites;
}

class NotificationPrefsNotifier extends Notifier<NotificationPrefs> {
  SharedPreferences? _store;
  Timer? _pushTimer;

  @override
  NotificationPrefs build() {
    ref.onDispose(() => _pushTimer?.cancel());
    ref.listen<bool>(notificationsProProvider, (_, _) => _schedulePush());
    ref.listen<AuthState>(authProvider, (previous, next) {
      final wasSignedIn = previous?.status == AuthStatus.authenticated;
      if (wasSignedIn && next.status == AuthStatus.unauthenticated) {
        // The native side clears its own copy when the token goes.
        _pushTimer?.cancel();
        _save(state.withoutAccount(), push: false);
        _store?.remove(demoSessionKey);
      }
    });
    _load();
    return const NotificationPrefs();
  }

  Future<void> _load() async {
    final store = await SharedPreferences.getInstance();
    _store = store;
    final raw = store.getString(_prefsKey);
    if (raw == null) return;
    try {
      state = NotificationPrefs.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('[notifications] unreadable prefs: $e');
    }
    _schedulePush();
  }

  void _save(NotificationPrefs next, {bool push = true}) {
    state = next;
    _store?.setString(_prefsKey, jsonEncode(next.toJson()));
    if (push) _schedulePush();
  }

  /// Debounced: Pro status settles a moment after launch and a toggle tends
  /// to come with others, so the background check is only rescheduled once.
  void _schedulePush() {
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(seconds: 2), () {
      final auth = ref.read(authProvider);
      if (auth.status != AuthStatus.authenticated) return;
      NotificationBridge.configure(
        state.nativeConfig(isPro: ref.read(notificationsProProvider)),
      );
    });
  }

  void setChannels(NotificationType type, NotificationChannels channels) {
    _save(state.copyWith(channels: {...state.channels, type: channels}));
  }

  void setEmailFrequency(EmailFrequency frequency) {
    _save(state.copyWith(emailFrequency: frequency));
  }

  void setEmailAddress(String address) {
    _save(state.copyWith(emailAddress: address));
  }

  void setSiteWatched(String siteId, bool watched) {
    final isPro = ref.read(notificationsProProvider);
    final current =
        state.selectedSiteIds ??
        state.watchedSites(isPro: isPro).map((s) => s.id).toSet();
    _save(
      state.copyWith(
        selectedSiteIds: watched
            ? {...current, siteId}
            : ({...current}..remove(siteId)),
      ),
    );
  }

  void setQuietHours({bool? enabled, int? start, int? end}) {
    _save(
      state.copyWith(quietHours: enabled, quietStart: start, quietEnd: end),
    );
  }

  /// Keeps the watchable sites current whenever the site list loads.
  void updateKnownSites(List<NetlifySite> sites) {
    final known = [
      for (final site in sites)
        WatchedSite(
          id: site.id,
          name: site.name ?? site.id,
          url: site.sslUrl ?? site.url,
        ),
    ];
    final same =
        known.length == state.knownSites.length &&
        jsonEncode(known) == jsonEncode(state.knownSites);
    if (same) {
      _schedulePush();
      return;
    }
    _save(state.copyWith(knownSites: known));
  }

  bool get emailHasUnsavedChanges {
    final isPro = ref.read(notificationsProProvider);
    final applied = state.applied;
    final events = state.desiredEmailEvents(isPro: isPro);
    if (applied == null) return events.isNotEmpty;
    if (events.isEmpty) return applied.events.isNotEmpty;
    return applied.address != _emailAddress ||
        !setEquals(applied.events.toSet(), events.toSet()) ||
        !setEquals(
          applied.siteIds.toSet(),
          state.watchedSites(isPro: isPro).map((s) => s.id).toSet(),
        );
  }

  String? get _emailAddress =>
      state.emailAddress ?? ref.read(currentUserProvider).value?.email;

  /// Makes Netlify's email notifications match the settings: Netlify sends
  /// them from its own servers, so they work with the app closed.
  ///
  /// Only hooks with the same address and a managed event are touched, so
  /// other notifications set up on the site are left alone.
  Future<EmailApplyResult> applyEmailSettings() async {
    final isPro = ref.read(notificationsProProvider);
    final hooks = ref.read(hooksServiceProvider);
    final address = _emailAddress;
    final desired = address == null
        ? const <String>[]
        : state.desiredEmailEvents(isPro: isPro);
    final watched = state.watchedSites(isPro: isPro).map((s) => s.id).toSet();
    final applied = state.applied;
    final managed = {
      for (final type in NotificationType.values) ...type.emailEvents,
    };
    final addresses = {?address, ?applied?.address};

    var failed = 0;
    final sites = {...watched, ...?applied?.siteIds};
    for (final siteId in sites) {
      final wanted = watched.contains(siteId) ? desired.toSet() : <String>{};
      try {
        for (final hook in await hooks.getHooks(siteId)) {
          if (hook.type != 'email' || !managed.contains(hook.event)) continue;
          if (!addresses.contains(hook.target)) continue;
          if (hook.target == address && wanted.remove(hook.event)) continue;
          await hooks.deleteHook(hook.id);
        }
        for (final event in wanted) {
          await hooks.createHook(
            siteId,
            type: 'email',
            event: event,
            data: {'email': address},
          );
        }
      } catch (e) {
        debugPrint('[notifications] email setup failed for $siteId: $e');
        failed++;
      }
    }

    if (failed == 0) {
      _save(
        state.copyWith(
          applied: AppliedEmail(
            address: address ?? '',
            siteIds: watched.toList(),
            events: desired,
          ),
        ),
      );
    }
    return EmailApplyResult(sites: sites.length, failedSites: failed);
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsNotifier, NotificationPrefs>(
      NotificationPrefsNotifier.new,
    );

/// The in-app notification list, newest first.
class NotificationInboxNotifier extends Notifier<List<AppNotification>> {
  DateTime? _lastCheck;

  @override
  List<AppNotification> build() {
    ref.listen<AuthState>(authProvider, (_, next) {
      if (next.status == AuthStatus.unauthenticated) state = const [];
    });
    return const [];
  }

  Future<void> refresh() async {
    state = await NotificationBridge.list();
  }

  /// Asks Netlify for changes and returns what is new. With [ifStale], skips
  /// the check when one just ran (the app resumes often, e.g. after an ad).
  Future<List<AppNotification>> check({bool ifStale = false}) async {
    final last = _lastCheck;
    if (ifStale &&
        last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 1)) {
      return const [];
    }
    _lastCheck = DateTime.now();
    final fresh = await NotificationBridge.checkNow();
    await refresh();
    return fresh;
  }

  Future<void> markRead(String id) async {
    state = [
      for (final item in state)
        if (item.id == id) item.asRead() else item,
    ];
    await NotificationBridge.markRead(id);
  }

  Future<void> markAllRead() async {
    state = [for (final item in state) item.asRead()];
    await NotificationBridge.markRead(null);
  }

  Future<void> remove(String id) async {
    state = state.where((item) => item.id != id).toList();
    await NotificationBridge.delete(id);
  }

  Future<void> clear() async {
    state = const [];
    await NotificationBridge.delete(null);
  }
}

final notificationInboxProvider =
    NotifierProvider<NotificationInboxNotifier, List<AppNotification>>(
      NotificationInboxNotifier.new,
    );

final unreadNotificationCountProvider = Provider<int>(
  (ref) =>
      ref.watch(notificationInboxProvider).where((item) => !item.read).length,
);
