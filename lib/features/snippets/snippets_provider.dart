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

  /// [position] is `head` (before `</head>`) or `footer` (before `</body>`).
  Future<void> createSnippet(
    String siteId, {
    required String title,
    required String content,
    required String position,
  }) async {
    await _apiClient.post(
      '/sites/$siteId/snippets',
      data: {'title': title, 'general': content, 'general_position': position},
    );
  }

  Future<void> updateSnippet(
    String siteId,
    String snippetId, {
    required String title,
    required String content,
    required String position,
  }) async {
    await _apiClient.put(
      '/sites/$siteId/snippets/$snippetId',
      data: {'title': title, 'general': content, 'general_position': position},
    );
  }

  Future<void> deleteSnippet(String siteId, String snippetId) async {
    await _apiClient.delete('/sites/$siteId/snippets/$snippetId');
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
