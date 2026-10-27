import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/analytics_service.dart';
import 'pro_feature.dart';

/// Rules for rewarded-ad unlocks. One rewarded ad = one feature for
/// [unlockDuration]; after any rewarded ad the next one is available only
/// after [cooldown], regardless of which feature it is for.
abstract final class RewardPolicy {
  static const Duration unlockDuration = Duration(minutes: 10);
  static const Duration cooldown = Duration(minutes: 1);
}

/// Per-feature tracking: when it was last unlocked, until when, and how many
/// rewarded ads have been watched for it in total.
@immutable
class FeatureUnlock {
  const FeatureUnlock({
    required this.unlockedAt,
    required this.expiresAt,
    required this.watchCount,
  });

  final DateTime unlockedAt;
  final DateTime expiresAt;
  final int watchCount;

  Map<String, Object> toJson() => {
    'unlockedAt': unlockedAt.millisecondsSinceEpoch,
    'expiresAt': expiresAt.millisecondsSinceEpoch,
    'watchCount': watchCount,
  };

  static FeatureUnlock? fromJson(Object? json) {
    if (json is! Map) return null;
    final unlockedAt = json['unlockedAt'];
    final expiresAt = json['expiresAt'];
    final count = json['watchCount'];
    if (unlockedAt is! int || expiresAt is! int) return null;
    return FeatureUnlock(
      unlockedAt: DateTime.fromMillisecondsSinceEpoch(unlockedAt),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresAt),
      watchCount: count is int ? count : 0,
    );
  }
}

@immutable
class RewardUnlockState {
  const RewardUnlockState({
    this.unlocks = const {},
    this.lastRewardAt,
    this.totalWatches = 0,
  });

  final Map<ProFeature, FeatureUnlock> unlocks;

  /// When the last rewarded ad was earned (drives the global cooldown).
  final DateTime? lastRewardAt;
  final int totalWatches;

  bool isUnlocked(ProFeature feature, [DateTime? now]) =>
      remaining(feature, now) > Duration.zero;

  /// Time left on [feature]'s unlock, or [Duration.zero] when locked.
  Duration remaining(ProFeature feature, [DateTime? now]) {
    final unlock = unlocks[feature];
    if (unlock == null) return Duration.zero;
    final left = unlock.expiresAt.difference(now ?? DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Time until the next rewarded ad may be watched, or [Duration.zero].
  Duration cooldownRemaining([DateTime? now]) {
    final last = lastRewardAt;
    if (last == null) return Duration.zero;
    final left = last
        .add(RewardPolicy.cooldown)
        .difference(now ?? DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  List<ProFeature> activeFeatures([DateTime? now]) => [
    for (final f in ProFeature.values)
      if (isUnlocked(f, now)) f,
  ];
}

/// Persists rewarded unlocks so they survive an app restart, with guards
/// against the device clock being moved: an expiry can never be further than
/// [RewardPolicy.unlockDuration] away and a cooldown timestamp can never lie
/// in the future.
class RewardUnlockNotifier extends Notifier<RewardUnlockState> {
  static const _prefsKey = 'reward_unlocks_v1';

  @override
  RewardUnlockState build() {
    unawaited(_load());
    return const RewardUnlockState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final json = jsonDecode(raw);
      if (json is! Map) return;

      final now = DateTime.now();
      final unlocks = <ProFeature, FeatureUnlock>{};
      final stored = json['unlocks'];
      if (stored is Map) {
        stored.forEach((key, value) {
          final feature = ProFeature.fromName(key.toString());
          final unlock = FeatureUnlock.fromJson(value);
          if (feature == null || unlock == null) return;
          final maxExpiry = now.add(RewardPolicy.unlockDuration);
          unlocks[feature] = unlock.expiresAt.isAfter(maxExpiry)
              ? FeatureUnlock(
                  unlockedAt: now,
                  expiresAt: maxExpiry,
                  watchCount: unlock.watchCount,
                )
              : unlock;
        });
      }
      final lastMs = json['lastRewardAt'];
      DateTime? lastRewardAt = lastMs is int
          ? DateTime.fromMillisecondsSinceEpoch(lastMs)
          : null;
      if (lastRewardAt != null && lastRewardAt.isAfter(now)) {
        lastRewardAt = now;
      }
      final total = json['totalWatches'];
      // A reward granted while this load was in flight wins.
      if (state.lastRewardAt != null) return;
      state = RewardUnlockState(
        unlocks: unlocks,
        lastRewardAt: lastRewardAt,
        totalWatches: total is int ? total : 0,
      );
    } catch (e) {
      debugPrint('[rewards] failed to load unlocks: $e');
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'unlocks': {
            for (final e in state.unlocks.entries) e.key.name: e.value.toJson(),
          },
          'lastRewardAt': state.lastRewardAt?.millisecondsSinceEpoch,
          'totalWatches': state.totalWatches,
        }),
      );
    } catch (e) {
      debugPrint('[rewards] failed to save unlocks: $e');
    }
  }

  /// Grants [feature] for [RewardPolicy.unlockDuration] after a rewarded ad
  /// was earned and starts the global cooldown.
  void grant(ProFeature feature) {
    final now = DateTime.now();
    final previous = state.unlocks[feature];
    final unlock = FeatureUnlock(
      unlockedAt: now,
      expiresAt: now.add(RewardPolicy.unlockDuration),
      watchCount: (previous?.watchCount ?? 0) + 1,
    );
    state = RewardUnlockState(
      unlocks: {...state.unlocks, feature: unlock},
      lastRewardAt: now,
      totalWatches: state.totalWatches + 1,
    );
    unawaited(_save());
    unawaited(
      AnalyticsService.logRewardUnlock(
        feature: feature.name,
        expiresAt: unlock.expiresAt,
        featureWatchCount: unlock.watchCount,
        totalWatches: state.totalWatches,
      ),
    );
  }
}

final rewardUnlocksProvider =
    NotifierProvider<RewardUnlockNotifier, RewardUnlockState>(
      RewardUnlockNotifier.new,
    );

/// Ticks once per second so countdown labels stay current. Auto-disposed when
/// nothing on screen shows a countdown.
final clockTickProvider = StreamProvider.autoDispose<DateTime>((ref) {
  return Stream<DateTime>.periodic(
    const Duration(seconds: 1),
    (_) => DateTime.now(),
  );
});

/// Formats a countdown as `m:ss`.
String formatCountdown(Duration d) {
  final total = d.inSeconds < 0 ? 0 : (d.inMilliseconds / 1000).ceil();
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
