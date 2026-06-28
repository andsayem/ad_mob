import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/hook_model.dart';

class HooksService {
  final ApiClient _apiClient;

  HooksService(this._apiClient);

  Future<List<NetlifyHook>> getHooks(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId/hooks');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyHook.fromJson(json)).toList();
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
