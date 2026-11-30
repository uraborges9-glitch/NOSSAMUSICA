import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';

class WaveformWidget extends StatefulWidget {
  final double progress;
  final String currentTime;
  final String duration;
  final ValueChanged<double> onSeek;

  const WaveformWidget({
    super.key,
    required this.progress,
    required this.currentTime,
    required this.duration,
    required this.onSeek,
  });

  @override
  State<WaveformWidget> createState() => _WaveformWidgetState();
}

class _WaveformWidgetState extends State<WaveformWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Simulated waveform amplitude data — realistic variance
  static const List<double> _amplitudes = [
    0.3,
    0.6,
    0.4,
    0.8,
    0.5,
    0.9,
    0.7,
    0.4,
    0.6,
    0.8,
    0.3,
    0.7,
    0.5,
    1.0,
    0.6,
    0.8,
    0.4,
    0.9,
    0.7,
    0.5,
    0.8,
    0.6,
    0.4,
    0.7,
    0.9,
    0.5,
    0.8,
    0.6,
    0.3,
    0.7,
    0.5,
    0.9,
    0.6,
    0.8,
    0.4,
    0.7,
    0.5,
    0.6,
    0.8,
    0.4,
    0.9,
    0.7,
    0.5,
    0.8,
    0.6,
    0.4,
    0.7,
    0.9,
    0.5,
    0.6,
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Waveform bar chart
        GestureDetector(
          onHorizontalDragUpdate: (details) {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final localPos = box.globalToLocal(details.globalPosition);
            final newProgress = (localPos.dx / box.size.width).clamp(0.0, 1.0);
            widget.onSeek(newProgress);
          },
          onTapDown: (details) {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            final localPos = box.globalToLocal(details.globalPosition);
            final newProgress = (localPos.dx / box.size.width).clamp(0.0, 1.0);
            widget.onSeek(newProgress);
          },
          child: SizedBox(
            height: 60,
            child: AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final totalWidth = constraints.maxWidth;
                    final barWidth = (totalWidth / _amplitudes.length) - 2;
                    final progressIndex = (widget.progress * _amplitudes.length)
                        .floor();

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: List.generate(_amplitudes.length, (i) {
                        final isPlayed = i <= progressIndex;
                        final isCurrent = i == progressIndex;
                        final amplitude = _amplitudes[i];
                        final barHeight = amplitude * 52;
                        final scale = isCurrent ? _pulseAnimation.value : 1.0;

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          width: barWidth.clamp(2.0, 8.0),
                          height: barHeight * scale,
                          decoration: BoxDecoration(
                            color: isPlayed
                                ? AppTheme.primary
                                : AppTheme.primary.withAlpha(64),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    );
                  },
                );
              },
            ),
          ),
        ),

        const SizedBox(height: 8),

        // Time labels
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.currentTime,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.primary,
              ),
            ),
            Text(
              '-${widget.duration}',
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF9CA3AF),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
