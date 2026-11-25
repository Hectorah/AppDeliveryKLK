import 'package:dio/dio.dart';

import '../config/app_env.dart';
import 'api_exception.dart';
import 'token_storage.dart';

class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    Dio? dio,
    void Function(String reason)? onSessionRevoked,
  })  : _tokenStorage = tokenStorage,
        _onSessionRevoked = onSessionRevoked,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppEnv.apiBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                headers: {'Accept': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (e, handler) {
          final status = e.response?.statusCode;
          final data = e.response?.data;
          final code = data is Map ? data['code']?.toString() : null;
          if (status == 401 &&
              (code == 'ACCOUNT_DISABLED' || code == 'SESSION_REVOKED')) {
            final msg = (data is Map && data['message'] is String)
                ? data['message'] as String
                : 'Tu sesión fue cerrada por el administrador.';
            _onSessionRevoked?.call(msg);
          }
          handler.next(e);
        },
      ),
    );
  }

  final Dio _dio;
  final TokenStorage _tokenStorage;
  void Function(String reason)? _onSessionRevoked;

  Dio get dio => _dio;

  void setSessionRevokedHandler(void Function(String reason) handler) {
    _onSessionRevoked = handler;
  }

  void updateBaseUrl(String baseUrl) {
    if (baseUrl.trim().isNotEmpty) {
      _dio.options.baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
  }

  Future<Response<T>> get<T>(String path, {Map<String, dynamic>? query}) async {
    try {
      return await _dio.get<T>(path, queryParameters: query);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Response<T>> post<T>(String path, {Object? data}) async {
    try {
      return await _dio.post<T>(path, data: data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Response<T>> patch<T>(String path, {Object? data}) async {
    try {
      return await _dio.patch<T>(path, data: data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  ApiException _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String message = 'Error de conexión con el servidor';
    if (data is Map && data['message'] is String) {
      message = data['message'] as String;
    } else if (e.message != null) {
      message = e.message!;
    }
    return ApiException(message, statusCode: status, data: data);
  }
}
