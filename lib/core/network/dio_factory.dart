import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';
import '../storage/token_storage.dart';
import 'auth_interceptor.dart';

abstract final class DioFactory {
  static BaseOptions _options() => BaseOptions(
    baseUrl: Env.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    headers: {'Accept': 'application/json'},
  );

  static Dio create({required TokenStorage storage, required void Function() onSessionExpired}) {
    final dio = Dio(_options());
    // Client sans intercepteur d'auth : sert au refresh et à rejouer la requête.
    final bare = Dio(_options());
    dio.interceptors.add(AuthInterceptor(storage, bare, onSessionExpired: onSessionExpired));
    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(requestBody: false, responseBody: false, logPrint: (o) => debugPrint(o.toString())),
      );
    }
    return dio;
  }
}
