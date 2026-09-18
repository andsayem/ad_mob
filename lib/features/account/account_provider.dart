import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api_client.dart';

class NetlifyUser {
  final String id;
  final String? fullName;
  final String? email;
  final String? avatarUrl;
  final int? siteCount;

  NetlifyUser({
    required this.id,
    this.fullName,
    this.email,
    this.avatarUrl,
    this.siteCount,
  });

  factory NetlifyUser.fromJson(Map<String, dynamic> json) {
    return NetlifyUser(
      id: json['id']?.toString() ?? '',
      fullName: json['full_name'] as String?,
      email: json['email'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      siteCount: json['site_count'] as int?,
    );
  }
}

final currentUserProvider = FutureProvider.autoDispose<NetlifyUser>((
  ref,
) async {
  final response = await ref.read(apiClientProvider).get('/user');
  return NetlifyUser.fromJson(response.data);
});
