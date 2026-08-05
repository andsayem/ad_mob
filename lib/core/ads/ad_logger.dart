import 'package:flutter/foundation.dart';

/// Structured lifecycle events emitted by the ad pipeline.
enum AdEvent {
  sdkInitialized('Ad SDK Initialized'),
  loaded('Ad Loaded'),
  loadFailed('Ad Load Failed'),
  countdownStarted('Countdown Started'),
  countdownFinished('Countdown Finished'),
  countdownCancelled('Countdown Cancelled'),
  showing('Ad Showing'),
  closed('Ad Closed'),
  failed('Ad Failed'),
  expired('Ad Expired'),
  blocked('Ad Blocked'),
  skipped('Ad Skipped');

  const AdEvent(this.label);

  /// Human-readable label used in log lines.
  final String label;
}

/// Debug-only structured logger for the ad system.
///
/// Every emission is a single line of the form
/// `[Ads] <Event Label> | <optional detail>`, e.g.
///
/// ```
/// [Ads] Ad Loaded | interstitial
/// [Ads] Countdown Started | 2s
/// [Ads] Ad Closed | app open
/// ```
///
/// Emits only in debug builds ([kDebugMode]); release builds are no-ops.
abstract final class AdLogger {
  AdLogger._();

  static void log(AdEvent event, [String? detail]) {
    if (!kDebugMode) return;
    final suffix = (detail == null || detail.isEmpty) ? '' : ' | $detail';
    debugPrint('[Ads] ${event.label}$suffix');
  }
}
