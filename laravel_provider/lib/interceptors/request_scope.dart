import 'package:dio/dio.dart';

/// Extra keys for requests that must remain inside the scope that started them.
const kRequestScopeValidatorExtra = 'requestScopeValidator';
const kNoAutomaticRetryExtra = 'noAutomaticRetry';
const kNoAuthReplayExtra = 'noAuthReplay';
const kSensitiveRequestExtra = 'sensitiveRequest';

/// Confirms a delayed or replayed request still belongs to its original scope.
bool requestScopeIsCurrent(RequestOptions options) {
  final validator = options.extra[kRequestScopeValidatorExtra];
  if (validator == null) return true;
  if (validator is! bool Function()) return false;
  try {
    return validator();
  } catch (_) {
    return false;
  }
}

/// Rejects a request before authentication or active-scope headers are added.
DioException requestScopeChanged(RequestOptions options) => DioException(
  requestOptions: options,
  type: DioExceptionType.cancel,
  message: 'Request scope changed before dispatch.',
);
