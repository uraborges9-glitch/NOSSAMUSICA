import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';

class StepTwoWidget extends StatelessWidget {
  final TextEditingController howMetController;
  final TextEditingController specialMomentController;
  final TextEditingController nicknamesController;

  const StepTwoWidget({
    super.key,
    required this.howMetController,
    required this.specialMomentController,
    required this.nicknamesController,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Suas memórias especiais 🌟',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Quanto mais detalhes, mais personalizada será sua música',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 24),

          _buildCard(
            label: 'Como vocês se conheceram? 💫',
            hint:
                'Ex: Nos conhecemos numa festa de aniversário em Goiânia, era uma noite chuvosa...',
            controller: howMetController,
            maxLines: 4,
          ),
          const SizedBox(height: 16),

          _buildCard(
            label: 'Qual foi o momento mais especial? ✨',
            hint:
                'Ex: Nossa primeira viagem juntos para Florianópolis, quando ele pediu em namoro na praia...',
            controller: specialMomentController,
            maxLines: 4,
          ),
          const SizedBox(height: 16),

          _buildCard(
            label: 'Apelidos carinhosos (opcional) 🥰',
            hint: 'Ex: Meu amor, gatinha, florzinha...',
            controller: nicknamesController,
            maxLines: 2,
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: AppTheme.primary,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'A IA usa suas memórias para criar uma letra única e emocionante!',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: const Color(0xFF4C1D95),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String label,
    required String hint,
    required TextEditingController controller,
    required int maxLines,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF374151),
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: const Color(0xFF1C1917),
              height: 1.5,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFFD1D5DB),
                height: 1.5,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.outlineLight),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.outlineLight),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.primary, width: 2),
              ),
              contentPadding: const EdgeInsets.all(14),
            ),
          ),
        ],
      ),
    );
  }
}
