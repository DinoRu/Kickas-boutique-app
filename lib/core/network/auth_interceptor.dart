import 'dart:async';

import 'package:dio/dio.dart';

import '../storage/token_storage.dart';

/// Ajoute le jeton d'accès et le renouvelle sur un 401.
///
/// - Un seul `/auth/refresh` à la fois : les requêtes qui tombent en 401 pendant
///   un renouvellement attendent le même résultat.
/// - Le refresh token change à chaque renouvellement (rotation) : le nouveau couple
///   est toujours enregistré.
/// - Échec du renouvellement : jetons effacés et [onSessionExpired] appelé
///   (l'AuthBloc renvoie alors vers la connexion).
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._storage, this._refreshClient, {required this.onSessionExpired});

  final TokenStorage _storage;
  final Dio _refreshClient;
  final void Function() onSessionExpired;

  Future<String?>? _refreshing;

  static const skipAuth = 'skipAuth';
  static const _retried = 'authRetried';

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.extra[skipAuth] != true) {
      final tokens = await _storage.read();
      if (tokens != null) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    final eligible =
        err.response?.statusCode == 401 && request.extra[skipAuth] != true && request.extra[_retried] != true;
    if (!eligible) return handler.next(err);

    final newAccess = await (_refreshing ??= _refresh().whenComplete(() => _refreshing = null));
    if (newAccess == null) {
      onSessionExpired();
      return handler.next(err);
    }
    try {
      request.extra[_retried] = true;
      request.headers['Authorization'] = 'Bearer $newAccess';
      final response = await _refreshClient.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  Future<String?> _refresh() async {
    final tokens = await _storage.read();
    if (tokens == null) return null;
    try {
      final res = await _refreshClient.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refresh_token': tokens.refreshToken},
      );
      final fresh = AuthTokens.fromJson(res.data!);
      await _storage.write(fresh);
      return fresh.accessToken;
    } catch (_) {
      await _storage.clear();
      return null;
    }
  }
}
