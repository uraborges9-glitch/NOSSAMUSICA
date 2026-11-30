import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../widgets/custom_image_widget.dart';

class _TrendingItem {
  final String title;
  final String style;
  final String imageUrl;
  final String semanticLabel;

  const _TrendingItem({
    required this.title,
    required this.style,
    required this.imageUrl,
    required this.semanticLabel,
  });
}

class TrendingStripWidget extends StatelessWidget {
  const TrendingStripWidget({super.key});

  static const List<_TrendingItem> _items = [
    _TrendingItem(
      title: 'Beijo na Chuva',
      style: 'Sertanejo',
      imageUrl:
          'https://images.pexels.com/photos/1647962/pexels-photo-1647962.jpeg?auto=compress&cs=tinysrgb&w=300',
      semanticLabel: 'Casal se beijando sob chuva com luzes bokeh ao fundo',
    ),
    _TrendingItem(
      title: 'Madrugada',
      style: 'MPB',
      imageUrl:
          'https://images.pixabay.com/photo/2016/08/05/09/33/musician-1571347_640.jpg',
      semanticLabel:
          'Guitarrista tocando em palco com iluminação azul dramática',
    ),
    _TrendingItem(
      title: 'Energize',
      style: 'Funk',
      imageUrl:
          'https://images.pexels.com/photos/2111015/pexels-photo-2111015.jpeg?auto=compress&cs=tinysrgb&w=300',
      semanticLabel: 'DJ em cabine com luzes coloridas de clube noturno',
    ),
    _TrendingItem(
      title: 'Paz Interior',
      style: 'Gospel',
      imageUrl:
          'https://images.pexels.com/photos/3419692/pexels-photo-3419692.jpeg?auto=compress&cs=tinysrgb&w=300',
      semanticLabel:
          'Coral cantando com luz solar entrando pela janela da igreja',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          return GestureDetector(
            onTap: () => context.push('/audio-player-screen'),
            child: Container(
              width: 110,
              margin: const EdgeInsets.only(right: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomImageWidget(
                      imageUrl: item.imageUrl,
                      width: 110,
                      height: 160,
                      fit: BoxFit.cover,
                      semanticLabel: item.semanticLabel,
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withAlpha(204),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 8,
                      right: 8,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(51),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withAlpha(102),
                              ),
                            ),
                            child: Text(
                              'Abrir →',
                              style: GoogleFonts.outfit(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
