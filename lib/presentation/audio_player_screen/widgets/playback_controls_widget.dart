import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/custom_icon_widget.dart';

class PlaybackControlsWidget extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTogglePlay;
  final VoidCallback onSkipBack;
  final VoidCallback onSkipForward;

  const PlaybackControlsWidget({
    super.key,
    required this.isPlaying,
    required this.onTogglePlay,
    required this.onSkipBack,
    required this.onSkipForward,
  });

  @override
  Widget build(BuildContext context) {
    // Anatomy locked: Row — skip15 + large circle pause + skip15
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Skip back 15s
        GestureDetector(
          onTap: onSkipBack,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariantLight,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomIconWidget(
                  iconName: 'replay',
                  color: const Color(0xFF374151),
                  size: 24,
                ),
                Positioned(
                  bottom: 10,
                  child: Text(
                    '15',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF374151),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(width: 24),

        // Large play/pause button
        GestureDetector(
          onTap: onTogglePlay,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.primary, Color(0xFF9F67F5)],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withAlpha(102),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Center(
              child: CustomIconWidget(
                iconName: isPlaying ? 'pause' : 'play_arrow',
                color: Colors.white,
                size: 34,
              ),
            ),
          ),
        ),

        const SizedBox(width: 24),

        // Skip forward 15s
        GestureDetector(
          onTap: onSkipForward,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariantLight,
              shape: BoxShape.circle,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomIconWidget(
                  iconName: 'forward_10',
                  color: const Color(0xFF374151),
                  size: 24,
                ),
                Positioned(
                  bottom: 10,
                  child: Text(
                    '15',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF374151),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
