import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_logger.dart';

/// Google's User Messaging Platform (UMP), the certified CMP for AdMob.
///
/// Users in the EEA, UK and Switzerland (and regions with US state privacy
/// laws, when those messages are enabled in AdMob) see the consent message
/// that is published under AdMob → Privacy & messaging. Everyone else passes
/// straight through. Ads may only be requested once [canRequestAds] is true.
abstract final class AdConsent {
  AdConsent._();

  static Future<bool>? _gathering;

  /// Debug builds only: `--dart-define=UMP_EEA=true` makes UMP treat the
  /// device as being in the EEA and forgets the stored choice on every
  /// launch, so the consent form shows each time. UMP honours the debug
  /// geography only on a test device: emulators qualify automatically, a
  /// phone needs its hashed id (logged by UMP) in
  /// `--dart-define=UMP_TEST_DEVICE=<id>`.
  static const bool _debugEea =
      kDebugMode && bool.fromEnvironment('UMP_EEA');
  static const String _testDevice = String.fromEnvironment('UMP_TEST_DEVICE');

  /// Refreshes consent info and, when required, shows the consent form.
  ///
  /// Call once per app launch before the Mobile Ads SDK starts. Concurrent
  /// calls share the same run. Resolves with whether ads may be requested;
  /// a network failure falls back to the consent stored from earlier runs.
  static Future<bool> gather() => _gathering ??= _gather().whenComplete(() {
    _gathering = null;
  });

  static Future<bool> _gather() async {
    if (_debugEea) await ConsentInformation.instance.reset();
    final updated = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(
        consentDebugSettings: _debugEea
            ? ConsentDebugSettings(
                debugGeography: DebugGeography.debugGeographyEea,
                testIdentifiers: [if (_testDevice.isNotEmpty) _testDevice],
              )
            : null,
      ),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((error) {
          if (error != null) {
            AdLogger.log(
              AdEvent.failed,
              'consent form (${error.errorCode}: ${error.message})',
            );
          }
          if (!updated.isCompleted) updated.complete();
        });
      },
      (error) {
        AdLogger.log(
          AdEvent.failed,
          'consent info (${error.errorCode}: ${error.message})',
        );
        if (!updated.isCompleted) updated.complete();
      },
    );
    await updated.future;
    final canRequest = await canRequestAds();
    AdLogger.log(AdEvent.sdkInitialized, 'consent: canRequestAds=$canRequest');
    return canRequest;
  }

  /// iOS only: asks for App Tracking Transparency permission once, after the
  /// UMP flow and before the Mobile Ads SDK starts (Apple guideline 5.1.2).
  /// Ads still load when the user declines — they just aren't personalised
  /// with the IDFA.
  static Future<void> requestTrackingAuthorization() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final status = await AppTrackingTransparency.trackingAuthorizationStatus;
      if (status == TrackingStatus.notDetermined) {
        // The prompt is ignored by iOS unless the app is active; give the
        // first frame / consent sheet a moment to settle.
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final result =
            await AppTrackingTransparency.requestTrackingAuthorization();
        AdLogger.log(AdEvent.sdkInitialized, 'ATT: $result');
      }
    } catch (e) {
      AdLogger.log(AdEvent.failed, 'ATT request: $e');
    }
  }

  /// Whether the user's consent (or their region) allows ad requests.
  static Future<bool> canRequestAds() async {
    try {
      return await ConsentInformation.instance.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  /// Whether the app must offer a way to revisit the consent choice.
  static Future<bool> isPrivacyOptionsRequired() async {
    try {
      final status = await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus();
      return status == PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  /// Shows the privacy options form so the user can change their choice.
  /// Resolves with the error message, or null once the form is closed.
  static Future<String?> showPrivacyOptions() {
    final done = Completer<String?>();
    ConsentForm.showPrivacyOptionsForm((error) {
      if (!done.isCompleted) done.complete(error?.message);
    });
    return done.future;
  }
}
