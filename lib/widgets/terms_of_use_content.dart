import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

/// Nome do artista exatamente como deve aparecer no streaming.
const String kArtistDisplayName = 'Urassaborges';

const String _kTermsAcceptedKey = 'terms_streaming_accepted_v1';

const String kTermsTitle =
    'Cláusula – Dos Planos de Assinatura, Limites e Condições de Uso (Nossa Música)';

const String kGenerationTermsReminder =
    'Ao gerar esta letra ou música, você concorda que a criação entra no Streaming Nossa Música, com o artista exibido como $kArtistDisplayName, sem custo extra nem cobrança por reprodução ou visualização para o proprietário do Nossa Música.';

const List<List<String>> kTermsClauses = [
  [
    '1. Do Objeto da Assinatura',
    'O Streaming Exclusivo é uma assinatura mensal (R\$ 6,99/mês) ou anual antecipada (R\$ 5,99/mês) para assistir ao catálogo do Streaming Nossa Música, com o artista $kArtistDisplayName. Todo cliente tem 7 dias gratuitos de streaming; após esse prazo, sem assinatura ativa paga, perde a gratuidade e passa a seguir os valores da assinatura. A criação de músicas é um serviço avulso e independente: letra, prévia de 40 segundos do áudio e download completo do áudio (R\$ 35,00).',
  ],
  [
    '2. Do Vídeo e do Streaming',
    'O vídeo é gerado normalmente junto com a produção e alimenta o catálogo do Streaming Nossa Música. Assistir aos vídeos dentro do streaming é livre. Para baixar o vídeo e levá-lo consigo (por exemplo, para homenagear alguém), o cliente precisa ter assinatura ativa no Streaming Nossa Música e pagar o valor avulso de R\$ 65,00 pelo download.',
  ],
  [
    '3. Da Arquitetura e Independência',
    'O serviço opera de forma integrada aos gateways de inteligência artificial parceiros, sendo vedada qualquer tentativa de burlar os limites contratuais ou o fluxo obrigatório de aprovação por etapas (letra e áudio).',
  ],
  [
    '4. Da Publicação no Streaming Nossa Música',
    'Toda letra ou música gerada pelo cliente dentro do Nossa Música, bem como o histórico de gerações, entra no Streaming Nossa Música e é exibida em janela com a capa de disco, o nome da música e o artista $kArtistDisplayName. Essa publicação não gera custos extras nem cobrança por reprodução ou visualização para o proprietário do Nossa Música e do streaming.',
  ],
  [
    '5. Do Vídeo Profissional com Áudio Próprio',
    'Vídeos produzidos no Painel do Profissional com áudio próprio NÃO vão automaticamente para o streaming. A publicação só ocorre mediante aceite expresso do profissional, ciente de que ela é gratuita, não gera nenhuma remuneração e tem como objetivo a publicidade e divulgação da própria música. Sem o aceite, o vídeo permanece apenas no painel/produção do profissional.',
  ],
  [
    '6. Da Indicação por Subdomínio',
    'Ao assinar o streaming, o cliente recebe um subdomínio exclusivo do Nossa Música para compartilhar com amigos, de forma totalmente opcional. A cada amigo que assinar o plano anual por meio desse subdomínio, o cliente ganha 1 mês gratuito, podendo chegar a 12 meses gratuitos (o ano inteiro) com 12 assinaturas anuais.',
  ],
  [
    '7. Da Ética Interna da Plataforma',
    'Por diretriz inegociável de ética interna do Nossa Música, não serão geradas letras, áudios ou vídeos com palavras de baixo calão (palavrões), palavras promíscuas, conteúdo pornográfico ou qualquer menção à pornografia. Pedidos com esse tipo de conteúdo são bloqueados automaticamente pela plataforma.',
  ],
];

/// Aceite dos Termos de Uso (cadastro/acesso).
class TermsAcceptance {
  TermsAcceptance._();

  static Future<bool> isAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kTermsAcceptedKey) ?? false;
  }

  static Future<void> markAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kTermsAcceptedKey, true);
  }
}

/// Lembrete de confirmação exibido na hora de gerar letra/música.
/// Retorna true quando o cliente confirma.
Future<bool> confirmGenerationTerms(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      title: Text(
        'Confirmação dos Termos de Uso',
        style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 17),
      ),
      content: Text(
        kGenerationTermsReminder,
        style: GoogleFonts.outfit(
          fontSize: 13,
          height: 1.5,
          color: const Color(0xFF4B5563),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(
            'Cancelar',
            style: GoogleFonts.outfit(color: const Color(0xFF6B7280)),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
          child: Text(
            'Concordo e gerar',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  if (ok == true) await TermsAcceptance.markAccepted();
  return ok == true;
}

/// Corpo reutilizável dos Termos de Uso.
class TermsOfUseContent extends StatelessWidget {
  const TermsOfUseContent({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          kTermsTitle,
          style: GoogleFonts.outfit(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1C1917),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        ...kTermsClauses.map(
          (c) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c[0],
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  c[1],
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: const Color(0xFF4B5563),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> showTermsOfUseDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      title: Text(
        'Termos de Uso',
        style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: const SingleChildScrollView(child: TermsOfUseContent()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(
            'Fechar',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w600,
              color: AppTheme.primary,
            ),
          ),
        ),
      ],
    ),
  );
}
