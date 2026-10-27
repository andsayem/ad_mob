import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A home-screen widget placed by the user (Android only).
class HomeWidgetInfo {
  const HomeWidgetInfo({
    required this.id,
    required this.isOverview,
    required this.siteNames,
  });

  final int id;

  /// Overview widgets track several sites; status widgets track one.
  final bool isOverview;
  final List<String> siteNames;
}

/// Dart side of the native home-screen widgets (see `android/.../widget/`).
///
/// The widgets fetch deploy status themselves in the background, so the
/// native side needs the Netlify token: it is handed over on sign-in and
/// cleared on sign-out, and stored encrypted with an Android Keystore key.
/// Every call is a no-op on platforms without widgets.
abstract final class HomeWidgetBridge {
  static const _channel = MethodChannel('netlify_manager/home_widget');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<T?> _invoke<T>(String method, [Object? args]) async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      debugPrint('[home_widget] $method failed: ${e.message}');
    } on MissingPluginException {
      // Engine without the channel (e.g. tests / background isolates).
    }
    return null;
  }

  /// Shares (or clears, with null) the token the widgets fetch with, then
  /// refreshes them.
  static Future<void> setToken(String? token) =>
      _invoke<void>('setToken', {'token': token});

  /// Re-fetches every widget in the background.
  static Future<void> refresh() => _invoke<void>('refresh');

  /// The site a widget tap launched the app for, consumed once.
  static Future<({String id, String name})?> takeLaunchSite() async {
    final site = await _invoke<Map<Object?, Object?>>('takeLaunchSite');
    return _site(site);
  }

  /// Called when a widget is tapped while the app is already running.
  static void onOpenSite(void Function(String id, String name) handler) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'openSite') return;
      final site = _site(call.arguments);
      if (site != null) handler(site.id, site.name);
    });
  }

  static Future<List<HomeWidgetInfo>> listWidgets() async {
    final raw = await _invoke<List<Object?>>('listWidgets') ?? const [];
    return [
      for (final item in raw.whereType<Map<Object?, Object?>>())
        HomeWidgetInfo(
          id: item['id'] as int,
          isOverview: item['kind'] == 'overview',
          siteNames: [
            for (final name in (item['sites'] as List<Object?>? ?? const []))
              name.toString(),
          ],
        ),
    ];
  }

  /// Opens the native site picker for widget [id].
  static Future<void> configure(int id) =>
      _invoke<void>('configureWidget', {'id': id});

  static Future<bool> canPinWidgets() async =>
      await _invoke<bool>('canPinWidgets') ?? false;

  /// Asks the launcher to place a new widget; returns false if unsupported.
  static Future<bool> pinWidget({required bool overview}) async =>
      await _invoke<bool>('pinWidget', {
        'kind': overview ? 'overview' : 'status',
      }) ??
      false;

  static ({String id, String name})? _site(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    if (id is! String || id.isEmpty) return null;
    final name = raw['name'];
    return (id: id, name: name is String ? name : id);
  }
}
