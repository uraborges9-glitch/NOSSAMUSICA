import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_icon_widget.dart';

class LyricsActionBarWidget extends StatelessWidget {
  final VoidCallback onRegenerate;
  final VoidCallback onProceed;
  final String? storyText;
  final String? generatedLyrics;

  const LyricsActionBarWidget({
    super.key,
    required this.onRegenerate,
    required this.onProceed,
    this.storyText,
    this.generatedLyrics,
  });

  Future<void> _openWhatsApp(BuildContext context) async {
    const phone = '5565992235431';
    final story = storyText ?? '';
    final lyrics = generatedLyrics ?? '';

    final message =
        '🎵 *Ajuste por Mãos Humanas*\n\n'
        '📖 *Minha história:*\n$story\n\n'
        '✍️ *Letra gerada pela IA:*\n$lyrics';

    final encoded = Uri.encodeComponent(message);
    final whatsappUrl = Uri.parse('https://wa.me/$phone?text=$encoded');

    if (await canLaunchUrl(whatsappUrl)) {
      await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Não foi possível abrir o WhatsApp.',
              style: GoogleFonts.outfit(fontSize: 13),
            ),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── "Ajustar por mãos humanas" button (optional, above the main actions)
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF25D366), Color(0xFF128C7E)],
            ),
            borderRadius: BorderRadius.circular(100),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF25D366).withAlpha(77),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _openWhatsApp(context),
              borderRadius: BorderRadius.circular(100),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 20,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.handshake_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Ajustar por mãos humanas',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.open_in_new,
                      color: Colors.white,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 8),

        // Optional label
        Text(
          'Opcional — ou continue com a IA abaixo',
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: const Color(0xFF9CA3AF),
          ),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 14),

        // ── Regenerate + Proceed row
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onRegenerate,
                icon: CustomIconWidget(
                  iconName: 'refresh',
                  color: AppTheme.primary,
                  size: 18,
                ),
                label: Text(
                  'Gerar Novamente',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.primary, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: onProceed,
                icon: CustomIconWidget(
                  iconName: 'headphones',
                  color: Colors.white,
                  size: 18,
                ),
                label: Text(
                  'Criar Música',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Info banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppTheme.warning, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'A geração de áudio no servidor GPU pode levar alguns minutos. Você será notificado quando estiver pronta.',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: const Color(0xFF78350F),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
