/// Central policy values governing all full-screen ad experiences
/// (app open + interstitial).
///
/// Every timing, frequency and safety rule lives here so the ad behavior
/// can be tuned from a single place without touching the ad pipeline.
abstract final class AdPolicy {
  AdPolicy._();

  /// Duration of the mandatory countdown shown before any app-open or
  /// interstitial ad. Configurable — change this one value to adjust.
  /// Long enough for the user to notice it and stop tapping — a 1s countdown
  /// let ads appear under fingers still interacting with the app.
  static const Duration countdownDuration = Duration(seconds: 2);

  /// Minimum time between two interstitial impressions (frequency cap).
  static const Duration interstitialMinInterval = Duration(minutes: 2);

  /// Minimum time on an eligible screen before leaving it may show an
  /// interstitial. A quick open-and-back is not a finished task.
  static const Duration interstitialMinDwell = Duration(seconds: 10);

  /// Minimum number of screen navigations between two interstitials.
  /// Set to `0` to disable the screen-count rule and rely on time only.
  static const int interstitialMinScreensBetween = 0;

  /// Minimum time between two app-open impressions.
  static const Duration appOpenShowCooldown = Duration(minutes: 3);

  /// Minimum time the app must actually be backgrounded before an app-open
  /// ad is eligible on resume. Prevents ads during quick app-switcher
  /// round-trips — a major source of accidental clicks.
  static const Duration appOpenMinBackground = Duration(seconds: 30);

  /// Maximum age of a cached app-open ad. Google recommends showing app-open
  /// ads within 4 hours of loading; older ads are treated as expired.
  static const Duration appOpenAdMaxAge = Duration(hours: 4);

  /// Delay after leaving an eligible screen before the countdown may start,
  /// so the screen returned to is fully rendered and its transition settled.
  static const Duration postNavigationSettleDelay = Duration(milliseconds: 600);

  /// Delay after returning from background before the countdown may start,
  /// so the current screen is visible and settled first.
  static const Duration resumeSettleDelay = Duration(milliseconds: 800);

  /// How long the countdown overlay waits for the platform ad to take over
  /// the screen before it dismisses itself (covers load/show failures).
  static const Duration adPresentationTimeout = Duration(milliseconds: 1500);

  /// How long a show request waits for an in-flight ad load before giving up.
  static const Duration pendingLoadWaitTimeout = Duration(seconds: 8);

  /// Route names whose exit is a safe breakpoint for an interstitial
  /// ("finish → go back → screen settled → countdown → ad").
  static const Set<String> interstitialRoutes = {'site_detail'};
}
