import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../widgets/common_widgets.dart';

const String _currentPackage = 'com.oradevs.netlify_manager';
const String _appListUrl = 'https://oradevs.com/app-list.json';

class _AppItem {
  final String name;
  final String icon;
  final String url;
  final String type;

  const _AppItem({
    required this.name,
    required this.icon,
    required this.url,
    required this.type,
  });

  factory _AppItem.fromJson(Map<String, dynamic> json) => _AppItem(
    name: json['name'] as String,
    icon: json['icon'] as String,
    url: json['url'] as String,
    type: json['type'] as String? ?? 'free',
  );
}

class MoreAppsScreen extends StatefulWidget {
  const MoreAppsScreen({super.key});

  @override
  State<MoreAppsScreen> createState() => _MoreAppsScreenState();
}

class _MoreAppsScreenState extends State<MoreAppsScreen> {
  late Future<List<_AppItem>> _appsFuture;

  @override
  void initState() {
    super.initState();
    _appsFuture = _fetchApps();
  }

  Future<List<_AppItem>> _fetchApps() async {
    final dio = Dio();
    final response = await dio.get<String>(
      _appListUrl,
      options: Options(responseType: ResponseType.plain),
    );
    final data = jsonDecode(response.data!) as Map<String, dynamic>;
    final rawList = data['apps'] as List<dynamic>;
    return rawList
        .map((e) => _AppItem.fromJson(e as Map<String, dynamic>))
        .where((app) => !app.url.contains(_currentPackage))
        .toList();
  }

  Future<void> _openApp(_AppItem app) async {
    final uri = Uri.parse(app.url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open ${app.name}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GradientAppBar(title: 'More Apps', showBackButton: true),
      body: FutureBuilder<List<_AppItem>>(
        future: _appsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.primaryColor),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppTheme.errorColor,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Failed to load apps',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _appsFuture = _fetchApps()),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final apps = snapshot.data ?? [];

          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.72,
            ),
            itemCount: apps.length,
            itemBuilder: (context, index) {
              final app = apps[index];
              return _AppCard(app: app, onTap: () => _openApp(app));
            },
          );
        },
      ),
    );
  }
}

class _AppCard extends StatelessWidget {
  final _AppItem app;
  final VoidCallback onTap;

  const _AppCard({required this.app, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.cardColor,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                app.icon,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.apps,
                    color: AppTheme.primaryColor,
                    size: 32,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              app.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            if (app.type == 'paid')
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'PAID',
                  style: TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'FREE',
                  style: TextStyle(
                    color: AppTheme.primaryColor.withValues(alpha: 0.8),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
