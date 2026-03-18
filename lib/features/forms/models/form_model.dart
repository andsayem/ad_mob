class NetlifyForm {
  final String id;
  final String? siteId;
  final String? name;
  final String? paths;
  final int? submissionCount;
  final DateTime? createdAt;

  NetlifyForm({
    required this.id,
    this.siteId,
    this.name,
    this.paths,
    this.submissionCount,
    this.createdAt,
  });

  factory NetlifyForm.fromJson(Map<String, dynamic> json) {
    return NetlifyForm(
      id: json['id'] ?? '',
      siteId: json['site_id'] as String?,
      name: json['name'] as String?,
      paths: json['paths'] != null ? json['paths'].toString() : null,
      submissionCount: json['submission_count'] as int?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
    );
  }
}
