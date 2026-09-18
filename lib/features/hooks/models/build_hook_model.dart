class NetlifyBuildHook {
  final String id;
  final String? title;
  final String? branch;
  final String? url;
  final String? siteId;
  final DateTime? createdAt;

  NetlifyBuildHook({
    required this.id,
    this.title,
    this.branch,
    this.url,
    this.siteId,
    this.createdAt,
  });

  factory NetlifyBuildHook.fromJson(Map<String, dynamic> json) {
    return NetlifyBuildHook(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String?,
      branch: json['branch'] as String?,
      url: json['url'] as String?,
      siteId: json['site_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
    );
  }
}

class NetlifyHookType {
  final String name;
  final List<String> events;
  final List<String> fields;

  NetlifyHookType({
    required this.name,
    this.events = const [],
    this.fields = const [],
  });

  factory NetlifyHookType.fromJson(Map<String, dynamic> json) {
    return NetlifyHookType(
      name: json['name']?.toString() ?? '',
      events:
          (json['events'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      fields:
          (json['fields'] as List<dynamic>?)
              ?.map(
                (f) => f is Map ? (f['name']?.toString() ?? '') : f.toString(),
              )
              .where((f) => f.isNotEmpty)
              .toList() ??
          [],
    );
  }
}
