class NetlifyDeploy {
  final String id;
  final String? siteId;
  final String? state;
  final String? name;
  final String? url;
  final String? sslUrl;
  final String? adminUrl;
  final String? deployUrl;
  final String? deploySslUrl;
  final String? commitRef;
  final String? commitMessage;
  final String? branch;
  final String? errorMessage;
  final String? title;
  final String? context;
  final int? deployTime;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? publishedAt;
  final String? screenshotUrl;
  final String? framework;
  final String? logAccessToken;
  final bool locked;

  NetlifyDeploy({
    required this.id,
    this.siteId,
    this.state,
    this.name,
    this.url,
    this.sslUrl,
    this.adminUrl,
    this.deployUrl,
    this.deploySslUrl,
    this.commitRef,
    this.commitMessage,
    this.branch,
    this.errorMessage,
    this.title,
    this.context,
    this.deployTime,
    this.createdAt,
    this.updatedAt,
    this.publishedAt,
    this.screenshotUrl,
    this.framework,
    this.logAccessToken,
    this.locked = false,
  });

  factory NetlifyDeploy.fromJson(Map<String, dynamic> json) {
    return NetlifyDeploy(
      id: json['id'] ?? '',
      siteId: json['site_id'] as String?,
      state: json['state'] as String?,
      name: json['name'] as String?,
      url: json['url'] as String?,
      sslUrl: json['ssl_url'] as String?,
      adminUrl: json['admin_url'] as String?,
      deployUrl: json['deploy_url'] as String?,
      deploySslUrl: json['deploy_ssl_url'] as String?,
      commitRef: json['commit_ref'] as String?,
      commitMessage: json['commit_message'] as String?,
      branch: json['branch'] as String?,
      errorMessage: json['error_message'] as String?,
      title: json['title'] as String?,
      context: json['context'] as String?,
      deployTime: json['deploy_time'] as int?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'])
          : null,
      publishedAt: json['published_at'] != null
          ? DateTime.tryParse(json['published_at'])
          : null,
      screenshotUrl: json['screenshot_url'] as String?,
      framework: json['framework'] as String?,
      logAccessToken: json['log_access_token'] as String?,
      locked: json['locked'] == true,
    );
  }

  bool get isReady => state == 'ready';
  bool get isBuilding =>
      state == 'building' ||
      state == 'enqueued' ||
      state == 'uploading' ||
      state == 'processing' ||
      state == 'preparing';

  /// Deploys that can still be cancelled (queued, building or never uploaded).
  bool get isCancellable => isBuilding || state == 'new';
  bool get isError => state == 'error';
}
