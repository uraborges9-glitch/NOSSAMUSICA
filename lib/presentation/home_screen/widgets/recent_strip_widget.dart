import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_image_widget.dart';
import '../../../widgets/custom_icon_widget.dart';

class _RecentItem {
  final String title;
  final String artist;
  final String imageUrl;
  final String semanticLabel;

  const _RecentItem({
    required this.title,
    required this.artist,
    required this.imageUrl,
    required this.semanticLabel,
  });
}

class RecentStripWidget extends StatelessWidget {
  const RecentStripWidget({super.key});

  static const List<_RecentItem> _items = [
    _RecentItem(
      title: 'Amor Eterno',
      artist: 'Ana & Carlos',
      imageUrl:
          'https://images.pexels.com/photos/1190297/pexels-photo-1190297.jpeg?auto=compress&cs=tinysrgb&w=200',
      semanticLabel: 'Casal dançando em show ao ar livre com luzes ao fundo',
    ),
    _RecentItem(
      title: 'Madrugada',
      artist: 'Fernanda S.',
      imageUrl:
          'https://images.pixabay.com/photo/2016/08/05/09/33/musician-1571347_640.jpg',
      semanticLabel:
          'Guitarrista tocando em palco com iluminação azul dramática',
    ),
    _RecentItem(
      title: 'Noite de São João',
      artist: 'Juliana & Pedro',
      imageUrl:
          'https://images.pexels.com/photos/1763075/pexels-photo-1763075.jpeg?auto=compress&cs=tinysrgb&w=200',
      semanticLabel: 'Violonista tocando em palco com iluminação roxa',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 80,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          return GestureDetector(
            onTap: () => context.push('/audio-player-screen'),
            child: Container(
              width: 220,
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceLight,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CustomImageWidget(
                      imageUrl: item.imageUrl,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      semanticLabel: item.semanticLabel,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          item.title,
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1C1917),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          item.artist,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: const Color(0xFF9CA3AF),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: CustomIconWidget(
                        iconName: 'play_arrow',
                        color: AppTheme.primary,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
