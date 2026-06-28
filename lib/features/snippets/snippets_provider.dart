import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/snippet_model.dart';

class SnippetsService {
  final ApiClient _apiClient;

  SnippetsService(this._apiClient);

  Future<List<NetlifySnippet>> getSnippets(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId/snippets');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifySnippet.fromJson(json)).toList();
  }
}

final snippetsServiceProvider = Provider<SnippetsService>((ref) {
  return SnippetsService(ref.read(apiClientProvider));
});

final snippetsProvider = FutureProvider.autoDispose
    .family<List<NetlifySnippet>, String>((ref, siteId) async {
      final service = ref.read(snippetsServiceProvider);
      return service.getSnippets(siteId);
    });
