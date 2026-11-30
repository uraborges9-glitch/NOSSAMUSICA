import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';

import '../../../providers/plan_notifier.dart';
import '../../../theme/app_theme.dart';

/// Player da prévia do áudio gerado. Enquanto o download não for pago, toca
/// somente os primeiros [kAudioPreviewSeconds] segundos.
class AudioPreviewPlayerWidget extends StatefulWidget {
  final String? audioUrl;
  final List<int>? audioBytes;
  final bool unlocked;

  const AudioPreviewPlayerWidget({
    super.key,
    required this.audioUrl,
    this.audioBytes,
    this.unlocked = false,
  });

  @override
  State<AudioPreviewPlayerWidget> createState() =>
      _AudioPreviewPlayerWidgetState();
}

class _AudioPreviewPlayerWidgetState extends State<AudioPreviewPlayerWidget> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  bool _loading = false;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;

  @override
  void initState() {
    super.initState();
    _stateSub = _player.playerStateStream.listen((s) {
      if (!mounted) return;
      final playing =
          s.playing && s.processingState != ProcessingState.completed;
      if (playing != _playing) setState(() => _playing = playing);
    });
    _posSub = _player.positionStream.listen((pos) {
      if (!widget.unlocked &&
          pos >= const Duration(seconds: kAudioPreviewSeconds)) {
        _player.pause();
        _player.seek(Duration.zero);
      }
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
      return;
    }
    setState(() => _loading = true);
    try {
      if (_player.audioSource == null) {
        final url = widget.audioUrl;
        if (url == null || url.isEmpty) {
          throw Exception('sem áudio');
        }
        if (url == 'bytes://generated' && widget.audioBytes != null) {
          await _player.setAudioSource(
            AudioSource.uri(
              Uri.dataFromBytes(
                Uint8List.fromList(widget.audioBytes!),
                mimeType: 'audio/mpeg',
              ),
            ),
          );
        } else {
          await _player.setUrl(url);
        }
      }
      await _player.play();
    } catch (_) {
      Fluttertoast.showToast(
        msg: 'Não foi possível reproduzir o áudio.',
        backgroundColor: Colors.red,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F5FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.primary.withAlpha(51)),
      ),
      child: Row(
        children: [
          _loading
              ? const SizedBox(
                  width: 40,
                  height: 40,
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  onPressed: _toggle,
                  iconSize: 36,
                  color: AppTheme.primary,
                  icon: Icon(
                    _playing
                        ? Icons.pause_circle_filled_rounded
                        : Icons.play_circle_fill_rounded,
                  ),
                ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              widget.unlocked
                  ? 'Áudio completo liberado'
                  : 'Prévia de $kAudioPreviewSeconds segundos',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1C1917),
              ),
            ),
          ),
          Icon(
            widget.unlocked ? Icons.lock_open_rounded : Icons.lock_outline,
            size: 18,
            color: AppTheme.primary,
          ),
        ],
      ),
    );
  }
}
