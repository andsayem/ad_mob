class NetlifySite {
  final String id;
  final String? name;
  final String? url;
  final String? sslUrl;
  final String? adminUrl;
  final String? screenshotUrl;
  final String? customDomain;
  final String? defaultDomain;
  final String? buildImage;
  final String? repoUrl;
  final String? repoBranch;
  final String? buildCommand;
  final String? publishDir;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool? managedDns;
  final bool? ssl;
  final Map<String, dynamic>? buildSettings;
  final Map<String, dynamic>? capabilities;
  final String? accountId;
  final String? accountSlug;
  final String? publishedDeployId;
  final bool publishedDeployLocked;

  NetlifySite({
    required this.id,
    this.name,
    this.url,
    this.sslUrl,
    this.adminUrl,
    this.screenshotUrl,
    this.customDomain,
    this.defaultDomain,
    this.buildImage,
    this.repoUrl,
    this.repoBranch,
    this.buildCommand,
    this.publishDir,
    this.createdAt,
    this.updatedAt,
    this.managedDns,
    this.ssl,
    this.buildSettings,
    this.capabilities,
    this.accountId,
    this.accountSlug,
    this.publishedDeployId,
    this.publishedDeployLocked = false,
  });

  factory NetlifySite.fromJson(Map<String, dynamic> json) {
    return NetlifySite(
      id: json['id'] ?? json['site_id'] ?? '',
      name: json['name'] as String?,
      url: json['url'] as String?,
      sslUrl: json['ssl_url'] as String?,
      adminUrl: json['admin_url'] as String?,
      screenshotUrl: json['screenshot_url'] as String?,
      customDomain: json['custom_domain'] as String?,
      defaultDomain: json['default_domain'] as String?,
      buildImage: json['build_image'] as String?,
      repoUrl:
          (json['build_settings'] as Map<String, dynamic>?)?['repo_url']
              as String?,
      repoBranch:
          (json['build_settings'] as Map<String, dynamic>?)?['repo_branch']
              as String?,
      buildCommand:
          (json['build_settings'] as Map<String, dynamic>?)?['cmd'] as String?,
      publishDir:
          (json['build_settings'] as Map<String, dynamic>?)?['dir'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'])
          : null,
      managedDns: json['managed_dns'] as bool?,
      ssl: json['ssl'] as bool?,
      buildSettings: json['build_settings'] as Map<String, dynamic>?,
      capabilities: json['capabilities'] as Map<String, dynamic>?,
      accountId: json['account_id'] as String?,
      accountSlug: json['account_slug'] as String?,
      publishedDeployId:
          (json['published_deploy'] as Map<String, dynamic>?)?['id'] as String?,
      publishedDeployLocked:
          (json['published_deploy'] as Map<String, dynamic>?)?['locked'] ==
          true,
    );
  }
}
