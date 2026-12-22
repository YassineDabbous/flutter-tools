import 'package:core/core.dart';
import 'package:equatable/equatable.dart';

/// Base class for all application failures.
/// Renamed to AppFailure to avoid collision with Result.Failure.
abstract class AppFailure extends Equatable {
  final String? message;
  final String? code;

  /// Public text carried by an API error envelope.
  final String? publicMessage;
  final Map<String, dynamic>? details;
  const AppFailure([this.message, this.code, this.publicMessage, this.details]);

  String? get displayMessage =>
      publicMessage != null && prefersPublicMessages ? publicMessage : null;

  static bool get prefersPublicMessages {
    try {
      return Core.get<Config>().showBackendErrorMessages;
    } on StateError {
      return false;
    } on ArgumentError {
      return false;
    } on Exception {
      return false;
    }
  }

  /// Compatibility for public 4xx and formatted error envelopes whose API
  /// predates a dedicated public-message field.
  static String? publicApiText(String? value) {
    final text = value?.trim();
    if (text == null ||
        text.isEmpty ||
        text.length > 500 ||
        _technicalText.hasMatch(text) ||
        _messageKey.hasMatch(text)) {
      return null;
    }
    return value;
  }

  static final _technicalText = RegExp(
    r'\\|[\r\n]|<[^>]+>|SQLSTATE|exception|no query results for model|stack trace|vendor/|/var/www/|undefined (variable|method)|syntax error',
    caseSensitive: false,
  );
  static final _messageKey = RegExp(r'^[a-z][a-z0-9_.-]*$');

  @override
  List<Object?> get props => [message, code, publicMessage, details];
}

class NetworkFailure extends AppFailure {
  const NetworkFailure([
    super.message = 'Network connection problem.',
    super.code,
  ]);
}

class AuthFailure extends AppFailure {
  const AuthFailure([
    super.message = 'Authentication failed.',
    super.code,
    super.publicMessage,
  ]);
}

class ValidationFailure extends AppFailure {
  final Map<String, dynamic> errors;
  const ValidationFailure({
    this.errors = const {},
    String? message,
    String? code,
    String? publicMessage,
  }) : super(message ?? 'Validation failed.', code, publicMessage);

  @override
  List<Object?> get props => [super.props, errors];
}

class ServerFailure extends AppFailure {
  const ServerFailure([
    super.message = 'Internal server error.',
    super.code,
    super.publicMessage,
  ]);
}

class RateLimitFailure extends AppFailure {
  const RateLimitFailure([
    super.message = 'Too many requests.',
    super.code,
    super.publicMessage,
    this.retryAfter,
    this.retryAt,
  ]);

  final String? retryAfter;
  final DateTime? retryAt;

  @override
  List<Object?> get props => [super.props, retryAfter, retryAt];
}

class ConflictFailure extends AppFailure {
  const ConflictFailure([
    super.message = 'Conflict error.',
    super.code,
    super.publicMessage,
    super.details,
  ]);
}

class NotFoundFailure extends AppFailure {
  const NotFoundFailure([
    super.message = 'Resource not found.',
    super.code,
    super.publicMessage,
  ]);
}

class PermissionFailure extends AppFailure {
  const PermissionFailure([
    super.message = 'Permission denied.',
    super.code,
    super.publicMessage,
  ]);
}
