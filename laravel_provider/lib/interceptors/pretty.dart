import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import 'request_scope.dart';

class PrettyLogInterceptor extends PrettyDioLogger {
  PrettyLogInterceptor({
    super.requestHeader = true,
    super.requestBody = true,
    super.responseBody = true,
    super.responseHeader = true,
    super.error = true,
    super.compact = true,
    super.maxWidth = 160,
    super.logPrint,
  });

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra[kSensitiveRequestExtra] == true) {
      handler.next(options);
      return;
    }
    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.extra[kSensitiveRequestExtra] == true) {
      handler.next(response);
      return;
    }
    if (response.realUri.path.contains('home') ||
        response.realUri.path.contains('customization')) {
      handler.next(response);
      return;
    }
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.requestOptions.extra[kSensitiveRequestExtra] == true) {
      handler.next(err);
      return;
    }

    final response = err.response;
    if (response != null) {
      final location = response.headers.value('location');
      if (location != null) {
        Object().logNet.info(
          'HTTP ${response.statusCode} ${err.requestOptions.method} '
          '${err.requestOptions.uri} Location: $location',
        );
      }
    }

    super.onError(err, handler);
  }
}
