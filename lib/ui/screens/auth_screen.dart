import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/notifications/notifications_provider.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _tokenController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscureToken = true;
  bool _demoLoading = false;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      SharedPreferences.getInstance().then(
        (prefs) => prefs.remove(demoSessionKey),
      );
      ref.read(authProvider.notifier).login(_tokenController.text.trim());
    }
  }

  Future<void> _demoLogin() async {
    setState(() => _demoLoading = true);
    try {
      final dio = Dio();
      // Fetched as plain text and decoded here: some networks/proxies serve
      // the file without an application/json content type, in which case Dio
      // hands back a String instead of a Map.
      final response = await dio.get<String>(
        'https://n8n.oradevs.com/netlify-demo-account.json',
        options: Options(
          responseType: ResponseType.plain,
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
      final token = _parseDemoToken(response.data);
      if (token == null) {
        throw const FormatException('Demo account is unavailable right now');
      }
      _tokenController.text = token;
      setState(() => _demoLoading = false);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(demoSessionKey, true);
      ref.read(authProvider.notifier).login(token);
    } catch (e) {
      if (!mounted) return;
      setState(() => _demoLoading = false);
      final reason = switch (e) {
        FormatException(:final message) => message,
        DioException() => 'Check your internet connection and try again',
        _ => e.toString(),
      };
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Demo login failed: $reason'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  /// Extracts the token from the demo account payload, tolerating a body
  /// that is JSON text, double-encoded JSON, or not JSON at all (e.g. an HTML
  /// captive-portal page). Returns null when no usable token is present.
  static String? _parseDemoToken(String? body) {
    if (body == null) return null;
    Object? decoded = body.trim();
    try {
      // A JSON string containing JSON ("{\"token\":...}") decodes twice.
      for (var i = 0; i < 2 && decoded is String; i++) {
        decoded = jsonDecode(decoded);
      }
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final token = decoded['token'];
    if (token is! String || token.trim().isEmpty) return null;
    return token.trim();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: (_demoLoading || authState.status == AuthStatus.loading)
            ? null
            : _demoLogin,
        backgroundColor: AppTheme.accentColor,
        foregroundColor: AppTheme.backgroundColor,
        icon: _demoLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppTheme.backgroundColor,
                ),
              )
            : const Icon(Icons.play_circle_outline, size: 22),
        label: Text(
          _demoLoading ? 'Loading...' : 'Demo Login',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.backgroundColor, AppTheme.surfaceColor],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo / Icon
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppTheme.headerGradient,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Image.asset(
                        'assets/logo.png',
                        width: 80,
                        height: 80,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Title
                    const Text(
                      'Netlify Manager',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Manage your Netlify sites on the go',
                      style: TextStyle(fontSize: 14, color: Colors.white54),
                    ),
                    const SizedBox(height: 48),

                    // Token Input
                    TextFormField(
                      controller: _tokenController,
                      obscureText: _obscureToken,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Personal Access Token',
                        labelStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(
                          Icons.key,
                          color: AppTheme.primaryColor,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureToken
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: Colors.white38,
                          ),
                          onPressed: () =>
                              setState(() => _obscureToken = !_obscureToken),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your access token';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 12),

                    // Help text
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Generate at: app.netlify.com/user/applications#personal-access-tokens',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withOpacity(0.3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Error
                    if (authState.error != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: AppTheme.errorColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.errorColor.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 20,
                              color: AppTheme.errorColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                authState.error!,
                                style: const TextStyle(
                                  color: AppTheme.errorColor,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Login Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: authState.status == AuthStatus.loading
                            ? null
                            : _submit,
                        child: authState.status == AuthStatus.loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Connect to Netlify'),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
