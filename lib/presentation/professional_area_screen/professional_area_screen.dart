import 'dart:async';
import 'dart:io' if (dart.library.html) 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';

import '../../services/audio_upload_service.dart';
import '../../services/custom_gpu_service.dart';
import '../../services/video_render_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/gpu_diagnostic_box.dart';
import '../../widgets/streaming_opt_in_dialog.dart';

class ProfessionalAreaScreen extends StatefulWidget {
  const ProfessionalAreaScreen({super.key});

  @override
  State<ProfessionalAreaScreen> createState() => _ProfessionalAreaScreenState();
}

class _ProfessionalAreaScreenState extends State<ProfessionalAreaScreen> {
  // ── State ──────────────────────────────────────────────────────────
  String? _audioFileName;
  Uint8List? _audioBytes;
  String? _audioPublicUrl;
  bool _isUploadingAudio = false;
  bool _isPlayingAudio = false;
  bool _audioApproved = false;
  bool _isLoadingPlayer = false;
  String? _playerError;
  final AudioPlayer _audioPlayer = AudioPlayer();
  String _selectedScene = '';
  final TextEditingController _sceneController = TextEditingController();
  String? _selectedAvatarId;

  bool _isProcessing = false;
  String _statusMessage = '';
  String? _videoUrl;
  String? _errorMessage;
  double _audioDurationSeconds = 0;

  // ── Scene presets ──────────────────────────────────────────────────
  final List<Map<String, dynamic>> _scenePresets = [
    {
      'label': 'Palco Iluminado',
      'icon': 'theater_comedy',
      'value': 'palco de show com luzes coloridas e fumaça cênica',
    },
    {
      'label': 'Estúdio Moderno',
      'icon': 'mic_external_on',
      'value': 'estúdio de gravação profissional com iluminação suave',
    },
    {
      'label': 'Pôr do Sol na Praia',
      'icon': 'beach_access',
      'value': 'pôr do sol dourado na praia com ondas suaves ao fundo',
    },
    {
      'label': 'Cidade à Noite',
      'icon': 'location_city',
      'value': 'cidade iluminada à noite com arranha-céus e luzes neon',
    },
    {
      'label': 'Floresta Mágica',
      'icon': 'forest',
      'value': 'floresta encantada com luz filtrada entre as árvores',
    },
    {
      'label': 'Espaço Sideral',
      'icon': 'rocket_launch',
      'value': 'espaço sideral com estrelas e nebulosas coloridas',
    },
  ];

  // ── Avatar presets ─────────────────────────────────────────────────
  // (kept for UI; the avatar is now the client's own media when available)
  final List<Map<String, String>> _avatarPresets = [
    {'id': 'Daisy-inskirt-20220818', 'label': 'Daisy', 'emoji': '👩'},
    {'id': 'josh_lite3_20230714', 'label': 'Josh', 'emoji': '👨'},
    {'id': 'Anna_public_3_20240108', 'label': 'Anna', 'emoji': '👩‍🦰'},
    {'id': 'Tyler-incasualsuit-20220721', 'label': 'Tyler', 'emoji': '🧑‍💼'},
  ];

  @override
  void initState() {
    super.initState();
    _audioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      final playing =
          state.playing && state.processingState != ProcessingState.completed;
      if (playing != _isPlayingAudio) {
        setState(() => _isPlayingAudio = playing);
      }
      if (state.processingState == ProcessingState.completed) {
        _audioPlayer.seek(Duration.zero);
        _audioPlayer.pause();
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _sceneController.dispose();
    super.dispose();
  }

  // ── File picker ────────────────────────────────────────────────────
  void _toast(String msg, {Color color = Colors.red}) {
    Fluttertoast.showToast(
      msg: msg,
      toastLength: Toast.LENGTH_LONG,
      backgroundColor: color,
      textColor: Colors.white,
    );
  }

  Future<void> _pickAudioFile() async {
    try {
      setState(() {
        _errorMessage = null;
      });

      // withData: true makes file_picker load the bytes itself (works for
      // content:// URIs from Google Drive / Downloads on Android and on web).
      final pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac'],
        withData: true,
        allowMultiple: false,
      );

      if (pickedFiles == null || pickedFiles.files.isEmpty) {
        debugPrint('[ProArea] Seleção de áudio cancelada pelo usuário');
        return;
      }

      final file = pickedFiles.files.first;
      debugPrint(
        '[ProArea] Arquivo escolhido: name=${file.name} size=${file.size} '
        'path=${file.path} hasBytes=${file.bytes != null}',
      );

      Uint8List? bytes = file.bytes;

      // Fallback 1: read from the stream (some providers only expose a stream)
      if ((bytes == null || bytes.isEmpty) && file.readStream != null) {
        try {
          final builder = BytesBuilder(copy: false);
          await for (final chunk in file.readStream!) {
            builder.add(chunk);
          }
          bytes = builder.takeBytes();
          debugPrint('[ProArea] Bytes lidos via readStream: ${bytes.length}');
        } catch (e) {
          debugPrint('[ProArea] Falha ao ler readStream: $e');
        }
      }

      // Fallback 2: read from the local path using dart:io
      if ((bytes == null || bytes.isEmpty) && !kIsWeb && file.path != null) {
        bytes = await _readFileFromPath(file.path!);
      }

      if (bytes == null || bytes.isEmpty) {
        const msg =
            'Seleção do áudio: não foi possível ler o arquivo. Se estiver no Google Drive, baixe-o para o aparelho e tente novamente.';
        debugPrint('[ProArea] $msg');
        setState(() => _errorMessage = msg);
        _toast(msg);
        return;
      }

      if (bytes.length > AudioUploadService.maxBytes) {
        const msg = 'Seleção do áudio: arquivo muito grande. O limite é 50 MB.';
        setState(() => _errorMessage = msg);
        _toast(msg);
        return;
      }

      setState(() {
        _audioBytes = bytes;
        _audioFileName = file.name;
        _audioPublicUrl = null;
        _isPlayingAudio = false;
        _audioApproved = false;
        _playerError = null;
        _audioDurationSeconds = 0;
        _errorMessage = null;
      });
      await _audioPlayer.stop();

      // Upload immediately so the public URL is ready for the player
      await _uploadPickedAudio();
    } catch (e) {
      debugPrint('[ProArea] Erro ao selecionar arquivo: $e');
      final msg =
          'Seleção do áudio: ${e.toString().replaceAll('Exception: ', '')}';
      setState(() => _errorMessage = msg);
      _toast(msg);
    }
  }

  Future<Uint8List?> _readFileFromPath(String path) async {
    if (kIsWeb) return null;
    try {
      final file = File(path);
      if (await file.exists()) {
        final data = await file.readAsBytes();
        debugPrint('[ProArea] Bytes lidos via File($path): ${data.length}');
        return data;
      }
      debugPrint('[ProArea] Arquivo não existe no caminho: $path');
    } catch (e) {
      debugPrint('[ProArea] Falha ao ler File($path): $e');
    }
    return null;
  }

  Future<void> _uploadPickedAudio() async {
    if (_audioBytes == null) return;
    setState(() {
      _isUploadingAudio = true;
      _errorMessage = null;
    });
    try {
      final url = await AudioUploadService.instance.uploadAudio(
        bytes: _audioBytes!,
        fileName: _audioFileName ?? 'audio.mp3',
      );
      debugPrint('[ProArea] Áudio público atribuído ao player: $url');
      if (!mounted) return;
      // The upload succeeded: expose the URL right away so the player and
      // the generation step never depend on the player loading it.
      setState(() {
        _audioPublicUrl = url;
        _isUploadingAudio = false;
        _isLoadingPlayer = true;
        _playerError = null;
      });
      final loaded = await _loadPlayerSource(url);
      if (!mounted) return;
      setState(() {
        _isLoadingPlayer = false;
        if (loaded != null) {
          _audioDurationSeconds = loaded.inMilliseconds / 1000.0;
        } else {
          _playerError =
              'Não foi possível carregar a prévia do áudio. Toque em "Tentar novamente".';
        }
      });
      _toast('Áudio enviado: ${_audioFileName ?? ''}', color: Colors.green);
    } catch (e) {
      final msg =
          'Upload do áudio: ${e.toString().replaceAll('Exception: ', '')}';
      debugPrint('[ProArea] $msg');
      if (!mounted) return;
      setState(() {
        _isUploadingAudio = false;
        _errorMessage = msg;
      });
      _toast(msg);
    }
  }

  /// Loads [url] into the player. Tries the plain URL first and falls back to
  /// downloading the bytes from the public URL (the same file we just
  /// uploaded) so playback works even when streaming from the URL fails.
  /// Returns the duration, or null when it could not be loaded.
  Future<Duration?> _loadPlayerSource(String url) async {
    try {
      final d = await _audioPlayer.setUrl(url);
      return d ?? _audioPlayer.duration;
    } catch (e) {
      debugPrint('[ProArea] setUrl falhou ($e). Tentando reabrir a fonte.');
    }
    try {
      final d = await _audioPlayer.setAudioSource(
        AudioSource.uri(Uri.parse(url)),
        preload: true,
      );
      return d ?? _audioPlayer.duration;
    } catch (e) {
      debugPrint('[ProArea] Falha ao abrir pela URL: $e. Usando bytes locais.');
    }
    // Last resort: play the bytes already in memory (the exact file the
    // client picked), so the preview opens even if the bucket URL does not.
    final bytes = _audioBytes;
    if (bytes == null || bytes.isEmpty) return null;
    try {
      final d = await _audioPlayer.setAudioSource(
        _MemoryAudioSource(bytes, _mimeForName(_audioFileName)),
        preload: true,
      );
      return d ?? _audioPlayer.duration;
    } catch (e) {
      debugPrint('[ProArea] Falha ao abrir o áudio local no player: $e');
      return null;
    }
  }

  String _mimeForName(String? name) {
    final ext = (name ?? '').split('.').last.toLowerCase();
    switch (ext) {
      case 'wav':
        return 'audio/wav';
      case 'm4a':
        return 'audio/mp4';
      case 'aac':
        return 'audio/aac';
      case 'ogg':
        return 'audio/ogg';
      case 'flac':
        return 'audio/flac';
      default:
        return 'audio/mpeg';
    }
  }

  Future<void> _togglePlayAudio() async {
    final url = _audioPublicUrl;
    if (url == null) return;
    try {
      if (_audioPlayer.playing) {
        await _audioPlayer.pause();
        if (mounted) setState(() => _isPlayingAudio = false);
      } else {
        // Make sure a source is loaded before playing.
        if (_audioPlayer.audioSource == null ||
            _audioPlayer.processingState == ProcessingState.idle) {
          if (mounted) {
            setState(() {
              _isLoadingPlayer = true;
              _playerError = null;
            });
          }
          final loaded = await _loadPlayerSource(url);
          if (mounted) setState(() => _isLoadingPlayer = false);
          if (loaded == null) {
            throw Exception('fonte de áudio não carregada');
          }
          if (mounted && _audioDurationSeconds <= 0) {
            setState(
              () => _audioDurationSeconds = loaded.inMilliseconds / 1000.0,
            );
          }
        }
        // play() completes only when playback ends, so do not await it.
        unawaited(
          _audioPlayer.play().catchError((Object e) {
            debugPrint('[ProArea] Erro durante a reprodução: $e');
          }),
        );
      }
    } catch (e) {
      debugPrint('[ProArea] Erro ao reproduzir áudio: $e');
      if (mounted) {
        setState(() {
          _isPlayingAudio = false;
          _isLoadingPlayer = false;
          _playerError =
              'Não foi possível tocar o áudio. Toque em "Tentar novamente".';
        });
      }
      _toast('Reprodução do áudio: não foi possível tocar o arquivo.');
    }
  }

  Future<void> _retryLoadPlayer() async {
    final url = _audioPublicUrl;
    if (url == null) return;
    setState(() {
      _isLoadingPlayer = true;
      _playerError = null;
    });
    final loaded = await _loadPlayerSource(url);
    if (!mounted) return;
    setState(() {
      _isLoadingPlayer = false;
      if (loaded != null) {
        _audioDurationSeconds = loaded.inMilliseconds / 1000.0;
      } else {
        _playerError =
            'Ainda não foi possível carregar o áudio. Verifique sua conexão e tente novamente.';
      }
    });
  }

  Future<void> _approveAudio() async {
    if (_audioPublicUrl == null) return;
    await _audioPlayer.pause();
    if (!mounted) return;
    setState(() => _audioApproved = true);
    _toast('Áudio aprovado! Agora escolha o cenário.', color: Colors.green);
  }

  void _revokeApproval() {
    setState(() => _audioApproved = false);
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Generate video ─────────────────────────────────────────────────
  Future<void> _generateVideo() async {
    if (_audioBytes == null) {
      setState(() => _errorMessage = 'Selecione um arquivo de áudio primeiro.');
      _toast('Selecione um arquivo de áudio primeiro.', color: Colors.orange);
      return;
    }

    if (!_audioApproved) {
      const msg = 'Ouça a prévia e aprove o áudio antes de gerar o vídeo.';
      setState(() => _errorMessage = msg);
      _toast(msg, color: Colors.orange);
      return;
    }

    final scene = _sceneController.text.trim().isNotEmpty
        ? _sceneController.text.trim()
        : _selectedScene;

    if (scene.isEmpty) {
      setState(() => _errorMessage = 'Escolha ou descreva um cenário visual.');
      _toast('Escolha ou descreva um cenário visual.', color: Colors.orange);
      return;
    }

    if (!VideoRenderService.isConfigured) {
      const msg = VideoRenderService.notConfiguredMessage;
      setState(() => _errorMessage = msg);
      _toast(msg);
      return;
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
      _videoUrl = null;
      _statusMessage = 'Processando áudio';
    });

    PipelineStep currentStep = PipelineStep.audioUpload;

    try {
      // ── Step 1: upload audio to Supabase Storage → public URL ──
      debugPrint('[ProArea] ETAPA 1/2 — upload do áudio para o Supabase');
      final rawUrl =
          _audioPublicUrl ??
          await AudioUploadService.instance.uploadAudio(
            bytes: _audioBytes!,
            fileName: _audioFileName ?? 'audio.mp3',
          );
      final audioUrl = await AudioUploadService.instance
          .resolveAccessibleAudioUrl(rawUrl);
      debugPrint('[ProArea] Áudio público: $audioUrl');

      // ── Step 2: dynamic timeline → parallel takes on the external GPU ──
      currentStep = PipelineStep.videoRender;
      var duration = _audioDurationSeconds;
      if (duration <= 0) {
        final d = await _loadPlayerSource(audioUrl);
        duration = (d?.inMilliseconds ?? 0) / 1000.0;
      }
      if (duration <= 0) {
        throw PipelineException(
          PipelineStep.audioUpload,
          'Não foi possível ler a duração do áudio.',
        );
      }
      if (duration > 300) {
        throw PipelineException(
          PipelineStep.audioUpload,
          'O áudio tem mais de 5 minutos. O limite do videoclipe é 5:00.',
        );
      }
      debugPrint('[ProArea] Duração do áudio: ${duration}s');

      final result = await VideoRenderService.instance.render(
        audioUrl: audioUrl,
        audioDurationSeconds: duration,
        scenario: scene,
        title: _audioFileName ?? 'Minha Música',
        onState: (s) {
          if (mounted) setState(() => _statusMessage = s.label);
        },
      );
      final videoUrl = result.videoUrl;
      debugPrint('[ProArea] Vídeo pronto: $videoUrl');

      if (mounted) {
        setState(() {
          _isProcessing = false;
          _videoUrl = videoUrl;
          _statusMessage = '✅ Vídeo pronto!';
        });
        _toast('Vídeo pronto!', color: Colors.green);

        // Vídeo com áudio próprio NÃO vai automaticamente ao streaming:
        // só publica com o aceite expresso do aviso.
        final optIn = await showStreamingOptInDialog(context);
        await VideoRenderService.instance.setStreamingOptIn(
          result.jobId,
          optIn,
        );
        if (!mounted) return;
        _toast(
          optIn
              ? 'Vídeo publicado no Streaming Nossa Música.'
              : 'Vídeo mantido apenas no seu painel.',
          color: optIn ? Colors.green : Colors.blueGrey,
        );

        context.push(
          '/video-preview-screen',
          extra: {
            'videoUrl': videoUrl,
            'songTitle': _audioFileName ?? 'Minha Música',
            'musicStyle': 'Profissional',
          },
        );
      }
    } catch (e) {
      final PipelineStep failedStep = e is PipelineException
          ? e.step
          : (e is AudioUploadException
                ? PipelineStep.audioUpload
                : currentStep);
      final label = PipelineException(failedStep, '').stepLabel;
      final detail = e.toString().replaceAll('Exception: ', '');
      final msg = 'Falha na etapa "$label": $detail';
      debugPrint('[ProArea] ERRO — $msg');
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = msg;
          _statusMessage = '';
        });
        _toast(msg);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A1A),
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
        ),
        title: Text(
          'Área do Profissional',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'PRO',
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          32 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A2E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.primary.withAlpha(60)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.upload_file_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Upload de Áudio Pronto',
                          style: GoogleFonts.outfit(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Envie seu MP3/WAV/M4A e gere o lip-sync com avatar no servidor GPU',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: Colors.white.withAlpha(160),
                            height: 1.4,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            _buildStepHeader(
              '1',
              'Selecione o Áudio',
              Icons.audio_file_rounded,
            ),
            const SizedBox(height: 12),
            _buildAudioUploadCard(),

            if (_isUploadingAudio) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Enviando áudio...',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.white.withAlpha(180),
                    ),
                  ),
                ],
              ),
            ],

            if (_audioPublicUrl != null) ...[
              const SizedBox(height: 14),
              _buildAudioPreviewCard(),
            ],

            const SizedBox(height: 28),

            _buildStepHeader('2', 'Escolha o Avatar', Icons.person_rounded),
            const SizedBox(height: 12),
            _buildAvatarSelector(),

            const SizedBox(height: 28),

            _buildStepHeader('3', 'Cenário Visual', Icons.landscape_rounded),
            const SizedBox(height: 12),
            _buildSceneSelector(),

            const SizedBox(height: 12),
            _buildSceneTextField(),

            const SizedBox(height: 32),

            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.withAlpha(30),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withAlpha(80)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.redAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.redAccent,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (_isProcessing && _statusMessage.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(30),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primary.withAlpha(80)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _statusMessage,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.white.withAlpha(200),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_isProcessing || !_audioApproved)
                    ? null
                    : _generateVideo,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  disabledBackgroundColor: AppTheme.primary.withAlpha(80),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: _isProcessing
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Gerando Vídeo...',
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.movie_creation_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Gerar Lip-Sync com Avatar',
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 16),

            Center(
              child: Text(
                'Powered by servidor GPU próprio • Sem geração de letra',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: Colors.white.withAlpha(100),
                ),
              ),
            ),

            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }

  Widget _buildStepHeader(String step, String title, IconData icon) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
            ),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              step,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Icon(icon, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildAudioUploadCard() {
    return GestureDetector(
      onTap: _isProcessing ? null : _pickAudioFile,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _audioBytes != null
                ? AppTheme.primary.withAlpha(120)
                : Colors.white.withAlpha(40),
            width: _audioBytes != null ? 1.5 : 1,
          ),
        ),
        child: _audioBytes == null
            ? Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.upload_rounded,
                      color: AppTheme.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Toque para selecionar o áudio',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'MP3, WAV, M4A, AAC • Máx. 50 MB',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: Colors.white.withAlpha(120),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.audio_file_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _audioFileName ?? 'Áudio selecionado',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${(_audioBytes!.length / 1024 / 1024).toStringAsFixed(1)} MB • Pronto para enviar',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: Colors.greenAccent.withAlpha(200),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      await _audioPlayer.stop();
                      if (!mounted) return;
                      setState(() {
                        _audioBytes = null;
                        _audioFileName = null;
                        _audioPublicUrl = null;
                        _audioApproved = false;
                        _playerError = null;
                        _audioDurationSeconds = 0;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(20),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildAudioPreviewCard() {
    final total =
        _audioPlayer.duration ??
        Duration(milliseconds: (_audioDurationSeconds * 1000).round());
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _audioApproved
              ? Colors.greenAccent.withAlpha(140)
              : AppTheme.primary.withAlpha(90),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _audioApproved
                    ? Icons.check_circle_rounded
                    : Icons.headphones_rounded,
                color: _audioApproved ? Colors.greenAccent : AppTheme.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _audioApproved
                      ? 'Áudio aprovado'
                      : 'Ouça a prévia e aprove o áudio',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_playerError != null) ...[
            Text(
              _playerError!,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.redAccent,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _isLoadingPlayer ? null : _retryLoadPlayer,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Tentar novamente'),
            ),
          ] else
            Row(
              children: [
                _isLoadingPlayer
                    ? const SizedBox(
                        width: 48,
                        height: 48,
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      )
                    : IconButton(
                        iconSize: 44,
                        padding: EdgeInsets.zero,
                        onPressed: _isProcessing ? null : _togglePlayAudio,
                        icon: Icon(
                          _isPlayingAudio
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_fill_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                const SizedBox(width: 6),
                Expanded(
                  child: StreamBuilder<Duration>(
                    stream: _audioPlayer.positionStream,
                    builder: (context, snapshot) {
                      final pos = snapshot.data ?? Duration.zero;
                      final totalMs = total.inMilliseconds;
                      final maxMs = totalMs > 0 ? totalMs.toDouble() : 1.0;
                      final value = pos.inMilliseconds
                          .clamp(0, maxMs.toInt())
                          .toDouble();
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 6,
                              ),
                            ),
                            child: Slider(
                              min: 0,
                              max: maxMs,
                              value: value,
                              activeColor: AppTheme.primary,
                              inactiveColor: Colors.white.withAlpha(40),
                              onChanged: totalMs > 0
                                  ? (v) => _audioPlayer.seek(
                                      Duration(milliseconds: v.toInt()),
                                    )
                                  : null,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _fmt(pos),
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: Colors.white.withAlpha(160),
                                ),
                              ),
                              Text(
                                _fmt(total),
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  color: Colors.white.withAlpha(160),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          _audioApproved
              ? SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isProcessing ? null : _revokeApproval,
                    icon: const Icon(Icons.undo_rounded, size: 18),
                    label: const Text('Desfazer aprovação'),
                  ),
                )
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: (_playerError != null || _isLoadingPlayer)
                        ? null
                        : _approveAudio,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 20),
                    label: Text(
                      'Aprovar áudio',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildAvatarSelector() {
    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _avatarPresets.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final avatar = _avatarPresets[index];
          final isSelected = _selectedAvatarId == avatar['id'];
          return GestureDetector(
            onTap: () => setState(() => _selectedAvatarId = avatar['id']),
            child: Container(
              width: 72,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.primary.withAlpha(40)
                    : const Color(0xFF1A1A2E),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? AppTheme.primary
                      : Colors.white.withAlpha(30),
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(avatar['emoji']!, style: const TextStyle(fontSize: 24)),
                  const SizedBox(height: 4),
                  Text(
                    avatar['label']!,
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppTheme.primary
                          : Colors.white.withAlpha(180),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSceneSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _scenePresets.map((preset) {
        final isSelected = _selectedScene == preset['value'];
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedScene = preset['value'] as String;
              _sceneController.text = '';
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.primary.withAlpha(40)
                  : const Color(0xFF1A1A2E),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? AppTheme.primary
                    : Colors.white.withAlpha(30),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomIconWidget(
                  iconName: preset['icon'] as String,
                  color: isSelected
                      ? AppTheme.primary
                      : Colors.white.withAlpha(160),
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  preset['label'] as String,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? AppTheme.primary
                        : Colors.white.withAlpha(180),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSceneTextField() {
    return TextField(
      controller: _sceneController,
      style: GoogleFonts.outfit(fontSize: 13, color: Colors.white),
      maxLines: 2,
      onChanged: (_) {
        if (_sceneController.text.isNotEmpty) {
          setState(() => _selectedScene = '');
        }
      },
      decoration: InputDecoration(
        hintText: 'Ou descreva seu próprio cenário visual...',
        hintStyle: GoogleFonts.outfit(
          fontSize: 13,
          color: Colors.white.withAlpha(80),
        ),
        filled: true,
        fillColor: const Color(0xFF1A1A2E),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withAlpha(30)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withAlpha(30)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.primary),
        ),
        prefixIcon: Icon(
          Icons.landscape_rounded,
          color: Colors.white.withAlpha(100),
          size: 18,
        ),
      ),
    );
  }
}

/// Plays audio bytes held in memory (works on web and mobile) so the preview
/// opens regardless of the remote URL.
class _MemoryAudioSource extends StreamAudioSource {
  final Uint8List _bytes;
  final String _contentType;

  _MemoryAudioSource(this._bytes, this._contentType);

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final s = start ?? 0;
    final e = end ?? _bytes.length;
    return StreamAudioResponse(
      sourceLength: _bytes.length,
      contentLength: e - s,
      offset: s,
      stream: Stream<List<int>>.value(_bytes.sublist(s, e)),
      contentType: _contentType,
    );
  }
}
