import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_image_widget.dart';
import '../../../widgets/custom_icon_widget.dart';

class _HeroItem {
  final String title;
  final String subtitle;
  final String imageUrl;
  final String semanticLabel;
  final String style;

  const _HeroItem({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.semanticLabel,
    required this.style,
  });
}

class HeroCarouselWidget extends StatefulWidget {
  const HeroCarouselWidget({super.key});

  @override
  State<HeroCarouselWidget> createState() => _HeroCarouselWidgetState();
}

class _HeroCarouselWidgetState extends State<HeroCarouselWidget> {
  // TODO: Replace with [Riverpod/Bloc] for production
  int _currentPage = 0;
  final PageController _pageController = PageController(viewportFraction: 0.88);

  static const List<_HeroItem> _items = [
    _HeroItem(
      title: 'Amor Eterno',
      subtitle: 'Sertanejo • Criado por Ana & Carlos',
      imageUrl:
          'https://images.pexels.com/photos/1190297/pexels-photo-1190297.jpeg?auto=compress&cs=tinysrgb&w=600',
      semanticLabel: 'Casal dançando em show ao ar livre com luzes ao fundo',
      style: 'Sertanejo',
    ),
    _HeroItem(
      title: 'Noite de São João',
      subtitle: 'Forró • Criado por Juliana & Pedro',
      imageUrl:
          'https://images.pixabay.com/photo/2016/11/23/15/48/audience-1853662_1280.jpg',
      semanticLabel:
          'Multidão em festa junina com fogos de artifício coloridos',
      style: 'Forró',
    ),
    _HeroItem(
      title: 'Cidade e Você',
      subtitle: 'MPB • Criado por Fernanda',
      imageUrl:
          'https://images.pexels.com/photos/1763075/pexels-photo-1763075.jpeg?auto=compress&cs=tinysrgb&w=600',
      semanticLabel: 'Violonista tocando em palco com iluminação roxa',
      style: 'MPB',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 220,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _items.length,
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemBuilder: (context, index) {
              final item = _items[index];
              return AnimatedScale(
                scale: _currentPage == index ? 1.0 : 0.94,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _buildHeroCard(item),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_items.length, (i) {
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: _currentPage == i ? 20 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: _currentPage == i
                    ? AppTheme.primary
                    : AppTheme.outlineLight,
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildHeroCard(_HeroItem item) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomImageWidget(
            imageUrl: item.imageUrl,
            width: double.infinity,
            height: 220,
            fit: BoxFit.cover,
            semanticLabel: item.semanticLabel,
          ),
          // Gradient overlay
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withAlpha(191)],
              ),
            ),
          ),
          // Content
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.secondary.withAlpha(230),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item.style,
                          style: GoogleFonts.outfit(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.title,
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        item.subtitle,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.white.withAlpha(217),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {},
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CustomIconWidget(
                          iconName: 'play_arrow',
                          color: AppTheme.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Ouvir',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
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
}
