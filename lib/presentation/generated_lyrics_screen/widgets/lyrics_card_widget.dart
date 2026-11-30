import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../theme/app_theme.dart';

class LyricsCardWidget extends StatelessWidget {
  final String songTitle;
  final String musicStyle;
  final TextEditingController lyricsController;
  final bool isEditing;

  const LyricsCardWidget({
    super.key,
    required this.songTitle,
    required this.musicStyle,
    required this.lyricsController,
    required this.isEditing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withAlpha(20),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border(left: BorderSide(color: AppTheme.primary, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        songTitle,
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1C1917),
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.primary, Color(0xFF9F67F5)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        musicStyle,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      size: 14,
                      color: AppTheme.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Gerada por IA • Personalizada para você',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: const Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: AppTheme.outlineVariantLight, height: 1),
              ],
            ),
          ),

          // Lyrics content
          Padding(
            padding: const EdgeInsets.all(20),
            child: isEditing
                ? TextField(
                    controller: lyricsController,
                    maxLines: null,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      height: 1.8,
                      color: const Color(0xFF1C1917),
                    ),
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.primary),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppTheme.primary,
                          width: 2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(14),
                      fillColor: AppTheme.surfaceVariantLight,
                      filled: true,
                    ),
                  )
                : _buildFormattedLyrics(lyricsController.text),
          ),
        ],
      ),
    );
  }

  Widget _buildFormattedLyrics(String lyrics) {
    final lines = lyrics.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: lines.map((line) {
        final isSectionHeader = line.startsWith('[') && line.endsWith(']');
        if (isSectionHeader) {
          return Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 6),
            child: Text(
              line,
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
                letterSpacing: 0.5,
              ),
            ),
          );
        }
        if (line.isEmpty) return const SizedBox(height: 4);
        return Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            line,
            style: GoogleFonts.outfit(
              fontSize: 14,
              height: 1.8,
              color: const Color(0xFF374151),
            ),
          ),
        );
      }).toList(),
    );
  }
}
