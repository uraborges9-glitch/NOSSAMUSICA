import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/referral_service.dart';
import '../theme/app_theme.dart';

/// Convite opcional exibido após assinar o streaming: compartilhar o
/// subdomínio exclusivo para ganhar 1 mês grátis por amigo com plano anual
/// (até 12 meses). Nunca obrigatório.
Future<void> showReferralInviteDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ReferralInviteDialog(),
  );
}

class _ReferralInviteDialog extends StatefulWidget {
  const _ReferralInviteDialog();

  @override
  State<_ReferralInviteDialog> createState() => _ReferralInviteDialogState();
}

class _ReferralInviteDialogState extends State<_ReferralInviteDialog> {
  String? _slug;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final slug = await ReferralService.instance.ensureSlug();
    if (!mounted) return;
    setState(() {
      _slug = slug;
      _loading = false;
    });
  }

  Future<void> _copy() async {
    final slug = _slug;
    if (slug == null) return;
    await Clipboard.setData(
      ClipboardData(text: ReferralService.instance.shareUrlFor(slug)),
    );
    Fluttertoast.showToast(msg: 'Link copiado!', backgroundColor: Colors.green);
  }

  Future<void> _whatsapp() async {
    final slug = _slug;
    if (slug == null) return;
    final url = ReferralService.instance.shareUrlFor(slug);
    final text = Uri.encodeComponent(
      'Venha para o Streaming Nossa Música! Assine pelo meu link: $url',
    );
    await launchUrl(
      Uri.parse('https://wa.me/?text=$text'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final slug = _slug;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      title: Text(
        'Quer compartilhar com amigos?',
        style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: _loading
          ? const SizedBox(
              height: 80,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Você ganhou um subdomínio exclusivo do Nossa Música. '
                  'Para cada amigo que assinar o plano anual por ele, você '
                  'ganha 1 mês grátis, podendo chegar a '
                  '${ReferralService.maxFreeMonths} meses grátis (o ano '
                  'inteiro). Compartilhar é opcional.',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    height: 1.5,
                    color: const Color(0xFF4B5563),
                  ),
                ),
                const SizedBox(height: 12),
                if (slug != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: SelectableText(
                      ReferralService.instance.subdomainFor(slug),
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  )
                else
                  Text(
                    'Entre na sua conta para gerar o seu subdomínio.',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Agora não',
            style: GoogleFonts.outfit(color: const Color(0xFF6B7280)),
          ),
        ),
        if (slug != null) ...[
          TextButton(
            onPressed: _copy,
            child: Text(
              'Copiar link',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
            ),
          ),
          FilledButton(
            onPressed: _whatsapp,
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
            child: Text(
              'Compartilhar',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }
}
