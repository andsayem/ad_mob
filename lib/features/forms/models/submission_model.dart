class NetlifySubmission {
  final String id;
  final int? number;
  final String? email;
  final String? name;
  final String? summary;
  final String? body;
  final Map<String, dynamic> data;
  final DateTime? createdAt;

  NetlifySubmission({
    required this.id,
    this.number,
    this.email,
    this.name,
    this.summary,
    this.body,
    this.data = const {},
    this.createdAt,
  });

  factory NetlifySubmission.fromJson(Map<String, dynamic> json) {
    return NetlifySubmission(
      id: json['id']?.toString() ?? '',
      number: json['number'] as int?,
      email: json['email'] as String?,
      name: json['name'] as String?,
      summary: json['summary'] as String?,
      body: json['body'] as String?,
      data: json['data'] is Map
          ? Map<String, dynamic>.from(json['data'] as Map)
          : const {},
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
    );
  }

  /// Submitted field values, excluding Netlify's internal metadata keys.
  Map<String, String> get fields {
    const internal = {'ip', 'user_agent', 'referrer'};
    return {
      for (final e in data.entries)
        if (!internal.contains(e.key) && e.value != null)
          e.key: e.value.toString(),
    };
  }
}
