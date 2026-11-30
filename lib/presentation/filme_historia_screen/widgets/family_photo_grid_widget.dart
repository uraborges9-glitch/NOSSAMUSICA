import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/filme_historia_service.dart';
import '../../../theme/app_theme.dart';

class FamilyPhotoGridWidget extends StatelessWidget {
  final List<FamilyPhoto> photos;
  final List<String> roles;
  final String selectedRole;
  final ValueChanged<String> onRoleSelected;
  final VoidCallback? onAdd;
  final ValueChanged<int> onRemove;
  final void Function(int index, String role) onChangeRole;

  const FamilyPhotoGridWidget({
    super.key,
    required this.photos,
    required this.roles,
    required this.selectedRole,
    required this.onRoleSelected,
    required this.onAdd,
    required this.onRemove,
    required this.onChangeRole,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Escolha o rótulo e toque em "Adicionar fotos":',
          style: GoogleFonts.outfit(
            fontSize: 13,
            color: const Color(0xFF6B7280),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: roles.map((r) {
            final active = r == selectedRole;
            return ChoiceChip(
              label: Text(
                r,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : const Color(0xFF374151),
                ),
              ),
              selected: active,
              selectedColor: AppTheme.primary,
              backgroundColor: Colors.white,
              showCheckmark: false,
              onSelected: (_) => onRoleSelected(r),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(
            'Adicionar fotos ($selectedRole)',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.primary,
            minimumSize: const Size.fromHeight(48),
            side: BorderSide(color: AppTheme.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: photos.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, i) {
              final p = photos[i];
              return Column(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            p.bytes,
                            fit: BoxFit.cover,
                            semanticLabel: 'Foto de família rotulada ${p.role}',
                          ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => onRemove(i),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 28,
                    child: DropdownButton<String>(
                      value: p.role,
                      isExpanded: true,
                      isDense: true,
                      underline: const SizedBox.shrink(),
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                      items: roles
                          .map(
                            (r) => DropdownMenuItem(value: r, child: Text(r)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) onChangeRole(i, v);
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}
