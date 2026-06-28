class NetlifyEnvVar {
  final String key;
  final List<NetlifyEnvValue> values;

  NetlifyEnvVar({required this.key, required this.values});

  factory NetlifyEnvVar.fromJson(Map<String, dynamic> json) {
    return NetlifyEnvVar(
      key: json['key'] ?? '',
      values:
          (json['values'] as List<dynamic>?)
              ?.map((v) => NetlifyEnvValue.fromJson(v as Map<String, dynamic>))
              .toList() ??
          [],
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

  NetlifyEnvValue({this.value, this.context, this.id});

  factory NetlifyEnvValue.fromJson(Map<String, dynamic> json) {
    return NetlifyEnvValue(
      value: json['value'] as String?,
      context: json['context'] as String?,
      id: json['id'] as String?,
    );
  }
}
