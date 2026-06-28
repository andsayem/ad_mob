import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import 'models/site_model.dart';

class SitesService {
  final ApiClient _apiClient;

  SitesService(this._apiClient);

  Future<List<NetlifySite>> getSites() async {
    final response = await _apiClient.get('/sites');
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifySite.fromJson(json)).toList();
  }

  Future<NetlifySite> getSiteById(String siteId) async {
    final response = await _apiClient.get('/sites/$siteId');
    return NetlifySite.fromJson(response.data);
  }
}

final sitesServiceProvider = Provider<SitesService>((ref) {
  return SitesService(ref.read(apiClientProvider));
});

final sitesProvider = FutureProvider.autoDispose<List<NetlifySite>>((
  ref,
) async {
  final service = ref.read(sitesServiceProvider);
  return service.getSites();
});

final siteDetailProvider = FutureProvider.autoDispose
    .family<NetlifySite, String>((ref, siteId) async {
      final service = ref.read(sitesServiceProvider);
      return service.getSiteById(siteId);
    });
