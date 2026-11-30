import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_icon_widget.dart';
import '../../../widgets/custom_image_widget.dart';

class HeroArtworkWidget extends StatelessWidget {
  final double height;
  final VoidCallback onBack;
  final VoidCallback onMore;
  final String? imageUrl;

  const HeroArtworkWidget({
    super.key,
    required this.height,
    required this.onBack,
    required this.onMore,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed artwork — no border radius on the image itself
          CustomImageWidget(
            imageUrl:
                imageUrl ??
                'https://images.pexels.com/photos/1190297/pexels-photo-1190297.jpeg?auto=compress&cs=tinysrgb&w=800',
            width: double.infinity,
            height: height,
            fit: BoxFit.cover,
            semanticLabel:
                'Casal dançando em show ao ar livre com luzes coloridas ao fundo, representando a música gerada',
          ),

          // Gradient overlay at top for controls visibility
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 120,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withAlpha(128), Colors.transparent],
                ),
              ),
            ),
          ),

          // Gradient overlay at bottom for transition
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 80,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [AppTheme.backgroundLight, Colors.transparent],
                ),
              ),
            ),
          ),

          // Top controls
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: onBack,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(230),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(26),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: CustomIconWidget(
                          iconName: 'arrow_back_ios_new',
                          color: Color(0xFF1C1917),
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onMore,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(230),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(26),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: CustomIconWidget(
                          iconName: 'more_horiz',
                          color: Color(0xFF1C1917),
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
