import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Limits that differ between free and Pro.
abstract final class NotificationPolicy {
  static const int freeSiteLimit = 3;
  static const int proSiteLimit = 30;
  static const int freeCheckMinutes = 60;
  static const int proCheckMinutes = 15;

  /// How often the app re-checks while it is open.
  static const Duration foregroundCheck = Duration(minutes: 3);
}

/// What the user can be notified about: half free, half Pro.
///
/// The enum `name` is persisted and shared with the native checker
/// (`NotificationTypes` in Kotlin) — rename values only with a migration.
enum NotificationType {
  deployFailed(
    label: 'Deploy failed',
    description: 'A build or deploy failed',
    icon: Icons.error_outline_rounded,
    color: AppTheme.errorColor,
    isPro: false,
    emailEvents: ['deploy_failed'],
    defaultEmail: true,
  ),
  deployPublished(
    label: 'Deploy published',
    description: 'A new version of your site went live',
    icon: Icons.check_circle_outline_rounded,
    color: AppTheme.successColor,
    isPro: false,
    emailEvents: ['deploy_created'],
  ),
  deployCancelled(
    label: 'Deploy cancelled',
    description: 'A deploy was cancelled or skipped',
    icon: Icons.cancel_outlined,
    color: Colors.white54,
    isPro: false,
    defaultPush: false,
  ),
  buildStarted(
    label: 'Build started',
    description: 'A new build began running',
    icon: Icons.construction_rounded,
    color: AppTheme.warningColor,
    isPro: true,
    defaultPush: false,
  ),
  formSubmission(
    label: 'Form submission',
    description: 'Someone submitted a form on your site',
    icon: Icons.dynamic_form_rounded,
    color: AppTheme.accentColor,
    isPro: true,
    emailEvents: ['submission_created'],
    defaultEmail: true,
  ),
  deployLocked(
    label: 'Deploys locked',
    description: 'Auto publishing was locked or unlocked',
    icon: Icons.lock_outline_rounded,
    color: AppTheme.primaryColor,
    isPro: true,
    emailEvents: ['deploy_locked', 'deploy_unlocked'],
  );

  const NotificationType({
    required this.label,
    required this.description,
    required this.icon,
    required this.color,
    required this.isPro,
    this.emailEvents = const [],
    this.defaultPush = true,
    this.defaultEmail = false,
  });

  final String label;
  final String description;
  final IconData icon;
  final Color color;
  final bool isPro;

  /// Netlify's email events for this type; empty when Netlify can't email it.
  final List<String> emailEvents;
  final bool defaultPush;
  final bool defaultEmail;

  bool get supportsEmail => emailEvents.isNotEmpty;

  static NotificationType? fromName(String name) {
    for (final type in values) {
      if (type.name == name) return type;
    }
    return null;
  }
}

/// How often email goes out: half free, half Pro.
enum EmailFrequency {
  off('Off', 'No emails', isPro: false),
  instant('Instant', 'Sent by Netlify as each event happens', isPro: false),
  daily('Daily digest', 'One summary a day, ready to send', isPro: true),
  weekly('Weekly digest', 'One summary a week, ready to send', isPro: true);

  const EmailFrequency(this.label, this.description, {required this.isPro});

  final String label;
  final String description;
  final bool isPro;

  bool get isDigest => this == daily || this == weekly;
}

@immutable
class NotificationChannels {
  const NotificationChannels({
    required this.inApp,
    required this.push,
    required this.email,
  });

  final bool inApp;
  final bool push;
  final bool email;

  NotificationChannels copyWith({bool? inApp, bool? push, bool? email}) =>
      NotificationChannels(
        inApp: inApp ?? this.inApp,
        push: push ?? this.push,
        email: email ?? this.email,
      );

  Map<String, bool> toJson() => {'inApp': inApp, 'push': push, 'email': email};

  static NotificationChannels defaultsFor(NotificationType type) =>
      NotificationChannels(
        inApp: true,
        push: type.defaultPush,
        email: type.defaultEmail,
      );

  static NotificationChannels fromJson(Object? json, NotificationType type) {
    final defaults = defaultsFor(type);
    if (json is! Map) return defaults;
    return NotificationChannels(
      inApp: json['inApp'] is bool ? json['inApp'] as bool : defaults.inApp,
      push: json['push'] is bool ? json['push'] as bool : defaults.push,
      email: json['email'] is bool ? json['email'] as bool : defaults.email,
    );
  }
}

/// A site notifications can watch.
@immutable
class WatchedSite {
  const WatchedSite({required this.id, required this.name, this.url});

  final String id;
  final String name;
  final String? url;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'url': url};

  static WatchedSite? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final id = json['id'] as String;
    return WatchedSite(
      id: id,
      name: json['name'] is String ? json['name'] as String : id,
      url: json['url'] is String ? json['url'] as String : null,
    );
  }
}

/// What was last sent to Netlify, to tell whether email settings have unsaved
/// changes and which hooks to remove when they change.
@immutable
class AppliedEmail {
  const AppliedEmail({
    required this.address,
    required this.siteIds,
    required this.events,
  });

  final String address;
  final List<String> siteIds;
  final List<String> events;

  Map<String, Object?> toJson() => {
    'address': address,
    'siteIds': siteIds,
    'events': events,
  };

  static AppliedEmail? fromJson(Object? json) {
    if (json is! Map || json['address'] is! String) return null;
    return AppliedEmail(
      address: json['address'] as String,
      siteIds: [...?(json['siteIds'] as List?)?.whereType<String>()],
      events: [...?(json['events'] as List?)?.whereType<String>()],
    );
  }
}

@immutable
class NotificationPrefs {
  const NotificationPrefs({
    this.channels = const {},
    this.emailFrequency = EmailFrequency.off,
    this.emailAddress,
    this.selectedSiteIds,
    this.knownSites = const [],
    this.quietHours = false,
    this.quietStart = 22,
    this.quietEnd = 7,
    this.applied,
  });

  final Map<NotificationType, NotificationChannels> channels;
  final EmailFrequency emailFrequency;
  final String? emailAddress;

  /// Null until the user picks: then the first sites within the limit.
  final Set<String>? selectedSiteIds;
  final List<WatchedSite> knownSites;
  final bool quietHours;
  final int quietStart;
  final int quietEnd;
  final AppliedEmail? applied;

  NotificationChannels channelsFor(NotificationType type) =>
      channels[type] ?? NotificationChannels.defaultsFor(type);

  /// The sites actually watched, capped to what the plan allows.
  List<WatchedSite> watchedSites({required bool isPro}) {
    final limit = isPro
        ? NotificationPolicy.proSiteLimit
        : NotificationPolicy.freeSiteLimit;
    final selected = selectedSiteIds;
    final sites = selected == null
        ? knownSites
        : knownSites.where((s) => selected.contains(s.id));
    return sites.take(limit).toList();
  }

  bool allowed(NotificationType type, {required bool isPro}) =>
      isPro || !type.isPro;

  /// Netlify email events that should exist under these settings.
  List<String> desiredEmailEvents({required bool isPro}) {
    if (emailFrequency != EmailFrequency.instant) return const [];
    return [
      for (final type in NotificationType.values)
        if (allowed(type, isPro: isPro) && channelsFor(type).email)
          ...type.emailEvents,
    ];
  }

  /// The configuration handed to the native background check.
  Map<String, Object?> nativeConfig({required bool isPro}) {
    final enabled = [
      for (final type in NotificationType.values)
        if (allowed(type, isPro: isPro)) type,
    ];
    final digest = emailFrequency.isDigest && isPro;
    return {
      'isPro': isPro,
      'inApp': [
        for (final type in enabled)
          if (channelsFor(type).inApp) type.name,
      ],
      'push': [
        for (final type in enabled)
          if (channelsFor(type).push) type.name,
      ],
      'digestTypes': [
        if (digest)
          for (final type in enabled)
            if (type.supportsEmail && channelsFor(type).email) type.name,
      ],
      'sites': [for (final site in watchedSites(isPro: isPro)) site.toJson()],
      'intervalMinutes': isPro
          ? NotificationPolicy.proCheckMinutes
          : NotificationPolicy.freeCheckMinutes,
      'quietStart': isPro && quietHours ? quietStart : null,
      'quietEnd': isPro && quietHours ? quietEnd : null,
      'digest': digest ? emailFrequency.name : 'off',
      'email': emailAddress,
    };
  }

  NotificationPrefs copyWith({
    Map<NotificationType, NotificationChannels>? channels,
    EmailFrequency? emailFrequency,
    String? emailAddress,
    Set<String>? selectedSiteIds,
    List<WatchedSite>? knownSites,
    bool? quietHours,
    int? quietStart,
    int? quietEnd,
    AppliedEmail? applied,
  }) => NotificationPrefs(
    channels: channels ?? this.channels,
    emailFrequency: emailFrequency ?? this.emailFrequency,
    emailAddress: emailAddress ?? this.emailAddress,
    selectedSiteIds: selectedSiteIds ?? this.selectedSiteIds,
    knownSites: knownSites ?? this.knownSites,
    quietHours: quietHours ?? this.quietHours,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    applied: applied ?? this.applied,
  );

  /// Sign-out: the channel choices stay, anything about the account goes.
  NotificationPrefs withoutAccount() => NotificationPrefs(
    channels: channels,
    quietHours: quietHours,
    quietStart: quietStart,
    quietEnd: quietEnd,
  );

  Map<String, Object?> toJson() => {
    'channels': {
      for (final entry in channels.entries)
        entry.key.name: entry.value.toJson(),
    },
    'emailFrequency': emailFrequency.name,
    'emailAddress': emailAddress,
    'selectedSiteIds': selectedSiteIds?.toList(),
    'knownSites': [for (final site in knownSites) site.toJson()],
    'quietHours': quietHours,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    'applied': applied?.toJson(),
  };

  static NotificationPrefs fromJson(Map<String, dynamic> json) {
    final channels = json['channels'];
    final selected = json['selectedSiteIds'];
    return NotificationPrefs(
      channels: {
        for (final type in NotificationType.values)
          if (channels is Map && channels[type.name] != null)
            type: NotificationChannels.fromJson(channels[type.name], type),
      },
      emailFrequency: EmailFrequency.values.firstWhere(
        (f) => f.name == json['emailFrequency'],
        orElse: () => EmailFrequency.off,
      ),
      emailAddress: json['emailAddress'] as String?,
      selectedSiteIds: selected is List
          ? selected.whereType<String>().toSet()
          : null,
      knownSites: [
        for (final site in (json['knownSites'] as List?) ?? const [])
          ?WatchedSite.fromJson(site),
      ],
      quietHours: json['quietHours'] == true,
      quietStart: json['quietStart'] is int ? json['quietStart'] as int : 22,
      quietEnd: json['quietEnd'] is int ? json['quietEnd'] as int : 7,
      applied: AppliedEmail.fromJson(json['applied']),
    );
  }
}

/// One entry in the in-app notification list.
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    this.siteId,
    this.siteName,
    this.deployId,
    this.url,
  });

  /// A [NotificationType] name, or one of `digest`, `account`, `test`.
  final String type;
  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;
  final String? siteId;
  final String? siteName;
  final String? deployId;
  final String? url;

  NotificationType? get kind => NotificationType.fromName(type);

  AppNotification asRead() => AppNotification(
    id: id,
    type: type,
    title: title,
    body: body,
    createdAt: createdAt,
    read: true,
    siteId: siteId,
    siteName: siteName,
    deployId: deployId,
    url: url,
  );

  IconData get icon => switch (type) {
    'digest' => Icons.summarize_outlined,
    'account' => Icons.key_off_outlined,
    'test' => Icons.notifications_active_outlined,
    _ => kind?.icon ?? Icons.notifications_none_rounded,
  };

  Color get color => switch (type) {
    'account' => AppTheme.warningColor,
    _ => kind?.color ?? AppTheme.primaryColor,
  };

  static AppNotification? fromMap(Object? raw) {
    if (raw is! Map || raw['id'] is! String || raw['type'] is! String) {
      return null;
    }
    final created = raw['createdAtMs'];
    return AppNotification(
      id: raw['id'] as String,
      type: raw['type'] as String,
      title: raw['title']?.toString() ?? '',
      body: raw['body']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        created is int ? created : 0,
      ),
      read: raw['read'] == true,
      siteId: raw['siteId'] as String?,
      siteName: raw['siteName'] as String?,
      deployId: raw['deployId'] as String?,
      url: raw['url'] as String?,
    );
  }
}
