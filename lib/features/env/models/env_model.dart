class NetlifyEnvVar {
  final String key;
  final List<NetlifyEnvValue> values;
  final List<String> scopes;
  final bool isSecret;

  NetlifyEnvVar({
    required this.key,
    required this.values,
    this.scopes = const [],
    this.isSecret = false,
  });

  factory NetlifyEnvVar.fromJson(Map<String, dynamic> json) {
    return NetlifyEnvVar(
      key: json['key'] ?? '',
      values:
          (json['values'] as List<dynamic>?)
              ?.map((v) => NetlifyEnvValue.fromJson(v as Map<String, dynamic>))
              .toList() ??
          [],
      scopes:
          (json['scopes'] as List<dynamic>?)?.map((s) => s.toString()).toList() ??
          const [],
      isSecret: json['is_secret'] == true,
    );
  }

  String? get latestValue {
    if (values.isEmpty) return null;
    return values.first.value;
  }
}

class NetlifyEnvValue {
  final String? value;
  final String? context;
  final String? id;
  final String? contextParameter;

  NetlifyEnvValue({this.value, this.context, this.id, this.contextParameter});

  factory NetlifyEnvValue.fromJson(Map<String, dynamic> json) {
    return NetlifyEnvValue(
      value: json['value'] as String?,
      context: json['context'] as String?,
      id: json['id'] as String?,
      contextParameter: json['context_parameter'] as String?,
    );
  }
}
