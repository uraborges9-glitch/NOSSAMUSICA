import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';

import '../../../providers/text_to_speech_notifier.dart';
import '../../../theme/app_theme.dart';

/// Espaço de narração de texto para propagandas e mídias.
/// Gera o áudio via Ventura IA (vozes ElevenLabs) e exige aprovação do
/// usuário antes de liberar a geração do vídeo.
class AdNarrationWidget extends ConsumerStatefulWidget {
  final ValueChanged<bool>? onApprovalChanged;

  const AdNarrationWidget({super.key, this.onApprovalChanged});

  @override
  ConsumerState<AdNarrationWidget> createState() => _AdNarrationWidgetState();
}

class _AdNarrationWidgetState extends ConsumerState<AdNarrationWidget> {
  static const _ttsConfig = TextToSpeechConfig(
    provider: 'VENTURA',
    model: 'ventura',
  );

  static const List<List<String>> _voices = [
    ['narrator', 'Narrador'],
    ['female', 'Feminina'],
    ['male', 'Masculina'],
  ];

  final TextEditingController _scriptCtrl = TextEditingController();
  final AudioPlayer _player = AudioPlayer();
  String _voice = 'narrator';
  Uint8List? _bytes;
  bool _approved = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((s) {
      if (!mounted) return;
      setState(() {
        _playing = s.playing && s.processingState != ProcessingState.completed;
      });
    });
  }

  @override
  void dispose() {
    _scriptCtrl.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final text = _scriptCtrl.text.trim();
    if (text.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Escreva o roteiro da narração.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    setState(() {
      _approved = false;
      _bytes = null;
    });
    widget.onApprovalChanged?.call(false);
    final limited = text.length > 4000 ? text.substring(0, 4000) : text;
    final bytes = await ref
        .read(textToSpeechNotifierProvider(_ttsConfig).notifier)
        .speak(limited, voice: _voice);
    if (bytes == null || !mounted) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Não foi possível gerar a narração. Tente novamente.',
          backgroundColor: Colors.red,
        );
      }
      return;
    }
    setState(() => _bytes = bytes);
    await _play();
  }

  Future<void> _play() async {
    if (_bytes == null) return;
    try {
      if (_playing) {
        await _player.pause();
        return;
      }
      await _player.setAudioSource(
        AudioSource.uri(Uri.dataFromBytes(_bytes!, mimeType: 'audio/mpeg')),
      );
      await _player.play();
    } catch (_) {
      Fluttertoast.showToast(
        msg: 'Não foi possível reproduzir a narração.',
        backgroundColor: Colors.red,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tts = ref.watch(textToSpeechNotifierProvider(_ttsConfig));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Narração para propagandas e mídias',
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1C1917),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Escreva o roteiro, escolha a voz e gere a narração pela Ventura IA (vozes ElevenLabs).',
          style: GoogleFonts.outfit(
            fontSize: 12,
            color: const Color(0xFF6B7280),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _scriptCtrl,
          maxLines: 6,
          maxLength: 4000,
          style: GoogleFonts.outfit(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Digite o texto da propaganda...',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _voices.map((v) {
            final selected = _voice == v[0];
            return ChoiceChip(
              label: Text(v[1], style: GoogleFonts.outfit(fontSize: 12)),
              selected: selected,
              selectedColor: AppTheme.primary.withAlpha(40),
              onSelected: (_) => setState(() => _voice = v[0]),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: tts.isLoading ? null : _generate,
            icon: tts.isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.record_voice_over_rounded, size: 18),
            label: Text(
              tts.isLoading ? 'Gerando narração...' : 'Gerar narração',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
          ),
        ),
        if (_bytes != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _play,
                  icon: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    _playing ? 'Pausar' : 'Ouvir',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _approved
                      ? null
                      : () {
                          setState(() => _approved = true);
                          widget.onApprovalChanged?.call(true);
                        },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(
                    _approved ? 'Aprovada' : 'Aprovar',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
