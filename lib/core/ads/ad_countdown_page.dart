import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'ad_logger.dart';
import 'ad_policy.dart';

/// Neutral full-screen countdown shown immediately before every app-open or
/// interstitial ad.
///
/// Purpose: give the user a moment to orient themselves before a full-screen
/// ad takes over. This dramatically reduces accidental clicks, which Google
/// treats as invalid traffic.
///
/// Guarantees:
///  * Full-screen and fully opaque — nothing (including ads) is visible
///    underneath.
///  * All touches are absorbed; the back button and edge-swipe gestures are
///    ignored while the countdown runs.
///  * Runs for exactly [duration], updating once per second.
///  * Calls [onFinished] once when the countdown hits zero, then dismisses
///    itself automatically (also when the ad fails to appear).
///  * With [cancelOnInteraction] (app-open flow) the first touch cancels the
///    ad instead of showing it.
class AdCountdownPage extends StatefulWidget {
  const AdCountdownPage({
    super.key,
    required this.duration,
    required this.onFinished,
    this.cancelOnInteraction = false,
  });

  /// Total countdown duration (shown as whole seconds, e.g. 2 → 1).
  final Duration duration;

  /// Called exactly once when the countdown reaches zero.
  ///
  /// Should start showing the ad. The returned future is awaited (bounded by
  /// [AdPolicy.adPresentationTimeout] on the caller side) before this page
  /// dismisses itself, so the overlay hands over to the ad seamlessly.
  final Future<void> Function() onFinished;

  /// When true, any touch during the countdown cancels the upcoming ad.
  final bool cancelOnInteraction;

  /// Pushes the countdown above everything on the root navigator.
  ///
  /// Returns `true` when the countdown completed and the ad was started,
  /// `false` when it was cancelled or could not be presented.
  static Future<bool> show({
    required BuildContext context,
    required Future<void> Function() onFinished,
    Duration duration = AdPolicy.countdownDuration,
    bool cancelOnInteraction = false,
  }) async {
    if (!context.mounted) return false;
    final navigator = Navigator.of(context, rootNavigator: true);
    final completed = await navigator.push<bool>(
      _AdCountdownRoute(
        duration: duration,
        onFinished: onFinished,
        cancelOnInteraction: cancelOnInteraction,
      ),
    );
    return completed ?? false;
  }

  @override
  State<AdCountdownPage> createState() => _AdCountdownPageState();
}

class _AdCountdownPageState extends State<AdCountdownPage>
    with TickerProviderStateMixin {
  /// Drives both the progress ring and the per-second number, so the whole
  /// page animates from one smooth (60fps) source.
  late final AnimationController _progressController;

  /// One-time entrance animation (fade + scale).
  late final AnimationController _entranceController;
  late final CurvedAnimation _entranceCurve;

  /// Guards against completing/cancelling more than once.
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _entranceCurve = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    AdLogger.log(
      AdEvent.countdownStarted,
      '${widget.duration.inSeconds}s, '
      'cancelOnInteraction: ${widget.cancelOnInteraction}',
    );
    _entranceController.forward();
    _progressController.forward().whenComplete(_handleCountdownComplete);
  }

  @override
  void dispose() {
    _progressController.stop();
    _progressController.dispose();
    _entranceCurve.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  /// Whole seconds left, clamped so the number never renders `0` — the page
  /// hands over to the ad instead.
  int get _remainingSeconds {
    final remainingMs =
        widget.duration.inMilliseconds * (1.0 - _progressController.value);
    final seconds = (remainingMs / 1000.0).ceil();
    return seconds < 1 ? 1 : seconds;
  }

  Future<void> _handleCountdownComplete() async {
    if (_resolved) return;
    _resolved = true;
    try {
      // Start the ad; the ad pipeline bounds its own wait time, and any
      // failure must never crash the app.
      await widget.onFinished();
    } catch (_) {
      AdLogger.log(AdEvent.failed, 'countdown handover error');
    } finally {
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  void _cancelFromInteraction() {
    if (_resolved || !widget.cancelOnInteraction) return;
    _resolved = true;
    AdLogger.log(AdEvent.countdownCancelled, 'user interacted during countdown');
    _progressController.stop();
    if (mounted) {
      Navigator.of(context).pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // canPop:false ignores the Android back button and iOS edge-swipe pop.
    return PopScope(
      canPop: false,
      child: Material(
        color: AppTheme.backgroundColor,
        child: SafeArea(
          child: Listener(
            // Absorb every touch: nothing reaches the UI underneath, and in
            // the app-open flow the first touch cancels the ad.
            behavior: HitTestBehavior.opaque,
            onPointerDown: widget.cancelOnInteraction
                ? (_) => _cancelFromInteraction()
                : null,
            child: FadeTransition(
              opacity: _entranceCurve,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(
                  _entranceCurve,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Ad starts in',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: 28),
                    AnimatedBuilder(
                      animation: _progressController,
                      builder: (context, _) => _CountdownRing(
                        progress: _progressController.value,
                        remainingSeconds: _remainingSeconds,
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Loading advertisement...',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular progress ring with the remaining seconds at its center.
class _CountdownRing extends StatelessWidget {
  const _CountdownRing({
    required this.progress,
    required this.remainingSeconds,
  });

  /// Countdown progress in `[0, 1]` — the ring fills as time elapses.
  final double progress;

  final int remainingSeconds;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: 6,
            strokeCap: StrokeCap.round,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppTheme.primaryColor,
            ),
          ),
          Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: animation,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: Text(
                '$remainingSeconds',
                key: ValueKey<int>(remainingSeconds),
                style: const TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opaque fade-in route hosting [AdCountdownPage].
class _AdCountdownRoute extends PageRouteBuilder<bool> {
  _AdCountdownRoute({
    required Duration duration,
    required Future<void> Function() onFinished,
    required bool cancelOnInteraction,
  }) : super(
         opaque: true,
         barrierDismissible: false,
         maintainState: true,
         transitionDuration: const Duration(milliseconds: 250),
         reverseTransitionDuration: const Duration(milliseconds: 150),
         pageBuilder: (context, animation, secondaryAnimation) =>
             AdCountdownPage(
               duration: duration,
               onFinished: onFinished,
               cancelOnInteraction: cancelOnInteraction,
             ),
         transitionsBuilder:
             (context, animation, secondaryAnimation, child) => FadeTransition(
               opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
               child: child,
             ),
       );
}
