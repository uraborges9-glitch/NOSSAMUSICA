import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum StoryStatus { processando, letraPronta, musicaPronta, erro }

class StatusBadgeWidget extends StatelessWidget {
  final StoryStatus status;

  const StatusBadgeWidget({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;
    String label;

    switch (status) {
      case StoryStatus.processando:
        bgColor = const Color(0xFFFEF3C7);
        textColor = const Color(0xFFB45309);
        label = 'Processando';
        break;
      case StoryStatus.letraPronta:
        bgColor = const Color(0xFFEDE9FE);
        textColor = const Color(0xFF7C3AED);
        label = 'Letra Pronta';
        break;
      case StoryStatus.musicaPronta:
        bgColor = const Color(0xFFD1FAE5);
        textColor = const Color(0xFF065F46);
        label = 'Música Pronta';
        break;
      case StoryStatus.erro:
        bgColor = const Color(0xFFFEE2E2);
        textColor = const Color(0xFFB91C1C);
        label = 'Erro';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
