import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';

import '../../theme/app_theme.dart';
import './widgets/hero_artwork_widget.dart';
import './widgets/playback_controls_widget.dart';
import './widgets/waveform_widget.dart';

class AudioPlayerScreen extends StatefulWidget {
  final String? audioUrl;
  final String? songTitle;
  final String? musicStyle;
  final String? imageUrl;
  final double? duration;
  final Uint8List? audioBytes;

  const AudioPlayerScreen({
    super.key,
    this.audioUrl,
    this.songTitle,
    this.musicStyle,
    this.imageUrl,
    this.duration,
    this.audioBytes,
  });

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen>
    with TickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  double _progress = 0.0;
  bool _isLoading = true;
  String? _loadError;

  late String _songTitle;
  late String _musicStyle;
  late String _duration;
  String _currentTime = '0:00';

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _songTitle = widget.songTitle ?? 'Amor que Não Acaba';
    _musicStyle = widget.musicStyle ?? 'Sertanejo';

    if (widget.duration != null) {
      final totalSecs = widget.duration!.toInt();
      final mins = totalSecs ~/ 60;
      final secs = totalSecs % 60;
      _duration = '$mins:${secs.toString().padLeft(2, '0')}';
    } else {
      _duration = '3:42';
    }

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _fadeController.forward();

    _setupAudioPlayer();
  }

  Future<void> _setupAudioPlayer() async {
    try {
      // Listen to player state changes
      _audioPlayer.playerStateStream.listen((state) {
        if (!mounted) return;
        setState(() {
          _isPlaying = state.playing;
          if (state.processingState == ProcessingState.completed) {
            _isPlaying = false;
            _progress = 0.0;
            _currentTime = '0:00';
          }
        });
      });

      // Listen to position changes for scrubber
      _audioPlayer.positionStream.listen((position) {
        if (!mounted) return;
        final duration = _audioPlayer.duration;
        if (duration != null && duration.inMilliseconds > 0) {
          setState(() {
            _progress = (position.inMilliseconds / duration.inMilliseconds)
                .clamp(0.0, 1.0);
            final secs = position.inSeconds;
            final mins = secs ~/ 60;
            final rem = secs % 60;
            _currentTime = '$mins:${rem.toString().padLeft(2, '0')}';
          });
        }
      });

      // Listen to duration changes to update the display
      _audioPlayer.durationStream.listen((dur) {
        if (!mounted || dur == null) return;
        setState(() {
          final mins = dur.inSeconds ~/ 60;
          final secs = dur.inSeconds % 60;
          _duration = '$mins:${secs.toString().padLeft(2, '0')}';
        });
      });

      // Load audio source — prefer bytes (ElevenLabs inline), then URL
      if (widget.audioBytes != null && widget.audioBytes!.isNotEmpty) {
        final source = AudioSource.uri(
          Uri.dataFromBytes(widget.audioBytes!, mimeType: 'audio/mpeg'),
        );
        await _audioPlayer.setAudioSource(source);
      } else if (widget.audioUrl != null && widget.audioUrl!.isNotEmpty) {
        await _audioPlayer.setUrl(widget.audioUrl!);
      }

      if (mounted) setState(() => _isLoading = false);

      // Auto-play when audio is ready
      await _audioPlayer.play();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = 'Erro ao carregar áudio: ${e.toString()}';
        });
      }
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_isPlaying) {
      _audioPlayer.pause();
    } else {
      _audioPlayer.play();
    }
  }

  void _skipBack() {
    final current = _audioPlayer.position;
    final target = current - const Duration(seconds: 15);
    _audioPlayer.seek(target < Duration.zero ? Duration.zero : target);
  }

  void _skipForward() {
    final current = _audioPlayer.position;
    final duration = _audioPlayer.duration ?? Duration.zero;
    final target = current + const Duration(seconds: 15);
    _audioPlayer.seek(target > duration ? duration : target);
  }

  void _onSeek(double value) {
    final duration = _audioPlayer.duration;
    if (duration != null) {
      final target = Duration(
        milliseconds: (duration.inMilliseconds * value).toInt(),
      );
      _audioPlayer.seek(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Column(
          children: [
            HeroArtworkWidget(
              height: size.height * 0.48,
              onBack: () => context.pop(),
              onMore: () {},
              imageUrl: widget.imageUrl,
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      Text(
                        _songTitle,
                        style: GoogleFonts.outfit(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1C1917),
                          letterSpacing: -0.5,
                        ),
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Nossa Música',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.primary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _musicStyle,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: const Color(0xFF9CA3AF),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (widget.audioUrl != null ||
                          widget.audioBytes != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppTheme.primary, Color(0xFF9F67F5)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '🎵 Gerado no servidor GPU',
                            style: GoogleFonts.outfit(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),

                      // Loading / error state
                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: CircularProgressIndicator(),
                        )
                      else if (_loadError != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            _loadError!,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              color: Colors.red,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      else ...[
                        WaveformWidget(
                          progress: _progress,
                          currentTime: _currentTime,
                          duration: _duration,
                          onSeek: _onSeek,
                        ),
                        const SizedBox(height: 32),
                        PlaybackControlsWidget(
                          isPlaying: _isPlaying,
                          onTogglePlay: _togglePlay,
                          onSkipBack: _skipBack,
                          onSkipForward: _skipForward,
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
