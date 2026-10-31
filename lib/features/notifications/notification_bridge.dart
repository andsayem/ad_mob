import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'notification_models.dart';

/// A tap on a system notification, or one of its action buttons.
class NotificationOpen {
  const NotificationOpen({this.item, this.action});

  /// Null when the tap was on a summary: open the list.
  final AppNotification? item;
  final String? action;

  static NotificationOpen? fromMap(Object? raw) {
    if (raw is! Map) return null;
    return NotificationOpen(
      item: AppNotification.fromMap(raw['item']),
      action: raw['action'] as String?,
    );
  }
}

/// Dart side of the native notification code (see `android/.../notifications/`).
///
/// Checks for changes run natively under WorkManager, without starting a
/// Flutter engine, so the list and system alerts live there too. Every call
/// is a no-op on platforms without it.
abstract final class NotificationBridge {
  static const _channel = MethodChannel('netlify_manager/notifications');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<T?> _invoke<T>(String method, [Object? args]) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      debugPrint('[notifications] $method failed: ${e.message}');
    } on MissingPluginException {
      // Engine without the channel (e.g. tests).
    }
    return null;
  }

  static void setHandlers({
    required VoidCallback onInboxChanged,
    required void Function(NotificationOpen open) onOpen,
  }) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'inboxChanged':
          onInboxChanged();
        case 'openNotification':
          final open = NotificationOpen.fromMap(call.arguments);
          if (open != null) onOpen(open);
      }
    });
  }

  static Future<void> configure(Map<String, Object?> config) =>
      _invoke<void>('configure', {'config': jsonEncode(config)});

  static List<AppNotification> _items(List<Object?>? raw) => [
    for (final item in raw ?? const <Object?>[])
      ?AppNotification.fromMap(item),
  ];

  static Future<List<AppNotification>> list() async =>
      _items(await _invoke<List<Object?>>('list'));

  /// Runs a check now and returns what it found (no system alerts).
  static Future<List<AppNotification>> checkNow() async =>
      _items(await _invoke<List<Object?>>('checkNow'));

  /// [id] null marks everything as read.
  static Future<void> markRead(String? id) =>
      _invoke<void>('markRead', {'id': id});

  /// [id] null clears the list.
  static Future<void> delete(String? id) =>
      _invoke<void>('delete', {'id': id});

  static Future<void> sendTest(String type) =>
      _invoke<void>('sendTest', {'type': type});

  static Future<bool> alertsEnabled() async =>
      await _invoke<bool>('alertsEnabled') ?? false;

  static Future<bool> requestPermission() async =>
      await _invoke<bool>('requestPermission') ?? false;

  static Future<void> openSystemSettings() =>
      _invoke<void>('openSystemSettings');

  static Future<NotificationOpen?> takeLaunchOpen() async =>
      NotificationOpen.fromMap(await _invoke<Object?>('takeLaunchOpen'));
}
