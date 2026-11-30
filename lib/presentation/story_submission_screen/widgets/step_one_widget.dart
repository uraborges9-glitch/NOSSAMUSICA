import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_icon_widget.dart';

class StepOneWidget extends StatelessWidget {
  final TextEditingController yourNameController;
  final TextEditingController partnerNameController;
  final TextEditingController occasionController;

  const StepOneWidget({
    super.key,
    required this.yourNameController,
    required this.partnerNameController,
    required this.occasionController,
  });

  static const List<String> _occasions = [
    'Aniversário de Namoro',
    'Casamento',
    'Declaração de Amor',
    'Pedido de Casamento',
    'Homenagem',
    'Outro',
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Conte-nos sobre vocês 💕',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Essas informações ajudam a personalizar sua música',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 24),

          _buildFieldCard(
            context,
            children: [
              _buildLabel('Seu nome'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: yourNameController,
                hint: 'Ex: Mariana',
                icon: 'person_outline',
              ),
              const SizedBox(height: 16),
              _buildLabel('Nome do(a) parceiro(a)'),
              const SizedBox(height: 8),
              _buildTextField(
                controller: partnerNameController,
                hint: 'Ex: Rafael',
                icon: 'favorite_border',
              ),
            ],
          ),

          const SizedBox(height: 16),

          _buildFieldCard(
            context,
            children: [
              _buildLabel('Qual é a ocasião?'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _occasions.map((occasion) {
                  final isSelected = occasionController.text == occasion;
                  return GestureDetector(
                    onTap: () {
                      occasionController.text = occasion;
                      (context as Element).markNeedsBuild();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.primary
                            : AppTheme.surfaceVariantLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primary
                              : AppTheme.outlineLight,
                        ),
                      ),
                      child: Text(
                        occasion,
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF4B5563),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFieldCard(
    BuildContext context, {
    required List<Widget> children,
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
        children: children,
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.outfit(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF374151),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required String icon,
  }) {
    return TextFormField(
      controller: controller,
      style: GoogleFonts.outfit(fontSize: 15, color: const Color(0xFF1C1917)),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.outfit(
          fontSize: 14,
          color: const Color(0xFFD1D5DB),
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: CustomIconWidget(
            iconName: icon,
            color: const Color(0xFF9CA3AF),
            size: 20,
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44),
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
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
    );
  }
}
