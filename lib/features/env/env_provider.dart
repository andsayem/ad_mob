import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';
import '../sites/sites_provider.dart';
import 'models/env_model.dart';

/// Deploy contexts accepted by the environment variables API.
const envContexts = [
  'all',
  'production',
  'deploy-preview',
  'branch-deploy',
  'dev',
];

/// Environment variables live on the account, scoped to a site via `site_id`.
class EnvService {
  final ApiClient _apiClient;

  EnvService(this._apiClient);

  Future<List<NetlifyEnvVar>> getEnvVars(
    String accountId,
    String siteId,
  ) async {
    final response = await _apiClient.get(
      '/accounts/$accountId/env',
      queryParameters: {'site_id': siteId},
    );
    final List<dynamic> data = response.data;
    return data.map((json) => NetlifyEnvVar.fromJson(json)).toList();
  }

  Future<void> createEnvVar(
    String accountId,
    String siteId, {
    required String key,
    required String value,
    String context = 'all',
  }) async {
    await _apiClient.post(
      '/accounts/$accountId/env',
      queryParameters: {'site_id': siteId},
      data: [
        {
          'key': key,
          'values': [
            {'value': value, 'context': context},
          ],
        },
      ],
    );
  }

  /// Sets [envVar]'s value for one deploy context.
  ///
  /// The API rejects PATCH for the `all` context, so values are replaced with
  /// PUT: choosing `all` collapses the variable to one value, while choosing a
  /// specific context first expands an existing `all` value into the explicit
  /// contexts so they keep it. Secret values can't be read back, so secrets are
  /// patched per context instead.
  Future<void> setEnvVarValue(
    String accountId,
    String siteId, {
    required NetlifyEnvVar envVar,
    required String value,
    required String context,
  }) async {
    final path = '/accounts/$accountId/env/${Uri.encodeComponent(envVar.key)}';
    if (envVar.isSecret) {
      await _apiClient.patch(
        path,
        queryParameters: {'site_id': siteId},
        data: {'value': value, 'context': context},
      );
      return;
    }

    final values = <Map<String, dynamic>>[];
    if (context != 'all') {
      for (final v in envVar.values) {
        if (v.context == 'all') {
          for (final c in envContexts.where((c) => c != 'all')) {
            if (c != context) values.add({'context': c, 'value': v.value});
          }
        } else if (v.context != context) {
          values.add({
            'context': v.context,
            'value': v.value,
            'context_parameter': ?v.contextParameter,
          });
        }
      }
    }
    values.add({'context': context, 'value': value});

    await _apiClient.put(
      path,
      queryParameters: {'site_id': siteId},
      data: {
        'key': envVar.key,
        if (envVar.scopes.isNotEmpty) 'scopes': envVar.scopes,
        'values': values,
      },
    );
  }

  Future<void> deleteEnvVar(String accountId, String siteId, String key) async {
    await _apiClient.delete(
      '/accounts/$accountId/env/${Uri.encodeComponent(key)}',
      queryParameters: {'site_id': siteId},
    );
  }
}

final envServiceProvider = Provider<EnvService>((ref) {
  return EnvService(ref.read(apiClientProvider));
});

/// Resolves the account that owns [siteId]; env var endpoints need it.
final siteAccountIdProvider = FutureProvider.autoDispose.family<String, String>(
  (ref, siteId) async {
    final site = await ref.watch(siteDetailProvider(siteId).future);
    final accountId = site.accountId;
    if (accountId == null) {
      throw StateError('Site has no account id');
    }
    return accountId;
  },
);

final envVarsProvider = FutureProvider.autoDispose
    .family<List<NetlifyEnvVar>, String>((ref, siteId) async {
      final accountId = await ref.watch(siteAccountIdProvider(siteId).future);
      final service = ref.read(envServiceProvider);
      return service.getEnvVars(accountId, siteId);
    });
