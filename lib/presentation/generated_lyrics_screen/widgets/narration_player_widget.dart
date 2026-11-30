import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';

import '../../../theme/app_theme.dart';
import '../../../providers/text_to_speech_notifier.dart';

class NarrationPlayerWidget extends ConsumerStatefulWidget {
  final String lyricsText;
  final String songTitle;

  const NarrationPlayerWidget({
    super.key,
    required this.lyricsText,
    required this.songTitle,
  });

  @override
  ConsumerState<NarrationPlayerWidget> createState() =>
      _NarrationPlayerWidgetState();
}

class _NarrationPlayerWidgetState extends ConsumerState<NarrationPlayerWidget> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  bool _hasAudio = false;
  Uint8List? _cachedBytes;

  static const _ttsConfig = TextToSpeechConfig(
    provider: 'VENTURA',
    model: 'ventura',
  );

  // Narrator voice requested from the Ventura IA (ElevenLabs inside Ventura)
  static const _voice = 'narrator';

  @override
  void initState() {
    super.initState();
    _audioPlayer.playerStateStream.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state.playing;
          if (state.processingState == ProcessingState.completed) {
            _isPlaying = false;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _generateAndPlay() async {
    // Limit text to 4000 chars (OpenAI TTS max is 4096)
    final textToNarrate = widget.lyricsText.length > 4000
        ? widget.lyricsText.substring(0, 4000)
        : widget.lyricsText;

    final notifier = ref.read(
      textToSpeechNotifierProvider(_ttsConfig).notifier,
    );
    final bytes = await notifier.speak(textToNarrate, voice: _voice);

    if (bytes != null && mounted) {
      _cachedBytes = bytes;
      setState(() => _hasAudio = true);
      await _playBytes(bytes);
    }
  }

  Future<void> _playBytes(Uint8List bytes) async {
    try {
      await _audioPlayer.stop();
      final source = AudioSource.uri(
        Uri.dataFromBytes(bytes, mimeType: 'audio/mpeg'),
      );
      await _audioPlayer.setAudioSource(source);
      await _audioPlayer.play();
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Erro ao reproduzir áudio.',
          backgroundColor: Colors.red,
        );
      }
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await _audioPlayer.pause();
    } else if (_cachedBytes != null) {
      await _playBytes(_cachedBytes!);
    }
  }

  Future<void> _stopAudio() async {
    await _audioPlayer.stop();
    setState(() => _isPlaying = false);
  }

  @override
  Widget build(BuildContext context) {
    final ttsState = ref.watch(textToSpeechNotifierProvider(_ttsConfig));

    // Show error toast when Lambda call fails
    ref.listen<TextToSpeechState>(textToSpeechNotifierProvider(_ttsConfig), (
      previous,
      next,
    ) {
      if (next.error != null && previous?.error != next.error) {
        final rawMsg = next.error.toString();
        final cleanMsg = rawMsg.startsWith('Exception: ')
            ? rawMsg.substring('Exception: '.length)
            : rawMsg;
        Fluttertoast.showToast(
          msg: cleanMsg.length > 120
              ? '${cleanMsg.substring(0, 120)}...'
              : cleanMsg,
          backgroundColor: Colors.red,
          toastLength: Toast.LENGTH_LONG,
        );
      }
    });

    final bool isLoading = ttsState.isLoading;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1A1A2E).withAlpha(230),
            const Color(0xFF16213E).withAlpha(230),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withAlpha(77), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withAlpha(30),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.record_voice_over_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Narração de Voz',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Síntese de voz profissional da letra',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: Colors.white.withAlpha(153),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF6C47FF).withAlpha(51),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF6C47FF).withAlpha(102),
                  ),
                ),
                child: Text(
                  'AI Voice',
                  style: GoogleFonts.outfit(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF9F67F5),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Controls row
          Row(
            children: [
              Expanded(child: _buildMainButton(isLoading)),
              if (_hasAudio && !isLoading) ...[
                const SizedBox(width: 8),
                _buildIconButton(icon: Icons.stop_rounded, onTap: _stopAudio),
                const SizedBox(width: 8),
                _buildIconButton(
                  icon: Icons.refresh_rounded,
                  onTap: _generateAndPlay,
                ),
              ],
            ],
          ),

          if (_isPlaying) ...[
            const SizedBox(height: 10),
            _buildPlayingIndicator(),
          ],
        ],
      ),
    );
  }

  Widget _buildMainButton(bool isLoading) {
    String label;
    IconData icon;
    VoidCallback? onTap;

    if (isLoading) {
      label = 'Gerando narração...';
      icon = Icons.hourglass_top_rounded;
      onTap = null;
    } else if (_hasAudio) {
      label = _isPlaying ? 'Pausar' : 'Reproduzir';
      icon = _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded;
      onTap = _togglePlayPause;
    } else {
      label = 'Narrar Letra';
      icon = Icons.record_voice_over_rounded;
      onTap = _generateAndPlay;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          gradient: onTap != null
              ? const LinearGradient(
                  colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                )
              : null,
          color: onTap == null ? Colors.white.withAlpha(20) : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            else
              Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(20),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withAlpha(30)),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }

  Widget _buildPlayingIndicator() {
    return Row(
      children: [
        const Icon(
          Icons.graphic_eq_rounded,
          color: Color(0xFF9F67F5),
          size: 16,
        ),
        const SizedBox(width: 6),
        Text(
          'Reproduzindo narração...',
          style: GoogleFonts.outfit(
            fontSize: 11,
            color: const Color(0xFF9F67F5),
          ),
        ),
      ],
    );
  }
}
