import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

/// Pergunta ao profissional se quer postar o vídeo (com áudio próprio) no
/// Streaming Nossa Música. Retorna true somente com o aceite expresso do aviso.
Future<bool> showStreamingOptInDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _StreamingOptInDialog(),
  );
  return result == true;
}

class _StreamingOptInDialog extends StatefulWidget {
  const _StreamingOptInDialog();

  @override
  State<_StreamingOptInDialog> createState() => _StreamingOptInDialogState();
}

class _StreamingOptInDialogState extends State<_StreamingOptInDialog> {
  bool _accepted = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.white,
      title: Text(
        'Quer postar em nosso streaming?',
        style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Streaming de Nossa Música',
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Text(
                'A publicação no streaming é gratuita, não gera nenhuma '
                'remuneração e tem como objetivo a publicidade e divulgação '
                'da sua própria música.',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  height: 1.5,
                  color: const Color(0xFF4B5563),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _accepted,
                    activeColor: AppTheme.primary,
                    onChanged: (v) => setState(() => _accepted = v ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _accepted = !_accepted),
                    child: Text(
                      'Li e aceito expressamente o aviso acima.',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1C1917),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            'Não postar',
            style: GoogleFonts.outfit(color: const Color(0xFF6B7280)),
          ),
        ),
        FilledButton(
          onPressed: _accepted ? () => Navigator.of(context).pop(true) : null,
          style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
          child: Text(
            'Postar no streaming',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
