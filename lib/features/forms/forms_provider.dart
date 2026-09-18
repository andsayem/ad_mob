import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/form_model.dart';
import 'models/submission_model.dart';

class FormsService {
  final ApiClient _apiClient;

  FormsService(this._apiClient);

  Future<List<NetlifyForm>> getForms(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId/forms');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyForm.fromJson(json)).toList();
  }

  Future<void> deleteForm(String siteId, String formId) async {
    await _apiClient.delete('/sites/$siteId/forms/$formId');
  }

  Future<List<NetlifySubmission>> getSubmissions(String formId) async {
    final response = await _apiClient.get(
      '/forms/$formId/submissions',
      queryParameters: {'per_page': 100},
    );
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifySubmission.fromJson(json)).toList();
  }

  Future<void> deleteSubmission(String submissionId) async {
    await _apiClient.delete('/submissions/$submissionId');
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

final submissionsProvider = FutureProvider.autoDispose
    .family<List<NetlifySubmission>, String>((ref, formId) async {
      final service = ref.read(formsServiceProvider);
      return service.getSubmissions(formId);
    });
