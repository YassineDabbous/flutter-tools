import 'package:dio/dio.dart';
import 'package:core/core.dart';
import '../interceptors/interceptors.dart';

class DioClientFactory {
  static Dio createDio(String baseUrl) {
    return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
  }

  static void addInterceptors(
    Dio dio, {
    required Config config,
    required AuthLocalManager authManager,
    required SharedPrefHelper prefHelper,
    Map<String, String> Function()? extraHeaders,
    bool debug = false,
    bool refreshTokens = true,
    bool logPayloads = true,
    Interceptor? sessionInterceptor,
  }) {
    final interceptors = [
      AuthInterceptor(config, authManager, prefHelper),
      if (extraHeaders != null) ExtraHeadersInterceptor(extraHeaders),
      ?sessionInterceptor,
      if (refreshTokens) TokenRefreshInterceptor(authManager, dio),
      RetryInterceptor(dio),
      OfflineQueueInterceptor(),
    ];

    if (debug) {
      interceptors.add(
        logPayloads
            ? PrettyLogInterceptor(
                logPrint: (o) => Object().logNet.info(o.toString()),
              )
            : _RequestStatusLogger(),
      );
    }

    dio.interceptors.addAll(interceptors);
  }
}

/// Log only method and HTTP status. URLs, headers, and payloads may contain
/// credentials even outside the auth routes.
class _RequestStatusLogger extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    Object().logNet.info(
      '${response.requestOptions.method} HTTP ${response.statusCode}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException error, ErrorInterceptorHandler handler) {
    Object().logNet.info(
      '${error.requestOptions.method} failed: ${error.response?.statusCode ?? error.type.name}',
    );
    handler.next(error);
  }
}
