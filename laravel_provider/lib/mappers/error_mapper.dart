import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:laravel_provider/src/laravel_response.dart';

class LaravelErrorMapper {
  static AppFailure map(dynamic error) {
    if (error is! DioException) {
      if (error is AppFailure) {
        return error;
      }

      return ServerFailure(error.toString());
    }

    final dioError = error;
    final response = dioError.response;

    if (dioError.type == DioExceptionType.connectionTimeout ||
        dioError.type == DioExceptionType.receiveTimeout ||
        dioError.type == DioExceptionType.sendTimeout ||
        dioError.type == DioExceptionType.connectionError) {
      return const NetworkFailure();
    }

    if (response != null) {
      final data = response.data;
      final basicResponse = BasicResponseParser.tryParse(data);
      final msg = basicResponse?.error ?? basicResponse?.message;
      final code = basicResponse?.code;
      final publicMessage = AppFailure.publicApiText(msg);

      if (response.statusCode == 401) {
        return AuthFailure(
          msg ?? 'Authentication failed.',
          code,
          publicMessage,
        );
      }
      if (response.statusCode == 403) {
        // Prefer the `error` field: gates return `{"error": "...", "data":
        // {"code": "KYC_REQUIRED"|...}}` with no `message` (previously this
        // fell through to null → generic). Still user-facing text only —
        // `_friendlyMessage` strips anything technical downstream.
        final errorMsg = msg ?? 'Forbidden';

        return PermissionFailure(errorMsg, code, publicMessage);
      }
      if (response.statusCode == 404) {
        return NotFoundFailure(msg, code, publicMessage);
      }
      if (response.statusCode == 429) {
        return RateLimitFailure(
          msg ?? 'Too many requests.',
          code,
          publicMessage,
          response.headers.value('retry-after'),
        );
      }
      if (response.statusCode == 422) {
        return ValidationFailure(
          errors: basicResponse?.validation ?? {},
          message: basicResponse?.message,
          code: code,
          publicMessage: publicMessage,
        );
      }
      if (response.statusCode == 409) {
        return ConflictFailure(
          msg,
          code,
          publicMessage,
          mapFromJson(data is Map<String, dynamic> ? data['data'] : null),
        );
      }

      if (response.statusCode! >= 500) {
        final errorMsg = msg ?? 'Server error';

        return ServerFailure(errorMsg, code);
      }

      if (response.statusCode! >= 400) {
        final errorMsg = msg ?? dioError.message ?? 'Server error';

        return ServerFailure(errorMsg, code, publicMessage);
      }
    }

    return ServerFailure(dioError.message ?? 'An unexpected error occurred');
  }
}

extension BasicResponseParser on BasicResponse<dynamic> {
  static BasicResponse<dynamic>? tryParse(dynamic json) {
    if (json == null || json is! Map<String, dynamic>) return null;
    try {
      return BasicResponse<dynamic>.fromJson(json, (j) => null);
    } catch (_) {
      return null;
    }
  }
}
