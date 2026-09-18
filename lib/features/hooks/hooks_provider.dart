import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/build_hook_model.dart';
import 'models/hook_model.dart';

class HooksService {
  final ApiClient _apiClient;

  HooksService(this._apiClient);

  // --- Notification hooks ---

  Future<List<NetlifyHook>> getHooks(String siteId) async {
    final response = await _apiClient.get(
      '/hooks',
      queryParameters: {'site_id': siteId},
    );
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyHook.fromJson(json)).toList();
  }

  Future<List<NetlifyHookType>> getHookTypes() async {
    final response = await _apiClient.get('/hooks/types');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyHookType.fromJson(json)).toList();
  }

  Future<void> createHook(
    String siteId, {
    required String type,
    required String event,
    required Map<String, dynamic> data,
  }) async {
    await _apiClient.post(
      '/hooks',
      queryParameters: {'site_id': siteId},
      data: {'type': type, 'event': event, 'data': data},
    );
  }

  /// Re-enables a notification that Netlify disabled (e.g. after repeated
  /// delivery failures). The API has no way for clients to disable one.
  Future<void> enableHook(String hookId) async {
    await _apiClient.post('/hooks/$hookId/enable');
  }

  Future<void> deleteHook(String hookId) async {
    await _apiClient.delete('/hooks/$hookId');
  }

  // --- Build hooks ---

  Future<List<NetlifyBuildHook>> getBuildHooks(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId/build_hooks');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyBuildHook.fromJson(json)).toList();
  }

  Future<void> createBuildHook(
    String siteId, {
    required String title,
    required String branch,
  }) async {
    await _apiClient.post(
      '/sites/$siteId/build_hooks',
      data: {'title': title, 'branch': branch},
    );
  }

  Future<void> deleteBuildHook(String siteId, String hookId) async {
    await _apiClient.delete('/sites/$siteId/build_hooks/$hookId');
  }

  /// Build hook URLs are absolute, so this bypasses the API base URL.
  Future<void> triggerBuildHook(NetlifyBuildHook hook) async {
    await _apiClient.post(hook.url!, data: {});
  }
}

final hooksServiceProvider = Provider<HooksService>((ref) {
  return HooksService(ref.read(apiClientProvider));
});

final hooksProvider = FutureProvider.autoDispose
    .family<List<NetlifyHook>, String>((ref, siteId) async {
      final service = ref.read(hooksServiceProvider);
      return service.getHooks(siteId);
    });

final buildHooksProvider = FutureProvider.autoDispose
    .family<List<NetlifyBuildHook>, String>((ref, siteId) async {
      final service = ref.read(hooksServiceProvider);
      return service.getBuildHooks(siteId);
    });

final hookTypesProvider = FutureProvider.autoDispose<List<NetlifyHookType>>((
  ref,
) async {
  return ref.read(hooksServiceProvider).getHookTypes();
});
