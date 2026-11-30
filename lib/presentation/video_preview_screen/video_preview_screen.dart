import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/admin_notifier.dart';
import '../../providers/plan_notifier.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/plan_checkout_dialog.dart';

class VideoPreviewScreen extends ConsumerStatefulWidget {
  final String? videoUrl;
  final String? songTitle;
  final String? musicStyle;
  final String? thumbnailUrl;

  const VideoPreviewScreen({
    super.key,
    this.videoUrl,
    this.songTitle,
    this.musicStyle,
    this.thumbnailUrl,
  });

  @override
  ConsumerState<VideoPreviewScreen> createState() => _VideoPreviewScreenState();
}

class _VideoPreviewScreenState extends ConsumerState<VideoPreviewScreen>
    with SingleTickerProviderStateMixin {
  bool _isPlaying = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.songTitle ?? 'Vídeo Gerado';
    final style = widget.musicStyle ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Column(
          children: [
            // AppBar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.primary, Color(0xFF9F67F5)],
                ),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => context.pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(51),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CustomIconWidget(
                          iconName: 'arrow_back_ios_new',
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prévia do Vídeo 🎬',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        if (style.isNotEmpty)
                          Text(
                            style,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: Colors.white.withAlpha(204),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _shareVideo,
                    icon: const CustomIconWidget(
                      iconName: 'share_outlined',
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),

            // Video player area
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // Video container
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primary.withAlpha(60),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: AspectRatio(
                          aspectRatio: 9 / 16,
                          child: widget.videoUrl != null
                              ? _buildVideoPlayer()
                              : _buildVideoPlaceholder(title),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Song info card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A2E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppTheme.primary.withAlpha(40),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppTheme.primary, Color(0xFF9F67F5)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.music_video_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: GoogleFonts.outfit(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (style.isNotEmpty)
                                  Text(
                                    style,
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      color: Colors.white.withAlpha(153),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16A34A).withAlpha(30),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFF16A34A).withAlpha(80),
                              ),
                            ),
                            child: Text(
                              'Gerado',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF4ADE80),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Voltar',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withAlpha(80),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(100),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _downloadVideo,
                            icon: const Icon(
                              Icons.download_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            label: Text(
                              'Baixar Vídeo',
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(100),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVideoPlayer() {
    // Since we don't have a native video player package, show a playable UI
    // with the video URL available for external opening
    return Stack(
      fit: StackFit.expand,
      children: [
        // Thumbnail or dark background
        if (widget.thumbnailUrl != null)
          Image.network(
            widget.thumbnailUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildDarkBackground(),
          )
        else
          _buildDarkBackground(),

        // Play overlay
        Center(
          child: GestureDetector(
            onTap: _openVideoExternal,
            child: AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) => Transform.scale(
                scale: _isPlaying ? 1.0 : _pulseAnimation.value,
                child: child,
              ),
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(230),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(80),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: AppTheme.primary,
                  size: 40,
                ),
              ),
            ),
          ),
        ),

        // URL badge at bottom
        Positioned(
          bottom: 12,
          left: 12,
          right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(160),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.videocam_rounded,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Toque para abrir o vídeo',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoPlaceholder(String title) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildDarkBackground(),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primary, Color(0xFF9F67F5)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.movie_creation_outlined,
                  color: Colors.white,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Vídeo sendo processado...',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: Colors.white.withAlpha(153),
                ),
              ),
              const SizedBox(height: 20),
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  color: AppTheme.primary,
                  strokeWidth: 3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDarkBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A0A2E), Color(0xFF0A0A0F)],
        ),
      ),
    );
  }

  Future<void> _openVideoExternal() async {
    if (widget.videoUrl == null) return;
    setState(() => _isPlaying = true);
    try {
      final uri = Uri.parse(widget.videoUrl!);
      // Use url_launcher to open the video
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Abrindo vídeo...',
            style: GoogleFonts.outfit(fontSize: 13),
          ),
          backgroundColor: AppTheme.primary,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {}
    setState(() => _isPlaying = false);
  }

  Future<void> _downloadVideo() async {
    if (widget.videoUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'URL do vídeo não disponível.',
            style: GoogleFonts.outfit(fontSize: 13),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Baixar o vídeo: assinatura ativa + R$ 65,00 avulsos. Assistir é livre.
    final bypass = ref.read(adminProvider).isBypassEnabled;
    if (!bypass) {
      final plan = ref.read(planProvider);
      if (!plan.hasActivePlan) {
        if (!mounted) return;
        await showDialog(
          context: context,
          builder: (_) => const PlanCheckoutDialog(
            mode: PlanCheckoutMode.subscription,
            reason:
                'Para baixar o vídeo é preciso ter assinatura ativa no Streaming Nossa Música. Depois, o download custa R\$ 65,00 avulsos.',
          ),
        );
        return;
      }
      final consumed = await ref.read(planProvider.notifier).consumeVideo();
      if (!consumed) {
        if (!mounted) return;
        await showDialog(
          context: context,
          builder: (_) =>
              const PlanCheckoutDialog(mode: PlanCheckoutMode.video),
        );
        return;
      }
    }

    final ok = await launchUrl(
      Uri.parse(widget.videoUrl!),
      mode: LaunchMode.externalApplication,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Download iniciado!' : 'Não foi possível iniciar o download.',
          style: GoogleFonts.outfit(fontSize: 13),
        ),
        backgroundColor: ok ? const Color(0xFF16A34A) : Colors.red,
      ),
    );
  }

  void _shareVideo() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Compartilhamento disponível em breve.',
          style: GoogleFonts.outfit(fontSize: 13),
        ),
        backgroundColor: AppTheme.primary,
      ),
    );
  }
}
