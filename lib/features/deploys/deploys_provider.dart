import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/legacy.dart';
import '../../core/api_client.dart';
import '../../core/constants.dart';
import 'models/deploy_model.dart';

class DeploysService {
  final ApiClient _apiClient;

  DeploysService(this._apiClient);

  Future<List<NetlifyDeploy>> getDeploys(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId/deploys');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyDeploy.fromJson(json)).toList();
  }

  Future<NetlifyDeploy> getDeployById(String deployId) async {
    final response = await _apiClient.get('/deploys/$deployId');
    return NetlifyDeploy.fromJson(response.data);
  }

  /// Starts a new build from the linked repository and returns the id of the
  /// deploy it will produce.
  Future<String> triggerBuild(String siteId, {bool clearCache = false}) async {
    final response = await _apiClient.post(
      '/sites/$siteId/builds',
      queryParameters: {if (clearCache) 'clear_cache': true},
    );
    return (response.data as Map<String, dynamic>)['deploy_id'] as String;
  }

  /// Publishes an older deploy (rollback).
  Future<void> restoreDeploy(String siteId, String deployId) async {
    await _apiClient.post('/sites/$siteId/deploys/$deployId/restore');
  }

  Future<void> cancelDeploy(String deployId) async {
    await _apiClient.post('/deploys/$deployId/cancel');
  }

  /// Locking the published deploy stops auto publishing of new deploys.
  Future<void> setDeployLocked(String deployId, bool locked) async {
    await _apiClient.post('/deploys/$deployId/${locked ? 'lock' : 'unlock'}');
  }

  Future<NetlifyDeploy> uploadDeploy(
    String siteId,
    File zipFile, {
    void Function(int, int)? onProgress,
  }) async {
    final response = await _apiClient.uploadFile(
      '/sites/$siteId/deploys',
      zipFile,
      onSendProgress: onProgress,
    );
    return NetlifyDeploy.fromJson(response.data);
  }

  Future<void> deleteDeploy(String siteId, String deployId) async {
    await _apiClient.delete('/sites/$siteId/deploys/$deployId');
  }
}

final deploysServiceProvider = Provider<DeploysService>((ref) {
  return DeploysService(ref.read(apiClientProvider));
});

final deploysProvider = FutureProvider.autoDispose
    .family<List<NetlifyDeploy>, String>((ref, siteId) async {
      final service = ref.read(deploysServiceProvider);
      return service.getDeploys(siteId);
    });

final deployDetailProvider = FutureProvider.autoDispose
    .family<NetlifyDeploy, String>((ref, deployId) async {
      final service = ref.read(deploysServiceProvider);
      return service.getDeployById(deployId);
    });

// Deploy polling
class DeployPollingNotifier extends StateNotifier<NetlifyDeploy?> {
  final DeploysService _service;
  Timer? _timer;

  DeployPollingNotifier(this._service) : super(null);

  void startPolling(String deployId) {
    _timer?.cancel();
    _timer = Timer.periodic(AppConstants.deployPollInterval, (_) async {
      try {
        final deploy = await _service.getDeployById(deployId);
        state = deploy;
        if (deploy.isReady || deploy.isError) {
          stopPolling();
        }
      } catch (_) {
        // Continue polling on error
      }
    });
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final deployPollingProvider =
    StateNotifierProvider.autoDispose<DeployPollingNotifier, NetlifyDeploy?>((
      ref,
    ) {
      return DeployPollingNotifier(ref.read(deploysServiceProvider));
    });

// Upload progress
final uploadProgressProvider = StateProvider<double>((ref) => 0.0);
