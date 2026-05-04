import 'package:easy_audience_network/easy_audience_network.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' as riverpod;
import 'package:firebase_core/firebase_core.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:n8n/app.dart';
import 'package:n8n/features/dashboard/dashboard_service.dart';
import 'package:n8n/features/executions/execution_model.dart';
import 'package:n8n/firebase_options.dart';
import 'core/services/auth_service.dart';
import 'core/providers.dart';
import 'core/services/ads_service.dart';
import 'core/services/purchase_service.dart';
import 'core/services/execution_notification_manager.dart';
import 'core/services/execution_background_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ads_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  configEasyLoading();
  // Check if intro has been seen
  final prefs = await SharedPreferences.getInstance();
  final introSeen = prefs.getBool('intro_seen') ?? false;

  // Initialize AuthService and load saved credentials so Dio has baseUrl and headers set
  final auth = AuthService();
  await auth.loadSavedCredentials();
  // Initialize the ad SDK — AdsService.initialize() handles both AdMob and Meta.
  // Only pre-initialize the Google SDK here when using AdMob (Meta init is inside AdsService).
  if (useAdmob) {
    await MobileAds.instance.initialize();
  } else {
    // For Meta, initialization is handled inside AdsService and the ad widgets (no need to change anything here for testing).
    EasyAudienceNetwork.init(
      testingId: "130bdcb7-6d0f-40b0-9d27-b066bc3041c2",
      testMode: true,
    );
  }
  final ads = AdsService();
  await ads.initialize();

  // Determine if we have saved credsentials (considered "logged in")
  final hasBase = auth.dio.options.baseUrl.isNotEmpty;
  final hasKey =
      auth.dio.options.headers['X-N8N-API-KEY'] != null &&
      (auth.dio.options.headers['X-N8N-API-KEY'] as String).isNotEmpty;
  final isLoggedInAtStart = hasBase && hasKey;
  // If starting already logged-in, preload the app-open ad so it can be shown safely
  // if (isLoggedInAtStart) {
  //   try {
  //     await ads.loadAppOpenAd();
  //   } catch (_) {}
  // }

  // Initialize PurchaseService in the background (non-blocking)
  final purchaseService = PurchaseService();
  // start initialization but do not await so UI can appear quickly
  purchaseService.initialize();

  // Initialize local notifications for execution failures
  await executionNotificationManager.initialize();

  // Start background service (delayed to ensure network is stable)
  if (isLoggedInAtStart) {
    Future.delayed(const Duration(seconds: 10), () {
      ExecutionBackgroundService.startChecking(() async {
        print('[STARTUP] Fetching executions...');
        try {
          final dashboardService = DashboardService(auth.dio);
          final resp = await dashboardService.fetchExecutions(limit: 50);

          if (resp.statusCode == 200) {
            List<dynamic> rawData = resp.data is List
                ? resp.data
                : (resp.data is Map ? resp.data['data'] ?? [] : []);
            print('[STARTUP] Fetched ${rawData.length} executions');
            return rawData.map((e) {
              final data = e as Map<String, dynamic>;
              return ExecutionModel(
                id: data['id']?.toString() ?? '',
                status: data['status']?.toString() ?? '',
                startedAt:
                    DateTime.tryParse(data['startedAt']?.toString() ?? '') ??
                    DateTime.now(),
                finishedAt: data['finishedAt'] != null
                    ? DateTime.tryParse(data['finishedAt'].toString())
                    : null,
                workflowName:
                    data['workflowData']?['name']?.toString() ??
                    data['workflowName']?.toString(),
                data: data['data'],
              );
            }).toList();
          }
        } catch (e) {
          print('[STARTUP] Fetch error: $e');
        }
        return [];
      });
    });
  }

  runApp(
    riverpod.ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(auth),
        adsServiceProvider.overrideWithValue(ads),
        purchaseServiceProvider.overrideWithValue(purchaseService),
      ],
      child: MainApp(
        initiallyLoggedIn: isLoggedInAtStart,
        introSeen: introSeen,
      ),
    ),
  );
}
