import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/custom_icon_widget.dart';
import '../../../providers/realtime_music_notifier.dart';

class RealtimeMusicSyncWidget extends ConsumerWidget {
  const RealtimeMusicSyncWidget({super.key});

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return AppTheme.success;
      case 'failed':
        return AppTheme.error;
      default:
        return AppTheme.warning;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'completed':
        return 'Concluída';
      case 'failed':
        return 'Falhou';
      default:
        return 'Gerando...';
    }
  }

  String _statusIcon(String status) {
    switch (status) {
      case 'completed':
        return 'check_circle';
      case 'failed':
        return 'cancel';
      default:
        return 'sync';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(realtimeMusicProvider);

    // Show only the 3 most recent songs
    final recentSongs = state.songs.take(3).toList();

    if (state.isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          height: 80,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.outlineLight),
          ),
          child: const Center(
            child: CircularProgressIndicator(color: AppTheme.primary),
          ),
        ),
      );
    }

    if (recentSongs.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Header row
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: state.isConnected
                      ? AppTheme.success
                      : const Color(0xFF9CA3AF),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                state.isConnected ? 'Ao Vivo' : 'Músicas Recentes',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: state.isConnected
                      ? AppTheme.success
                      : const Color(0xFF6B7280),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => ref.read(realtimeMusicProvider.notifier).refresh(),
                child: const CustomIconWidget(
                  iconName: 'refresh',
                  color: AppTheme.primary,
                  size: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.outlineLight),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(6),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: List.generate(recentSongs.length, (index) {
                final song = recentSongs[index];
                final isLast = index == recentSongs.length - 1;
                final statusColor = _statusColor(song.status);
                final statusLabel = _statusLabel(song.status);
                final statusIcon = _statusIcon(song.status);
                final isGenerating = song.status == 'generating';

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          // Music icon / animated indicator
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: isGenerating
                                ? const Padding(
                                    padding: EdgeInsets.all(10),
                                    child: CircularProgressIndicator(
                                      color: AppTheme.primary,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const CustomIconWidget(
                                    iconName: 'music_note',
                                    color: AppTheme.primary,
                                    size: 18,
                                  ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  song.songTitle,
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1C1917),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                                Text(
                                  song.musicStyle,
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    color: const Color(0xFF9CA3AF),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(20),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: statusColor.withAlpha(60),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CustomIconWidget(
                                  iconName: statusIcon,
                                  color: statusColor,
                                  size: 11,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  statusLabel,
                                  style: GoogleFonts.outfit(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (song.status == 'completed' &&
                              song.audioUrl != null) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => context.push(
                                '/audio-player-screen',
                                extra: {
                                  'audioUrl': song.audioUrl,
                                  'songTitle': song.songTitle,
                                  'musicStyle': song.musicStyle,
                                  'imageUrl': song.imageUrl,
                                },
                              ),
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppTheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const CustomIconWidget(
                                  iconName: 'play_arrow',
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!isLast)
                      const Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: AppTheme.outlineLight,
                      ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
