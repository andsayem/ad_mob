class NetlifyHook {
  final String id;
  final String? siteId;
  final String? type;
  final String? event;
  final String? data;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool? disabled;

  NetlifyHook({
    required this.id,
    this.siteId,
    this.type,
    this.event,
    this.data,
    this.createdAt,
    this.updatedAt,
    this.disabled,
  });

  factory NetlifyHook.fromJson(Map<String, dynamic> json) {
    return NetlifyHook(
      id: json['id']?.toString() ?? '',
      siteId: json['site_id'] as String?,
      type: json['type'] as String?,
      event: json['event'] as String?,
      data: json['data']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'])
          : null,
      disabled: json['disabled'] as bool?,
    );
  }
}
