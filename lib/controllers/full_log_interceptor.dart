import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class FullLogInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    debugPrint('HTTP ${options.method} ${options.uri.path}');
    super.onRequest(options, handler);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    debugPrint(
      'HTTP ${response.requestOptions.method} '
      '${response.requestOptions.uri.path} (${response.statusCode})',
    );
    super.onResponse(response, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      'HTTP ${err.requestOptions.method} '
      '${err.requestOptions.uri.path} failed '
      '(${err.response?.statusCode ?? 'network error'})',
    );
    super.onError(err, handler);
  }
}
