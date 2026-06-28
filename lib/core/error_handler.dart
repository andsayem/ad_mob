import 'package:dio/dio.dart';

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
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return AppException('Connection timed out. Please try again.');
      case DioExceptionType.badResponse:
        return _handleStatusCode(error.response?.statusCode);
      case DioExceptionType.cancel:
        return AppException('Request was cancelled');
      case DioExceptionType.connectionError:
        return AppException('No internet connection');
      default:
        return AppException('An unexpected error occurred');
    }
  }

  static AppException _handleStatusCode(int? statusCode) {
    switch (statusCode) {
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
