import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_icon_widget.dart';
import '../../../widgets/custom_image_widget.dart';
import '../../../widgets/status_badge_widget.dart';

// V4 — Swipeable Action ListItem
// Dismissible with left/right swipe reveals contextual actions

class StoryListItemWidget extends StatelessWidget {
  final Map<String, dynamic> story;
  final VoidCallback onPlay;
  final VoidCallback onViewLyrics;
  final VoidCallback onDelete;
  final VoidCallback onShare;

  const StoryListItemWidget({
    super.key,
    required this.story,
    required this.onPlay,
    required this.onViewLyrics,
    required this.onDelete,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(story['id']),
      // Swipe left → delete
      background: _buildSwipeBackground(
        alignment: Alignment.centerRight,
        color: AppTheme.error,
        iconName: 'delete_outline',
        label: 'Excluir',
      ),
      // Swipe right → share
      secondaryBackground: _buildSwipeBackground(
        alignment: Alignment.centerLeft,
        color: AppTheme.success,
        iconName: 'share_outlined',
        label: 'Compartilhar',
      ),
      direction: DismissDirection.horizontal,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          // Delete confirmation
          return await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  title: Text(
                    'Excluir música?',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                  ),
                  content: Text(
                    'Tem certeza que deseja excluir "${story['title']}"? Esta ação não pode ser desfeita.',
                    style: GoogleFonts.outfit(fontSize: 14),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text(
                        'Cancelar',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.error,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(100),
                        ),
                      ),
                      child: Text(
                        'Excluir',
                        style: GoogleFonts.outfit(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ) ??
              false;
        } else {
          // Share — don't dismiss
          onShare();
          return false;
        }
      },
      onDismissed: (direction) {
        if (direction == DismissDirection.endToStart) {
          onDelete();
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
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
          // Gradient accent left border for V4 Card
          border: Border(
            left: BorderSide(
              color: _borderColorForStatus(story['status']),
              width: 3,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Square thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CustomImageWidget(
                  imageUrl: story['imageUrl'],
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  semanticLabel: story['semanticLabel'],
                ),
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story['title'],
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1C1917),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      story['partnerNames'],
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        StatusBadgeWidget(status: story['status']),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceVariantLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            story['musicStyle'],
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      story['createdAt'],
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        color: const Color(0xFFD1D5DB),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Action icons
              Column(
                children: [
                  if (story['status'] == StoryStatus.musicaPronta)
                    GestureDetector(
                      onTap: onPlay,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.primary, Color(0xFF9F67F5)],
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: CustomIconWidget(
                            iconName: 'play_arrow',
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    )
                  else if (story['status'] == StoryStatus.letraPronta)
                    GestureDetector(
                      onTap: onViewLyrics,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: CustomIconWidget(
                            iconName: 'lyrics_outlined',
                            color: AppTheme.primary,
                            size: 18,
                          ),
                        ),
                      ),
                    )
                  else if (story['status'] == StoryStatus.processando)
                    const SizedBox(
                      width: 36,
                      height: 36,
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.warning,
                          ),
                        ),
                      ),
                    )
                  else
                    GestureDetector(
                      onTap: () {},
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: CustomIconWidget(
                            iconName: 'refresh',
                            color: AppTheme.error,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: onShare,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceVariantLight,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CustomIconWidget(
                          iconName: 'share_outlined',
                          color: Color(0xFF6B7280),
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSwipeBackground({
    required AlignmentGeometry alignment,
    required Color color,
    required String iconName,
    required String label,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: alignment,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CustomIconWidget(iconName: iconName, color: Colors.white, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Color _borderColorForStatus(StoryStatus status) {
    switch (status) {
      case StoryStatus.musicaPronta:
        return AppTheme.success;
      case StoryStatus.letraPronta:
        return AppTheme.primary;
      case StoryStatus.processando:
        return AppTheme.warning;
      case StoryStatus.erro:
        return AppTheme.error;
    }
  }
}
