import 'dart:async';
import 'package:dio/dio.dart';

/// Self-Healing Service — retries failed requests (400, 429, 5xx, network)
/// with exponential back-off without breaking the user experience.
/// It does not call any AI provider: all AI traffic goes through Ventura.
class SelfHealingService {
  SelfHealingService._();
  static final SelfHealingService instance = SelfHealingService._();

  static const int _maxRetries = 3;
  static const Duration _retryDelay = Duration(seconds: 2);

  /// Wraps any async operation with retry logic.
  Future<T> execute<T>({
    required Future<T> Function() operation,
    required String operationName,
    Map<String, dynamic>? context,
    void Function(String status)? onStatusUpdate,
  }) async {
    int attempt = 0;
    dynamic lastError;

    while (attempt < _maxRetries) {
      try {
        final result = await operation();
        if (attempt > 0) {
          onStatusUpdate?.call('✅ Recuperado após $attempt tentativa(s)');
        }
        return result;
      } catch (e) {
        lastError = e;
        attempt++;

        if (attempt >= _maxRetries) break;

        final errorCode = _extractErrorCode(e);
        if (!_isRetryableError(errorCode)) {
          rethrow;
        }

        onStatusUpdate?.call(
          'Erro $errorCode detectado — tentando novamente...',
        );
        await Future.delayed(_retryDelay * attempt);
      }
    }

    throw Exception(
      'Operação "$operationName" falhou após $_maxRetries tentativas. '
      'Último erro: ${lastError.toString()}',
    );
  }

  /// Wraps a Dio HTTP call with retry logic.
  Future<Response<T>> executeHttp<T>({
    required Future<Response<T>> Function() httpCall,
    required String operationName,
    void Function(String status)? onStatusUpdate,
  }) async {
    return execute<Response<T>>(
      operation: httpCall,
      operationName: operationName,
      onStatusUpdate: onStatusUpdate,
    );
  }

  int _extractErrorCode(dynamic error) {
    if (error is DioException) {
      return error.response?.statusCode ?? 0;
    }
    final msg = error.toString();
    final match = RegExp(r'\b(4\d{2}|5\d{2})\b').firstMatch(msg);
    if (match != null) return int.tryParse(match.group(0)!) ?? 0;
    return 0;
  }

  bool _isRetryableError(int code) {
    // 401 is NOT retryable: the API key is wrong and retrying never helps.
    return [400, 429, 500, 502, 503].contains(code) || code == 0;
  }
}
