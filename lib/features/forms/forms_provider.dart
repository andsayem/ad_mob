import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/form_model.dart';

class FormsService {
  final ApiClient _apiClient;

  FormsService(this._apiClient);

  Future<List<NetlifyForm>> getForms(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId/forms');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyForm.fromJson(json)).toList();
  }
}

final formsServiceProvider = Provider<FormsService>((ref) {
  return FormsService(ref.read(apiClientProvider));
});

final formsProvider = FutureProvider.autoDispose
    .family<List<NetlifyForm>, String>((ref, siteId) async {
      final service = ref.read(formsServiceProvider);
      return service.getForms(siteId);
    });
