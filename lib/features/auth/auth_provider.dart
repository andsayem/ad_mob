import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:riverpod/legacy.dart';
import '../../core/constants.dart';
import '../../core/api_client.dart';
import '../../core/error_handler.dart';
import '../../core/home_widget_bridge.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthState {
  final AuthStatus status;
  final String? error;
  final String? maskedToken;

  const AuthState({
    this.status = AuthStatus.initial,
    this.error,
    this.maskedToken,
  });

  AuthState copyWith({AuthStatus? status, String? error, String? maskedToken}) {
    return AuthState(
      status: status ?? this.status,
      error: error,
      maskedToken: maskedToken ?? this.maskedToken,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final FlutterSecureStorage _secureStorage;
  final ApiClient _apiClient;

  AuthNotifier(this._secureStorage, this._apiClient) : super(const AuthState());

  Future<void> checkAuth() async {
    state = state.copyWith(status: AuthStatus.loading);
    String? token;
    try {
      token = await _secureStorage.read(key: AppConstants.tokenKey);
    } catch (_) {
      // Unreadable storage — treat as signed out.
    }
    if (token == null || token.isEmpty) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      HomeWidgetBridge.setToken(null);
      return;
    }

    try {
      // Validate token
      await _apiClient.get('/sites');
    } catch (e) {
      if (_isRejectedToken(e)) {
        // Token revoked or expired — the only case that signs the user out.
        await _secureStorage.delete(key: AppConstants.tokenKey);
        HomeWidgetBridge.setToken(null);
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
      // Offline, timeout or a Netlify outage says nothing about the token:
      // keep the session; screens show their own errors and retry.
    }
    state = AuthState(
      status: AuthStatus.authenticated,
      maskedToken: _maskToken(token),
    );
    HomeWidgetBridge.setToken(token);
  }

  static bool _isRejectedToken(Object error) =>
      error is AppException &&
      (error.statusCode == 401 || error.statusCode == 403);

  Future<void> login(String token) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      // Temporarily set token for validation
      await _secureStorage.write(key: AppConstants.tokenKey, value: token);

      // Validate by calling sites endpoint
      await _apiClient.get('/sites');

      state = AuthState(
        status: AuthStatus.authenticated,
        maskedToken: _maskToken(token),
      );
      HomeWidgetBridge.setToken(token);
    } catch (e) {
      await _secureStorage.delete(key: AppConstants.tokenKey);
      state = AuthState(
        status: AuthStatus.error,
        error: _isRejectedToken(e)
            ? 'Invalid token. Please check and try again.'
            : 'Could not reach Netlify: $e',
      );
    }
  }

  Future<void> logout() async {
    await _secureStorage.delete(key: AppConstants.tokenKey);
    HomeWidgetBridge.setToken(null);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  String _maskToken(String token) {
    if (token.length <= 8) return '••••••••';
    return '${token.substring(0, 4)}${'•' * (token.length - 8)}${token.substring(token.length - 4)}';
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    ref.read(flutterSecureStorageProvider),
    ref.read(apiClientProvider),
  );
});
