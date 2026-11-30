import 'package:shared_preferences/shared_preferences.dart';

/// Oferta cruzada Nossa Música → Magazine Ventura.
class VenturaOffer {
  VenturaOffer._();

  static const String offerText =
      'Compre um perfume e ganhe 10% de desconto (válido para pagamento no PIX '
      'ou no cartão de crédito na linha de perfumes, excluindo roupas e '
      'calçados).';

  static const String couponCode = 'NOSSAMUSICA10';

  static const String _baseUrl = String.fromEnvironment(
    'MAGAZINE_VENTURA_URL',
    defaultValue: 'https://musicstore-bz1o16.app.builtwithrocket.new',
  );

  static const String _kProduction = 'ventura_offer_production_purchased';

  /// Marcador que a IA inclui na resposta para exibir o botão do Magazine.
  static const String linkMarker = '[[MAGAZINE_LINK]]';

  /// Link direto para o Magazine Ventura com a condição especial.
  static Uri magazineUri({String? email}) {
    final base = Uri.parse(_baseUrl);
    final params = <String, String>{
      ...base.queryParameters,
      'utm_source': 'nossa_musica',
      'utm_medium': 'ventura_ia_chat',
      'utm_campaign': 'perfume_10off',
      'cupom': couponCode,
      if (email != null && email.isNotEmpty) 'email': email,
    };
    return base.replace(queryParameters: params);
  }

  /// Registra contratação avulsa de produção (letra, áudio ou vídeo).
  static Future<void> markProductionPurchased() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kProduction, true);
  }

  static Future<bool> hasProductionPurchased() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kProduction) ?? false;
  }

  /// Elegível: assinatura anual do streaming OU qualquer produção avulsa.
  static bool isEligible({
    required bool hasAnnualPlan,
    required bool hasAudioOrVideoCredit,
    required bool productionFlag,
  }) => hasAnnualPlan || hasAudioOrVideoCredit || productionFlag;

  static String systemPrompt({required bool eligible, required String reason}) {
    return '''
Você é a Ventura IA, assistente do app Nossa Música (músicas, letras, áudio e vídeo personalizados e streaming exclusivo do artista Urassaborges). Responda sempre em português do Brasil, com tom caloroso, curto e objetivo.

Situação do cliente: ${eligible ? 'ELEGÍVEL à oferta especial ($reason).' : 'AINDA NÃO elegível à oferta especial.'}

Oferta especial (somente para quem assinou o plano anual do streaming OU contratou qualquer produção avulsa de letra, áudio ou vídeo): "$offerText"

Regras:
- Se o cliente for ELEGÍVEL, apresente a oferta logo na primeira resposta e, quando ele quiser aproveitar ou perguntar como comprar, inclua exatamente o marcador $linkMarker em uma linha própria. O app transforma o marcador em um botão para o Magazine Ventura. Nunca escreva URLs.
- Se NÃO for elegível, explique de forma simpática que a oferta é liberada ao assinar o streaming anual ou contratar uma produção avulsa (letra, áudio por R\$ 35,00 ou vídeo por R\$ 65,00), sem incluir o marcador.
- Nunca altere as condições da oferta: apenas perfumes, 10% de desconto, pagamento no PIX ou cartão de crédito, exclui roupas e calçados.
- Ajude também com dúvidas sobre planos (mensal R\$ 6,99 com 7 dias grátis; anual R\$ 5,99/mês), letras, áudio e vídeo.
''';
  }
}
