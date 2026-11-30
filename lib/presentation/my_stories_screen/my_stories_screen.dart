import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/empty_state_widget.dart';
import '../../services/song_tracking_service.dart';

class MyStoriesScreen extends StatefulWidget {
  const MyStoriesScreen({super.key});

  @override
  State<MyStoriesScreen> createState() => _MyStoriesScreenState();
}

class _MyStoriesScreenState extends State<MyStoriesScreen> {
  List<Map<String, dynamic>> _songs = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final songs = await SongTrackingService.instance.fetchUserSongs();
      if (mounted) {
        setState(() {
          _songs = songs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Erro ao carregar músicas. Tente novamente.';
          _isLoading = false;
        });
      }
    }
  }

  String _formatDate(String? isoDate) {
    if (isoDate == null) return '';
    try {
      final dt = DateTime.parse(isoDate).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Gradient AppBar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.primary, Color(0xFF9F67F5)],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Músicas Geradas',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Suas composições salvas',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.white.withAlpha(200),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(51),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${_songs.length} músicas',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _loadSongs,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(40),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CustomIconWidget(
                              iconName: 'refresh',
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppTheme.primary),
                    )
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFF9CA3AF),
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              color: const Color(0xFF6B7280),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          TextButton.icon(
                            onPressed: _loadSongs,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tentar novamente'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _songs.isEmpty
                  ? EmptyStateWidget(
                      iconName: 'music_note',
                      title: 'Nenhuma música gerada ainda',
                      subtitle:
                          'Suas músicas aparecerão aqui após a geração. Crie sua primeira música!',
                      actionLabel: 'Criar Música',
                      onAction: () => context.push('/story-submission-screen'),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadSongs,
                      color: AppTheme.primary,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                        itemCount: _songs.length,
                        itemBuilder: (context, index) {
                          final song = _songs[index];
                          return _buildSongCard(song);
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongCard(Map<String, dynamic> song) {
    final title = song['song_title'] as String? ?? 'Música Gerada';
    final style = song['music_style'] as String? ?? '';
    final audioUrl = song['audio_url'] as String?;
    final imageUrl = song['image_url'] as String?;
    final videoUrl = song['video_url'] as String?;
    final createdAt = _formatDate(song['created_at'] as String?);
    final songId = song['id'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row with artwork + info
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Artwork
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? Image.network(
                          imageUrl,
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              _buildArtworkPlaceholder(),
                        )
                      : _buildArtworkPlaceholder(),
                ),
                const SizedBox(width: 12),
                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1C1917),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withAlpha(20),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              style,
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (createdAt.isNotEmpty)
                            Text(
                              createdAt,
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Action buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(
              children: [
                // Listen button
                Expanded(
                  child: GestureDetector(
                    onTap: audioUrl != null && audioUrl.isNotEmpty
                        ? () => context.push(
                            '/audio-player-screen',
                            extra: {
                              'audioUrl': audioUrl,
                              'songTitle': title,
                              'musicStyle': style,
                              'imageUrl': imageUrl,
                            },
                          )
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        gradient: audioUrl != null && audioUrl.isNotEmpty
                            ? const LinearGradient(
                                colors: [AppTheme.primary, Color(0xFF9F67F5)],
                              )
                            : null,
                        color: audioUrl == null || audioUrl.isEmpty
                            ? const Color(0xFFF3F4F6)
                            : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.play_circle_outline_rounded,
                            color: audioUrl != null && audioUrl.isNotEmpty
                                ? Colors.white
                                : const Color(0xFF9CA3AF),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Escutar',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: audioUrl != null && audioUrl.isNotEmpty
                                  ? Colors.white
                                  : const Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Video button
                Expanded(
                  child: GestureDetector(
                    onTap: videoUrl != null && videoUrl.isNotEmpty
                        ? () => context.push(
                            '/video-preview-screen',
                            extra: {
                              'videoUrl': videoUrl,
                              'songTitle': title,
                              'musicStyle': style,
                            },
                          )
                        : audioUrl != null && audioUrl.isNotEmpty
                        ? () => _promptGenerateVideo(
                            context,
                            songId: songId,
                            audioUrl: audioUrl,
                            title: title,
                            style: style,
                          )
                        : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: videoUrl != null && videoUrl.isNotEmpty
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                        border: videoUrl == null || videoUrl.isEmpty
                            ? Border.all(color: const Color(0xFFE5E7EB))
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            videoUrl != null && videoUrl.isNotEmpty
                                ? Icons.play_circle_filled_rounded
                                : Icons.videocam_outlined,
                            color: videoUrl != null && videoUrl.isNotEmpty
                                ? Colors.white
                                : audioUrl != null && audioUrl.isNotEmpty
                                ? AppTheme.primary
                                : const Color(0xFF9CA3AF),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            videoUrl != null && videoUrl.isNotEmpty
                                ? 'Assistir Vídeo'
                                : 'Gerar Vídeo',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: videoUrl != null && videoUrl.isNotEmpty
                                  ? Colors.white
                                  : audioUrl != null && audioUrl.isNotEmpty
                                  ? AppTheme.primary
                                  : const Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildArtworkPlaceholder() {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, Color(0xFF9F67F5)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.music_note_rounded,
        color: Colors.white,
        size: 28,
      ),
    );
  }

  void _promptGenerateVideo(
    BuildContext context, {
    required String songId,
    required String audioUrl,
    required String title,
    required String style,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Gerar Videoclipe',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Para gerar o videoclipe desta música, abra a tela de letra e use o botão "Gerar Videoclipe com Avatar (GPU)".',
          style: GoogleFonts.outfit(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'OK',
              style: GoogleFonts.outfit(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
