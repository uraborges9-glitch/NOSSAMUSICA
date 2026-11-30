import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_image_widget.dart';

class _MoodItem {
  final String title;
  final String listenerCount;
  final String imageUrl;
  final String semanticLabel;

  const _MoodItem({
    required this.title,
    required this.listenerCount,
    required this.imageUrl,
    required this.semanticLabel,
  });
}

class MoodMixStripWidget extends StatelessWidget {
  const MoodMixStripWidget({super.key});

  static const List<_MoodItem> _items = [
    _MoodItem(
      title: 'Noite Romântica',
      listenerCount: '12,4K ouvintes',
      imageUrl:
          'https://images.pexels.com/photos/1389429/pexels-photo-1389429.jpeg?auto=compress&cs=tinysrgb&w=300',
      semanticLabel: 'Casal em mesa de jantar com velas e luzes suaves',
    ),
    _MoodItem(
      title: 'Foco Total',
      listenerCount: '24,8K ouvintes',
      imageUrl:
          'https://images.pixabay.com/photo/2017/01/06/19/15/soap-bubble-1958650_640.jpg',
      semanticLabel: 'Bolha de sabão refletindo cores vibrantes em fundo azul',
    ),
    _MoodItem(
      title: 'Coração Partido',
      listenerCount: '8,7K ouvintes',
      imageUrl:
          'https://images.pexels.com/photos/3756766/pexels-photo-3756766.jpeg?auto=compress&cs=tinysrgb&w=300',
      semanticLabel: 'Pessoa sozinha sentada à beira de lago ao entardecer',
    ),
    _MoodItem(
      title: 'Chill Vibes',
      listenerCount: '18,3K ouvintes',
      imageUrl:
          'https://images.pexels.com/photos/1021876/pexels-photo-1021876.jpeg?auto=compress&cs=tinysrgb&w=300',
      semanticLabel: 'Rede entre árvores com luz solar filtrada pela folhagem',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 130,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          return Container(
            width: 160,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceLight,
              borderRadius: BorderRadius.circular(16),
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
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                  ),
                  child: CustomImageWidget(
                    imageUrl: item.imageUrl,
                    width: 60,
                    height: 130,
                    fit: BoxFit.cover,
                    semanticLabel: item.semanticLabel,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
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
                          maxLines: 2,
                        ),
                        const SizedBox(height: 6),
                        // Mini waveform
                        Row(
                          children: List.generate(12, (i) {
                            final heights = [
                              3.0,
                              6.0,
                              4.0,
                              8.0,
                              5.0,
                              10.0,
                              7.0,
                              4.0,
                              9.0,
                              6.0,
                              3.0,
                              7.0,
                            ];
                            return Container(
                              width: 2,
                              height: heights[i],
                              margin: const EdgeInsets.only(right: 1.5),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withAlpha(153),
                                borderRadius: BorderRadius.circular(1),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.listenerCount,
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            color: const Color(0xFF9CA3AF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
