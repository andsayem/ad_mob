import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/env_model.dart';

class EnvService {
  final ApiClient _apiClient;

  EnvService(this._apiClient);

  Future<List<NetlifyEnvVar>> getEnvVars(String siteId) async {
    final response = await _apiClient.get(
      '/accounts/me/env',
      queryParameters: {'site_id': siteId},
    );
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyEnvVar.fromJson(json)).toList();
  }
}

final envServiceProvider = Provider<EnvService>((ref) {
  return EnvService(ref.read(apiClientProvider));
});

final envVarsProvider = FutureProvider.autoDispose
    .family<List<NetlifyEnvVar>, String>((ref, siteId) async {
      final service = ref.read(envServiceProvider);
      return service.getEnvVars(siteId);
    });
