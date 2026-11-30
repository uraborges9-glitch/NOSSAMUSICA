import 'package:supabase_flutter/supabase_flutter.dart';

/// Subdomínio de indicação do Streaming Nossa Música.
class ReferralService {
  ReferralService._();
  static final ReferralService instance = ReferralService._();

  static const String baseDomain = 'nossamusica.app.br';
  static const int maxFreeMonths = 12;

  /// Retorna (criando se preciso) o código exclusivo do cliente logado.
  Future<String?> ensureSlug() async {
    try {
      final res = await Supabase.instance.client.rpc('ensure_referral_slug');
      final slug = res?.toString();
      return (slug == null || slug.isEmpty) ? null : slug;
    } catch (_) {
      return null;
    }
  }

  /// Subdomínio exclusivo para compartilhar com amigos.
  String subdomainFor(String slug) => '$slug.$baseDomain';

  String shareUrlFor(String slug) => 'https://${subdomainFor(slug)}';

  /// Meses grátis ganhos (1 por amigo com plano anual, máximo 12).
  Future<int> freeMonths(String slug) async {
    try {
      final res = await Supabase.instance.client.rpc(
        'referral_free_months_for',
        params: {'p_slug': slug},
      );
      return (res as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
