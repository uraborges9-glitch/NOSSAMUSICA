import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Stripe payment service using Supabase Edge Functions + Stripe Checkout (web redirect).
/// Works on all platforms (web, Android, iOS) without native Stripe SDK.
/// Guests (not logged in) can start a checkout: the Edge Function does not
/// require a user session JWT and uses the server-side Stripe secret key.
class StripeService {
  static StripeService? _instance;
  static StripeService get instance => _instance ??= StripeService._();
  StripeService._();

  /// Official production domain used for every Stripe redirect.
  static const String baseUrl = 'https://nossamusica.app.br';
  static const String successUrl =
      '$baseUrl/sucesso?session_id={CHECKOUT_SESSION_ID}';
  static const String cancelUrl = '$baseUrl/';

  final _client = Supabase.instance.client;

  String _extractError(dynamic data, String fallback) {
    if (data is Map) {
      final msg = data['error'] ?? data['message'];
      if (msg != null && msg.toString().isNotEmpty) return msg.toString();
    }
    return fallback;
  }

  /// Creates a Stripe Checkout Session and opens the payment URL.
  /// Returns true if the URL was launched successfully.
  Future<bool> launchCheckout({
    required String packageId,
    String? userId,
    String? userEmail,
    String? userName,
    String? userPhone,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'create-checkout-session',
        body: {
          'packageId': packageId,
          if (userId != null && userId.isNotEmpty) 'userId': userId,
          if (userEmail != null && userEmail.isNotEmpty) 'userEmail': userEmail,
          if (userName != null && userName.isNotEmpty) 'userName': userName,
          if (userPhone != null && userPhone.isNotEmpty) 'userPhone': userPhone,
          'successUrl': successUrl,
          'cancelUrl': cancelUrl,
        },
      );

      final data = response.data;
      if (data is! Map || data['error'] != null) {
        throw Exception(
          _extractError(data, 'Erro ao criar sessão de pagamento'),
        );
      }

      final checkoutUrl = data['checkoutUrl'] as String?;
      if (checkoutUrl == null || checkoutUrl.isEmpty) {
        throw Exception('URL de checkout não recebida');
      }

      final uri = Uri.parse(checkoutUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return true;
      }
      return false;
    } on FunctionException catch (e) {
      debugPrint(
        'StripeService.launchCheckout FunctionException '
        'status=${e.status} details=${e.details}',
      );
      throw Exception(
        _extractError(
          e.details,
          'Falha ao criar pagamento (HTTP ${e.status}).',
        ),
      );
    } catch (e) {
      debugPrint('StripeService.launchCheckout error: $e');
      rethrow;
    }
  }

  /// Confirms a completed Stripe Checkout Session and adds credits.
  Future<Map<String, dynamic>> confirmPayment(String sessionId) async {
    try {
      final response = await _client.functions.invoke(
        'confirm-checkout-payment',
        body: {'sessionId': sessionId},
      );

      final data = response.data;
      if (data is! Map || data['error'] != null) {
        throw Exception(_extractError(data, 'Erro ao confirmar pagamento'));
      }
      return Map<String, dynamic>.from(data);
    } on FunctionException catch (e) {
      debugPrint(
        'StripeService.confirmPayment FunctionException '
        'status=${e.status} details=${e.details}',
      );
      throw Exception(
        _extractError(
          e.details,
          'Falha ao confirmar pagamento (HTTP ${e.status}).',
        ),
      );
    }
  }
}
