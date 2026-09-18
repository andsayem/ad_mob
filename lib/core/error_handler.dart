import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class AppException implements Exception {
  final String message;
  final int? statusCode;

  AppException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ErrorHandler {
  ErrorHandler._();

  static AppException handle(dynamic error) {
    if (error is DioException) {
      return _handleDioError(error);
    }
    return AppException('An unexpected error occurred');
  }

  static AppException _handleDioError(DioException error) {
    if (kDebugMode && error.response != null) {
      debugPrint(
        '[api] ${error.requestOptions.method} ${error.requestOptions.path} '
        '-> ${error.response?.statusCode}: ${error.response?.data}',
      );
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return AppException('Connection timed out. Please try again.');
      case DioExceptionType.badResponse:
        return _handleStatusCode(
          error.response?.statusCode,
          _apiMessage(error.response?.data),
        );
      case DioExceptionType.cancel:
        return AppException('Request was cancelled');
      case DioExceptionType.connectionError:
        return AppException('No internet connection');
      default:
        return AppException('An unexpected error occurred');
    }
  }

  /// Extracts Netlify's human-readable error message from a response body.
  static String? _apiMessage(dynamic data) {
    if (data is Map) {
      final message = data['message'] ?? data['error'] ?? data['errors'];
      if (message is String && message.isNotEmpty) return message;
      if (message != null) return message.toString();
    }
    return null;
  }

  static AppException _handleStatusCode(int? statusCode, [String? message]) {
    switch (statusCode) {
      case 400:
      case 409:
      case 422:
        return AppException(
          message ?? 'The request was rejected (HTTP $statusCode)',
          statusCode: statusCode,
        );
      case 401:
        return AppException(
          'Invalid token. Please re-authenticate.',
          statusCode: 401,
        );
      case 403:
        return AppException(
          'Permission denied. Check your token permissions.',
          statusCode: 403,
        );
      case 404:
        return AppException('Resource not found.', statusCode: 404);
      case 405:
        return AppException(
          message ?? 'Netlify does not allow this action here.',
          statusCode: 405,
        );
      case 429:
        return AppException(
          'Rate limit exceeded. Please wait before trying again.',
          statusCode: 429,
        );
      case 500:
        return AppException(
          'Netlify server error. Please try again later.',
          statusCode: 500,
        );
      default:
        return AppException(
          'Something went wrong (HTTP $statusCode)',
          statusCode: statusCode,
        );
    }
  }
}
