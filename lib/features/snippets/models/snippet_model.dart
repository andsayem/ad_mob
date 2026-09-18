class NetlifySnippet {
  final String? id;
  final String? siteId;
  final String? title;
  final String? generalContent;
  final String? generalPosition;
  final String? goal;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  NetlifySnippet({
    this.id,
    this.siteId,
    this.title,
    this.generalContent,
    this.generalPosition,
    this.goal,
    this.createdAt,
    this.updatedAt,
  });

  factory NetlifySnippet.fromJson(Map<String, dynamic> json) {
    return NetlifySnippet(
      id: json['id']?.toString(),
      siteId: json['site_id'] as String?,
      title: json['title'] as String?,
      generalContent: json['general'] as String?,
      generalPosition: json['general_position']?.toString(),
      goal: json['goal'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'])
          : null,
    );
  }
}
