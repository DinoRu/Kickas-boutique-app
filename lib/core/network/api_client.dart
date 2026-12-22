import 'package:dio/dio.dart';

import '../error/app_exception.dart';

typedef Json = Map<String, dynamic>;

/// Point d'entrée unique vers l'API `/api/v1`.
///
/// Les sources de données appellent ces méthodes et ne voient jamais
/// [DioException] : toute erreur devient une [AppException] avec le message
/// `detail` de l'API.
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  Future<T> get<T>(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get<T>(path, queryParameters: _clean(query)));

  Future<T> post<T>(String path, {Object? data, Map<String, dynamic>? query, Options? options}) =>
      _send(() => _dio.post<T>(path, data: data, queryParameters: _clean(query), options: options));

  Future<T> put<T>(String path, {Object? data}) => _send(() => _dio.put<T>(path, data: data));

  Future<T> delete<T>(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.delete<T>(path, queryParameters: _clean(query)));

  Future<T> _send<T>(Future<Response<T>> Function() call) async {
    try {
      final res = await call();
      return res.data as T;
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  static Map<String, dynamic>? _clean(Map<String, dynamic>? query) {
    if (query == null) return null;
    return {
      for (final e in query.entries)
        if (e.value != null && e.value != '') e.key: e.value,
    };
  }
}

AppException mapDioError(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.sendTimeout:
      return const AppException.network();
    default:
      break;
  }
  final status = e.response?.statusCode;
  if (status == 401) return const AppException.unauthorized();
  final data = e.response?.data;
  final detail = data is Map ? data['detail'] : null;
  final message = switch (detail) {
    final String s => s,
    // Erreur de validation FastAPI : liste de {msg, loc…}.
    final List<dynamic> l => l.map((x) => x is Map ? x['msg']?.toString() : null).whereType<String>().join(' · '),
    _ => status != null ? 'Erreur $status' : null,
  };
  if (message == null || message.isEmpty) return const AppException.unknown();
  return AppException(message, statusCode: status);
}
