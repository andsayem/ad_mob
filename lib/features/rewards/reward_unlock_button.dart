import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ads_service.dart';
import '../../core/analytics_service.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import 'pro_feature.dart';
import 'reward_unlocks.dart';

/// "Watch an ad → unlock [feature] for 10 minutes" control.
///
/// Shows the live state: time left while unlocked, the global cooldown
/// countdown between ads, a spinner while the ad loads/plays, or the watch
/// button. [onUnlocked] runs after the ad closes with the reward earned.
class RewardUnlockButton extends ConsumerStatefulWidget {
  const RewardUnlockButton({
    super.key,
    required this.feature,
    this.onUnlocked,
    this.compact = false,
  });

  final ProFeature feature;
  final VoidCallback? onUnlocked;

  /// Compact pill for list rows; otherwise a full-width card button.
  final bool compact;

  @override
  ConsumerState<RewardUnlockButton> createState() => _RewardUnlockButtonState();
}

class _RewardUnlockButtonState extends ConsumerState<RewardUnlockButton> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Preload so the ad is ready by the time the user taps.
    ref.read(adsServiceProvider).loadRewarded();
  }

  Future<void> _watch() async {
    final feature = widget.feature;
    final unlocks = ref.read(rewardUnlocksProvider);
    if (unlocks.cooldownRemaining() > Duration.zero) return;

    setState(() => _busy = true);
    AnalyticsService.logRewardedAd(stage: 'requested', feature: feature.name);
    final result = await ref
        .read(adsServiceProvider)
        .showRewardedAd(
          onEarned: () {
            ref.read(rewardUnlocksProvider.notifier).grant(feature);
            AnalyticsService.logRewardedAd(
              stage: 'earned',
              feature: feature.name,
            );
          },
        );
    if (!mounted) return;
    setState(() => _busy = false);

    AnalyticsService.logRewardedAd(stage: result.name, feature: feature.name);
    final messenger = ScaffoldMessenger.of(context);
    switch (result) {
      case RewardedAdResult.earned:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${feature.label} unlocked for '
              '${RewardPolicy.unlockDuration.inMinutes} minutes',
            ),
          ),
        );
        widget.onUnlocked?.call();
      case RewardedAdResult.dismissed:
        messenger.showSnackBar(
          const SnackBar(content: Text('Watch the full ad to unlock')),
        );
      case RewardedAdResult.unavailable:
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No ad available right now. Try again shortly.'),
          ),
        );
      case RewardedAdResult.busy:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild every second for the countdowns.
    final now = ref.watch(clockTickProvider).value ?? DateTime.now();
    final unlocks = ref.watch(rewardUnlocksProvider);
    final remaining = unlocks.remaining(widget.feature, now);
    final cooldown = unlocks.cooldownRemaining(now);

    final _ButtonState state;
    if (remaining > Duration.zero) {
      state = _ButtonState(
        label: 'Unlocked · ${formatCountdown(remaining)} left',
        icon: Icons.lock_open_rounded,
        color: AppTheme.successColor,
      );
    } else if (_busy) {
      state = const _ButtonState(
        label: 'Loading ad…',
        icon: Icons.hourglass_top_rounded,
        color: Colors.white54,
        loading: true,
      );
    } else if (cooldown > Duration.zero) {
      state = _ButtonState(
        label: 'Next ad in ${formatCountdown(cooldown)}',
        icon: Icons.timer_outlined,
        color: Colors.white54,
      );
    } else {
      state = _ButtonState(
        label: widget.compact
            ? 'Watch ad'
            : 'Watch ad · unlock for '
                  '${RewardPolicy.unlockDuration.inMinutes} min',
        icon: Icons.play_circle_fill_rounded,
        color: AppTheme.accentColor,
        onTap: _watch,
      );
    }

    final iconWidget = state.loading
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: state.color,
            ),
          )
        : Icon(state.icon, size: widget.compact ? 16 : 20, color: state.color);

    if (widget.compact) {
      return InkWell(
        onTap: state.onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: state.color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: state.color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              const SizedBox(width: 6),
              Text(
                state.label,
                style: TextStyle(
                  color: state.color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: state.onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: state.color,
          disabledForegroundColor: state.color,
          side: BorderSide(color: state.color.withValues(alpha: 0.5)),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            iconWidget,
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                state.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ButtonState {
  const _ButtonState({
    required this.label,
    required this.icon,
    required this.color,
    this.onTap,
    this.loading = false,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final bool loading;
}

/// Settings card listing every Pro feature with its unlock state, so users
/// can unlock several features (one ad each) ahead of time.
class RewardUnlocksCard extends StatelessWidget {
  const RewardUnlocksCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.ondemand_video_rounded,
                  color: AppTheme.accentColor,
                  size: 22,
                ),
                SizedBox(width: 8),
                Text(
                  'Free unlocks',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Watch an ad to unlock one Pro feature for '
              '${RewardPolicy.unlockDuration.inMinutes} minutes. '
              'One ad per ${RewardPolicy.cooldown.inMinutes} minute.',
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 8),
            for (final feature in ProFeature.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(feature.icon, size: 20, color: Colors.white70),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        feature.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    RewardUnlockButton(feature: feature, compact: true),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
