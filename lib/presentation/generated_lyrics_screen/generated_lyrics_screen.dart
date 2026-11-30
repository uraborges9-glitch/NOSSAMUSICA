import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/admin_notifier.dart';
import '../../providers/chat_notifier.dart';
import '../../providers/image_generation_notifier.dart';
import '../../providers/plan_notifier.dart';
import '../../services/audio_upload_service.dart';
import '../../services/content_ethics_filter.dart';
import '../../services/custom_gpu_service.dart';
import '../../services/song_tracking_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/plan_checkout_dialog.dart';
import '../../widgets/terms_of_use_content.dart';
import '../../widgets/video_production_dialog.dart';
import '../../widgets/loading_skeleton_widget.dart';
import './widgets/audio_preview_player_widget.dart';
import './widgets/lyrics_action_bar_widget.dart';
import './widgets/lyrics_card_widget.dart';
import './widgets/narration_player_widget.dart';

class GeneratedLyricsScreen extends ConsumerStatefulWidget {
  final String? storyText;
  final String? songTitle;
  final String? musicStyle;
  final String? generatedLyrics;
  final String? visualScenario;

  const GeneratedLyricsScreen({
    super.key,
    this.storyText,
    this.songTitle,
    this.musicStyle,
    this.generatedLyrics,
    this.visualScenario,
  });

  @override
  ConsumerState<GeneratedLyricsScreen> createState() =>
      _GeneratedLyricsScreenState();
}

class _GeneratedLyricsScreenState extends ConsumerState<GeneratedLyricsScreen>
    with SingleTickerProviderStateMixin {
  bool _isRegenerating = false;
  bool _isEditing = false;
  bool _isGeneratingAudio = false;
  bool _lyricsApproved = false;
  bool _audioApproved = false;
  bool _audioReviewing = false;
  String? _audioUrl;
  String? _audioError;
  String _audioGenerationStatus = '';
  // Stores raw MP3 bytes (used for playback when the server returns no URL)
  List<int>? _generatedAudioBytes;

  // Visual scenario image state
  bool _isGeneratingImage = false;
  String? _generatedImageB64;
  bool _imageGenerationAttempted = false;

  // GPU video state
  bool _isGeneratingVideo = false;
  String? _heygenVideoUrl;
  String _videoStatus = '';
  bool _videoStandby = false;
  String _videoScenario = '';
  String? _videoAvatarId;
  bool _audioUnlocked = false;

  // Voice gender selector
  String _voiceGender = 'female'; // 'male' or 'female'

  String _successProvider = '';

  // Song ID for tracking (used to save video URL later)
  String? _currentSongId;

  late AnimationController _entranceController;
  late Animation<double> _entranceFade;
  late Animation<Offset> _entranceSlide;

  late String _songTitle;
  late String _musicStyle;

  static const _chatConfig = ChatConfig(
    provider: 'VENTURA',
    model: 'ventura',
    streaming: false,
  );

  static const _imageConfig = ImageGenerationConfig(
    provider: 'VENTURA',
    model: 'ventura',
  );

  late TextEditingController _lyricsController;

  @override
  void initState() {
    super.initState();
    _songTitle = widget.songTitle ?? 'Minha Música';
    _musicStyle = widget.musicStyle ?? 'Sertanejo';

    final initialLyrics =
        (widget.generatedLyrics != null && widget.generatedLyrics!.isNotEmpty)
        ? widget.generatedLyrics!
        : '';

    _lyricsController = TextEditingController(text: initialLyrics);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _entranceFade = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _entranceSlide =
        Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: Curves.easeOutCubic,
          ),
        );
    _entranceController.forward();

    // Auto-generate visual scenario image if description was provided
    if (widget.visualScenario != null && widget.visualScenario!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _generateVisualScenario();
      });
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _lyricsController.dispose();
    super.dispose();
  }

  Future<void> _generateVisualScenario() async {
    if (widget.visualScenario == null || widget.visualScenario!.isEmpty) return;
    setState(() {
      _isGeneratingImage = true;
      _imageGenerationAttempted = true;
    });

    try {
      final result = await ref
          .read(imageGenerationNotifierProvider(_imageConfig).notifier)
          .generate(
            widget.visualScenario!,
            parameters: {'size': '1024x1024', 'quality': 'medium'},
          );

      if (!mounted) return;

      // Try to extract b64_json from the result directly (returned by generate())
      // or fall back to reading the notifier state.
      String? b64;

      if (result != null) {
        final dataList = result['data'] as List?;
        if (dataList != null && dataList.isNotEmpty) {
          b64 = dataList[0]['b64_json'] as String?;
        }
      }

      if (b64 == null) {
        final imgState = ref.read(
          imageGenerationNotifierProvider(_imageConfig),
        );
        if (imgState.image != null) {
          final dataList = imgState.image!['data'] as List?;
          if (dataList != null && dataList.isNotEmpty) {
            b64 = dataList[0]['b64_json'] as String?;
          }
        }
      }

      setState(() {
        _generatedImageB64 = b64;
        _isGeneratingImage = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isGeneratingImage = false);
        Fluttertoast.showToast(
          msg:
              'Erro ao gerar cenário visual: ${e.toString().replaceFirst('Exception: ', '')}',
          backgroundColor: Colors.orange,
          toastLength: Toast.LENGTH_LONG,
        );
      }
    }
  }

  Future<void> _generateHeyGenVideo() async {
    if (!_audioApproved || _audioUrl == null) {
      Fluttertoast.showToast(
        msg: 'Aprove o áudio antes de gerar o vídeo.',
        backgroundColor: Colors.orange,
      );
      return;
    }

    if (!CustomGpuService.isConfigured) {
      Fluttertoast.showToast(
        msg: CustomGpuService.notConfiguredMessage,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    // "Produzir Vídeo": cenário + avatar (foto própria ou lista da Ventura).
    // O vídeo é gerado normalmente junto com a produção e alimenta o
    // catálogo do Streaming Nossa Música (sem bloqueio de pagamento).
    final bypass = ref.read(adminProvider).isBypassEnabled;
    final choice = await showDialog<VideoProductionChoice>(
      context: context,
      builder: (_) => VideoProductionDialog(
        initialScenario: widget.visualScenario ?? '',
        alreadyPaid: true,
      ),
    );
    if (choice == null || !mounted) return;
    _videoScenario = choice.scenario;
    _videoAvatarId = choice.avatarId;

    // Diretriz de ética interna: bloqueia pedidos impróprios.
    if (ContentEthicsFilter.isBlocked([
      _videoScenario,
      _lyricsController.text,
    ])) {
      Fluttertoast.showToast(
        msg: ContentEthicsFilter.blockedMessage,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    if (bypass) {
      debugPrint('[Video] admin bypass ativo');
    }

    setState(() {
      _isGeneratingVideo = true;
      _heygenVideoUrl = null;
      _videoStandby = false;
      _videoStatus = 'Enviando pedido para a Ventura IA...';
    });

    try {
      // Make sure the audio is a public URL the GPU server can read.
      String audioUrl = _audioUrl!;
      if (audioUrl == 'bytes://generated' && _generatedAudioBytes != null) {
        audioUrl = await AudioUploadService.instance.uploadAudio(
          bytes: Uint8List.fromList(_generatedAudioBytes!),
          fileName: 'track.mp3',
        );
      } else {
        audioUrl = await AudioUploadService.instance.resolveAccessibleAudioUrl(
          audioUrl,
        );
      }

      // Client avatar (photo/video captured by camera or uploaded)
      final avatar = AvatarMediaHolder.instance.media;
      String? avatarUrl;
      if (avatar != null) {
        if (mounted) setState(() => _videoStatus = 'Enviando seu avatar...');
        avatarUrl = await CustomGpuService.instance.ensureAvatarUploaded(
          avatar,
        );
      }

      final job = await CustomGpuService.instance.generateMedia(
        lyrics: _lyricsController.text,
        title: _songTitle,
        style: _musicStyle,
        avatarUrl: avatarUrl,
        avatarIsVideo: avatar?.isVideo ?? false,
        audioUrl: audioUrl,
        visualScenario: _videoScenario.isNotEmpty
            ? _videoScenario
            : widget.visualScenario,
        avatarId: _videoAvatarId,
        generateMusic: false,
        generateVideo: true,
        onStatusUpdate: (status) {
          if (mounted) setState(() => _videoStatus = status);
        },
      );

      if (job.videoUrl == null) {
        throw PipelineException(
          PipelineStep.videoRender,
          'A Ventura IA concluiu sem entregar o vídeo MP4.',
        );
      }

      // Refinamento (OpenAI/Gemini) feito pela Ventura IA antes da entrega
      // final à vitrine do Criador de Conteúdo.
      if (mounted) {
        setState(() => _videoStatus = 'Ventura IA refinando o vídeo...');
      }
      final refined = await CustomGpuService.instance.refineVideo(
        videoUrl: job.videoUrl!,
        title: _songTitle,
        lyrics: _lyricsController.text,
        onStatusUpdate: (status) {
          if (mounted) setState(() => _videoStatus = status);
        },
      );
      final finalRemote = refined.videoUrl ?? job.videoUrl!;

      if (mounted) setState(() => _videoStatus = 'Salvando vídeo...');
      final videoUrl = await CustomGpuService.instance.saveFinalMediaToSupabase(
        remoteUrl: finalRemote,
        fileName: '${_songTitle}_clip.mp4',
      );

      if (!mounted) return;

      // Save video URL to Supabase
      if (_currentSongId != null) {
        await SongTrackingService.instance.recordVideoComplete(
          songId: _currentSongId!,
          videoUrl: videoUrl,
        );
      }

      setState(() {
        _isGeneratingVideo = false;
        _heygenVideoUrl = videoUrl;
        _videoStandby = true;
        _videoStatus = '';
      });

      context.push(
        '/video-preview-screen',
        extra: {
          'videoUrl': videoUrl,
          'songTitle': _songTitle,
          'musicStyle': _musicStyle,
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGeneratingVideo = false;
        _videoStatus = '';
      });
      final videoErr = e.toString().replaceFirst('Exception: ', '');
      debugPrint('[GPU-DIAG] Erro ao gerar vídeo: $videoErr');
      _showAudioError('Erro ao gerar vídeo:\n$videoErr');
    }
  }

  void _regenerate() async {
    // Reset approval when regenerating so user must re-approve the new lyrics
    setState(() => _lyricsApproved = false);
    if (ContentEthicsFilter.isBlocked([widget.storyText, _songTitle])) {
      Fluttertoast.showToast(
        msg: ContentEthicsFilter.blockedMessage,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }
    if (widget.storyText == null || widget.storyText!.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Sem dados da história para regenerar.',
        backgroundColor: Colors.orange,
      );
      return;
    }

    setState(() => _isRegenerating = true);

    final systemPrompt =
        '''Você é um compositor profissional brasileiro especializado em criar letras de músicas personalizadas e emocionantes.
Sua tarefa é criar uma letra DIFERENTE e igualmente emocionante com base na mesma história do usuário.

REGRAS OBRIGATÓRIAS:
1. A letra deve ter: [Verso 1], [Pré-Refrão] (opcional), [Refrão], [Verso 2], [Pré-Refrão] (opcional), [Refrão], [Ponte], [Refrão Final]
2. Use os nomes reais das pessoas mencionadas na história
3. Incorpore detalhes específicos da história
4. O estilo musical e tom devem influenciar o vocabulário e a cadência das rimas
5. Escreva em português brasileiro
6. A letra deve ser poética, emotiva e adequada para ser cantada
7. Crie uma versão NOVA e DIFERENTE da anterior
8. Retorne APENAS a letra formatada, sem explicações adicionais''';

    final userMessage =
        '''Crie uma nova versão da letra de música no estilo $_musicStyle baseada nesta história:

${widget.storyText}

Título: $_songTitle''';

    try {
      await ref
          .read(chatNotifierProvider(_chatConfig).notifier)
          .sendMessage(
            [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userMessage},
            ],
            parameters: {'max_completion_tokens': 1200},
          );

      if (!mounted) return;

      final chatState = ref.read(chatNotifierProvider(_chatConfig));

      if (chatState.error != null) {
        setState(() => _isRegenerating = false);
        Fluttertoast.showToast(
          msg:
              'Erro ao regenerar: ${chatState.error.toString().replaceFirst('Exception: ', '')}',
          backgroundColor: Colors.red,
          toastLength: Toast.LENGTH_LONG,
        );
        return;
      }

      // Only update lyrics if we actually got a non-empty response
      if (chatState.response.trim().isNotEmpty) {
        _lyricsController.text = chatState.response.trim();
      } else {
        Fluttertoast.showToast(
          msg: 'A Ventura IA não retornou a letra. Tente novamente.',
          backgroundColor: Colors.orange,
          toastLength: Toast.LENGTH_LONG,
        );
      }

      setState(() => _isRegenerating = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isRegenerating = false);
      Fluttertoast.showToast(
        msg:
            'Erro ao regenerar: ${e.toString().replaceFirst('Exception: ', '')}',
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  Future<void> _approveLyrics() async {
    // Letra é a primeira etapa da criação sob demanda: liberada sem assinatura.
    setState(() => _lyricsApproved = true);
  }

  Future<void> _downloadFullAudio() async {
    final bypass = ref.read(adminProvider).isBypassEnabled;
    if (!bypass && !_audioUnlocked) {
      final consumed = await ref.read(planProvider.notifier).consumeAudio();
      if (!consumed) {
        if (!mounted) return;
        await showDialog(
          context: context,
          builder: (_) =>
              const PlanCheckoutDialog(mode: PlanCheckoutMode.audio),
        );
        return;
      }
    }
    if (!mounted) return;
    setState(() => _audioUnlocked = true);
    final url = _audioUrl;
    if (url != null && url.startsWith('http')) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } else {
      Fluttertoast.showToast(
        msg: 'Áudio completo liberado.',
        backgroundColor: Colors.green,
      );
    }
  }

  Future<void> _proceedToAudio() async {
    // Áudio já gerado: volta para a parada de aprovação.
    if (_audioUrl != null) {
      setState(() => _audioReviewing = true);
      return;
    }

    // Lembrete dos Termos de Uso antes de gerar a música.
    final termsOk = await confirmGenerationTerms(context);
    if (!termsOk || !mounted) return;

    // Diretriz de ética interna: letra/título não podem ter conteúdo impróprio.
    if (ContentEthicsFilter.isBlocked([_lyricsController.text, _songTitle])) {
      Fluttertoast.showToast(
        msg: ContentEthicsFilter.blockedMessage,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    final adminState = ref.read(adminProvider);
    final bypassEnabled = adminState.isBypassEnabled;

    setState(() {
      _isGeneratingAudio = true;
      _audioError = null;
      _successProvider = '';
    });

    // Track song generation start
    final songId = await SongTrackingService.instance.recordSongStart(
      songTitle: _songTitle,
      musicStyle: _musicStyle,
      lyrics: _lyricsController.text,
      isAdminBypass: bypassEnabled,
      creditsUsed: 0,
      voiceGender: _voiceGender,
    );

    if (songId != null) {
      setState(() => _currentSongId = songId);
    }

    // ─────────────────────────────────────────────────────────────────────
    // PROVIDER: Ventura IA (orchestrates ElevenLabs) — 3 attempts, 5s apart
    // ─────────────────────────────────────────────────────────────────────
    String? gpuError;
    GpuJobResult? gpuResult;
    String? gpuAudioUrl;
    String? gpuTaskId;

    if (CustomGpuService.isConfigured) {
      const maxAttempts = 3;
      for (int attempt = 1; attempt <= maxAttempts; attempt++) {
        // A Task ID means the GPU already accepted the job: never re-post it.
        if (gpuTaskId != null) break;
        try {
          if (mounted) {
            setState(() {
              _audioGenerationStatus = attempt == 1
                  ? 'Gerando sua música com a Ventura IA...'
                  : 'Ventura IA: tentativa $attempt de $maxAttempts...';
            });
          }

          final lyricsText = _lyricsController.text.trim();
          if (lyricsText.isEmpty) {
            throw PipelineException(
              PipelineStep.gpuServer,
              'A letra está vazia. Gere ou escreva a letra antes de criar a música.',
            );
          }

          final avatar = AvatarMediaHolder.instance.media;
          String? avatarUrl;
          if (avatar != null) {
            avatarUrl = await CustomGpuService.instance.ensureAvatarUploaded(
              avatar,
            );
          }

          gpuResult = await CustomGpuService.instance.generateMedia(
            lyrics: lyricsText,
            title: _songTitle,
            style: _musicStyle,
            avatarUrl: avatarUrl,
            avatarIsVideo: avatar?.isVideo ?? false,
            visualScenario: widget.visualScenario,
            generateMusic: true,
            generateVideo: false,
            onTaskId: (id) => gpuTaskId = id,
            onStatusUpdate: (status) {
              if (mounted) setState(() => _audioGenerationStatus = status);
            },
          );

          if (gpuResult.audioUrl == null) {
            throw PipelineException(
              PipelineStep.gpuServer,
              'A Ventura IA concluiu sem entregar o áudio.',
            );
          }

          // Status 'completed' → persist final media in Supabase
          if (mounted) {
            setState(() => _audioGenerationStatus = 'Salvando música...');
          }
          gpuAudioUrl = await CustomGpuService.instance
              .saveFinalMediaToSupabase(
                remoteUrl: gpuResult.audioUrl!,
                fileName: '$_songTitle.mp3',
              );

          gpuError = null;
          break;
        } catch (e) {
          gpuResult = null;
          gpuError = e.toString().replaceFirst('Exception: ', '');
          // ignore: avoid_print
          print('[GPU] erro (tentativa $attempt/$maxAttempts): $gpuError');

          if (gpuTaskId != null) {
            gpuError = 'Tarefa $gpuTaskId: $gpuError';
            break;
          }

          // A missing/invalid Ventura key can't be fixed by retrying.
          if (gpuError.contains('não está configurada') ||
              gpuError.contains('recusou a chave')) {
            break;
          }

          if (attempt < maxAttempts) {
            if (mounted) {
              setState(() {
                _audioGenerationStatus =
                    'Ventura IA indisponível, aguardando nova tentativa...';
              });
            }
            await Future.delayed(const Duration(seconds: 5));
          }
        }
      }
    } else {
      gpuError = CustomGpuService.notConfiguredMessage;
    }

    if (!mounted) return;

    // ─────────────────────────────────────────────────────────────────────
    // Handle results
    // ─────────────────────────────────────────────────────────────────────

    // CASE A: Ventura IA delivered the finished song
    if (gpuResult != null && gpuAudioUrl != null) {
      final finalAudioUrl = gpuAudioUrl;
      if (songId != null) {
        await SongTrackingService.instance.recordSongComplete(
          songId: songId,
          audioUrl: finalAudioUrl,
          imageUrl: null,
          gpuJobId: gpuResult.jobId,
        );
      }

      setState(() {
        _audioUrl = finalAudioUrl;
        _generatedAudioBytes = null;
        _isGeneratingAudio = false;
        _audioApproved = false;
        _audioReviewing = true;
        _successProvider = 'gpu';
      });

      // Parada obrigatória: o usuário ouve e aprova o áudio na tela.
      return;
    }

    // CASE B: Ventura IA failed — mostra o erro
    if (songId != null) {
      await SongTrackingService.instance.recordSongFailed(songId);
    }

    final errorMessage = gpuTaskId != null
        ? 'A Ventura IA não concluiu a tarefa:\n${gpuError ?? "Erro desconhecido"}'
        : 'Não foi possível gerar a música com a Ventura IA:\n${gpuError ?? "Erro desconhecido"}';

    setState(() {
      _isGeneratingAudio = false;
      _audioError = errorMessage;
    });
    _showAudioError(errorMessage);
  }

  void _showAudioError(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Erro na Geração de Áudio',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'A Ventura IA falhou após todas as tentativas automáticas. Motivo retornado:',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: SelectableText(
                    message,
                    style: GoogleFonts.sourceCodePro(
                      fontSize: 12,
                      color: Colors.red.shade900,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Os erros foram registrados no console para diagnóstico.',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: Colors.grey[500],
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Fechar',
              style: GoogleFonts.outfit(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _proceedToAudio();
            },
            child: Text(
              'Tentar Novamente',
              style: GoogleFonts.outfit(
                color: Colors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final planState = ref.watch(planProvider);

    // Listen for errors from the chat notifier
    ref.listen<ChatState>(chatNotifierProvider(_chatConfig), (previous, next) {
      if (next.error != null && previous?.error != next.error) {
        Fluttertoast.showToast(
          msg: next.error.toString(),
          backgroundColor: Colors.red,
          toastLength: Toast.LENGTH_LONG,
        );
      }
    });

    ref.listen<ImageGenerationState>(
      imageGenerationNotifierProvider(_imageConfig),
      (previous, next) {
        if (next.error != null && previous?.error != next.error) {
          Fluttertoast.showToast(
            msg: 'Erro ao gerar imagem: ${next.error}',
            backgroundColor: Colors.orange,
            toastLength: Toast.LENGTH_LONG,
          );
        }
      },
    );

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // Gradient AppBar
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
                          'Sua Letra Gerada ✨',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          widget.generatedLyrics != null
                              ? (_successProvider == 'gpu'
                                    ? 'Ventura IA (letra + música)'
                                    : 'Ventura IA')
                              : 'Revisada pela IA com carinho',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.white.withAlpha(204),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () => setState(() => _isEditing = !_isEditing),
                    icon: CustomIconWidget(
                      iconName: _isEditing ? 'check' : 'edit_outlined',
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const CustomIconWidget(
                      iconName: 'share_outlined',
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  // Plan quota badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(40),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_open_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${planState.audioCredits} áudio(s)',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _isRegenerating
                  ? _buildSkeletonState()
                  : FadeTransition(
                      opacity: _entranceFade,
                      child: SlideTransition(
                        position: _entranceSlide,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              // AI badge when lyrics were generated by OpenAI
                              if (widget.generatedLyrics != null &&
                                  widget.generatedLyrics!.isNotEmpty)
                                _buildAiBadge(),
                              // Empty state if no lyrics
                              if (_lyricsController.text.isEmpty)
                                _buildEmptyLyricsState()
                              else
                                LyricsCardWidget(
                                  songTitle: _songTitle,
                                  musicStyle: _musicStyle,
                                  lyricsController: _lyricsController,
                                  isEditing: _isEditing,
                                ),
                              const SizedBox(height: 16),

                              // ── STEP 2: Voice selector — shown directly below lyrics ──
                              // This is for the SINGING voice style sent to the GPU server,
                              // NOT for narration/locução.
                              if (_lyricsController.text.isNotEmpty &&
                                  !_isGeneratingAudio)
                                _buildVoiceGenderSelector(),

                              const SizedBox(height: 16),

                              // Visual scenario preview (free, shown before approval)
                              if (widget.visualScenario != null &&
                                  widget.visualScenario!.isNotEmpty)
                                _buildVisualScenarioSection(),
                              if (_lyricsController.text.isNotEmpty)
                                NarrationPlayerWidget(
                                  lyricsText: _lyricsController.text,
                                  songTitle: _songTitle,
                                ),
                              const SizedBox(height: 16),
                              // ── Approval gate ──
                              // Show approve button FIRST; credit banner & action bar
                              // only appear AFTER the user explicitly approves the lyrics.
                              if (!_lyricsApproved &&
                                  _lyricsController.text.isNotEmpty &&
                                  !_isGeneratingAudio)
                                _buildApprovalSection()
                              else ...[
                                // On-demand pricing info
                                if (!_isGeneratingAudio && !_audioReviewing)
                                  _buildCreditCostBanner(),
                                if (_isGeneratingAudio)
                                  _buildAudioGeneratingBanner(),
                                if (_audioReviewing && _audioUrl != null)
                                  _buildAudioApprovalSection(),
                                if (!_isGeneratingAudio && !_audioReviewing)
                                  LyricsActionBarWidget(
                                    onRegenerate: _regenerate,
                                    onProceed: _proceedToAudio,
                                    storyText: widget.storyText,
                                    generatedLyrics: _lyricsController.text,
                                  ),
                              ],
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualScenarioSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.primary, Color(0xFF9F67F5)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.image_outlined,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cenário Visual do Vídeo 🎬',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1C1917),
                        ),
                      ),
                      Text(
                        'Prévia gratuita gerada pela IA',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: const Color(0xFF9CA3AF),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'GRÁTIS',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF16A34A),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Scenario description
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Text(
                widget.visualScenario!,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: const Color(0xFF4B5563),
                  height: 1.5,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Image area
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _buildImageContent(),
            ),
          ),

          const SizedBox(height: 12),

          // Freemium note
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primary.withAlpha(12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: AppTheme.primary,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'O vídeo é gerado junto com a produção e entra no Streaming Nossa Música. Assistir é livre; para baixar o vídeo é preciso assinatura ativa + ${formatBrl(kVideoDownloadPrice)}.',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: AppTheme.primary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeyGenButton() {
    if (_isGeneratingVideo) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                color: AppTheme.primary,
                strokeWidth: 2.5,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _videoStatus.isNotEmpty
                    ? _videoStatus
                    : 'Gerando videoclipe...',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    if (_heygenVideoUrl != null) {
      return Column(
        children: [
          if (_videoStandby)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFBBF24)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.pause_circle_outline_rounded,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Vídeo publicado no Streaming Nossa Música. Assistir é livre; baixar exige assinatura ativa.',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: const Color(0xFFD97706),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.push(
                '/video-preview-screen',
                extra: {
                  'videoUrl': _heygenVideoUrl,
                  'songTitle': _songTitle,
                  'musicStyle': _musicStyle,
                },
              ),
              icon: const Icon(Icons.play_circle_outline, size: 18),
              label: Text(
                'Ver Videoclipe',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      );
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _generateHeyGenVideo,
        icon: const Icon(Icons.videocam_outlined, size: 18),
        label: Text(
          'Produzir Vídeo',
          style: GoogleFonts.outfit(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.primary,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppTheme.primary, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildImageContent() {
    if (_isGeneratingImage) {
      return Container(
        width: double.infinity,
        height: 220,
        color: const Color(0xFFF3F4F6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                color: AppTheme.primary,
                strokeWidth: 3,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Gerando cenário visual...',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'IA criando sua prévia gratuita',
              style: GoogleFonts.outfit(
                fontSize: 11,
                color: const Color(0xFF9CA3AF),
              ),
            ),
          ],
        ),
      );
    }

    if (_generatedImageB64 != null) {
      return Stack(
        children: [
          Image.memory(
            base64Decode(_generatedImageB64!),
            width: double.infinity,
            fit: BoxFit.cover,
          ),
          // Watermark overlay for freemium
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Colors.black.withAlpha(160), Colors.transparent],
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 13),
                  const SizedBox(width: 5),
                  Text(
                    'Prévia · Vídeo completo disponível ao exportar',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // Failed or not attempted with scenario
    if (_imageGenerationAttempted) {
      return Container(
        width: double.infinity,
        height: 140,
        color: const Color(0xFFF3F4F6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.image_not_supported_outlined,
              color: Color(0xFFD1D5DB),
              size: 36,
            ),
            const SizedBox(height: 8),
            Text(
              'Não foi possível gerar a prévia',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: const Color(0xFF9CA3AF),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _generateVisualScenario,
              icon: const Icon(Icons.refresh, size: 14),
              label: Text(
                'Tentar novamente',
                style: GoogleFonts.outfit(fontSize: 12),
              ),
              style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildEmptyLyricsState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.music_note_rounded,
            color: AppTheme.primary,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            'Nenhuma letra gerada',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Volte e preencha sua história para gerar uma letra personalizada.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF9CA3AF),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildCreditCostBanner() {
    const canAfford = true;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: canAfford ? const Color(0xFFF0FDF4) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: canAfford ? const Color(0xFF86EFAC) : const Color(0xFFFBBF24),
        ),
      ),
      child: Row(
        children: [
          Icon(
            canAfford
                ? Icons.check_circle_outline
                : Icons.warning_amber_rounded,
            color: canAfford
                ? const Color(0xFF16A34A)
                : const Color(0xFFD97706),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Gerar o áudio é grátis e você ouve uma prévia de $kAudioPreviewSeconds segundos. Áudio completo + download: ${formatBrl(kAudioDownloadPrice)}.',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: canAfford
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFD97706),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiBadge() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withAlpha(20),
            const Color(0xFF9F67F5).withAlpha(20),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primary.withAlpha(51)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, color: AppTheme.primary, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Gemini estruturou · OpenAI criou · GPU compõe',
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioGeneratingBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withAlpha(20),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              color: AppTheme.primary,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _audioGenerationStatus.isNotEmpty
                ? _audioGenerationStatus
                : 'Gerando sua música com a Ventura IA...',
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Isso pode levar alguns minutos.\nAguarde enquanto a IA compõe sua faixa.',
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: const Color(0xFF9CA3AF),
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonState() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                LoadingSkeletonWidget(width: double.infinity, height: 24),
                const SizedBox(height: 12),
                LoadingSkeletonWidget(width: double.infinity, height: 16),
                const SizedBox(height: 8),
                LoadingSkeletonWidget(width: double.infinity, height: 16),
                const SizedBox(height: 8),
                LoadingSkeletonWidget(width: 200, height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApprovalSection() {
    return Column(
      children: [
        // Instruction banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F4FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.primary.withAlpha(60)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: AppTheme.primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Leia a letra acima com atenção. Selecione a voz e ao aprovar, você confirma que está satisfeito e prosseguiremos para a geração da música.',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: const Color(0xFF3730A3),
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Regenerate (outlined) + Approve (filled) row
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _regenerate,
                icon: const CustomIconWidget(
                  iconName: 'refresh',
                  color: AppTheme.primary,
                  size: 18,
                ),
                label: Text(
                  'Gerar Novamente',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.primary, width: 1.5),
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
                onPressed: _approveLyrics,
                icon: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                label: Text(
                  'Aprovar Letra',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(100),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAudioApprovalSection() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(13),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.headphones_rounded,
                    color: AppTheme.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ouça sua música e aprove 🎧',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1C1917),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Ouça a prévia de $kAudioPreviewSeconds segundos. Para o áudio completo e o download, pague ${formatBrl(kAudioDownloadPrice)}. Aprove o áudio para produzir o vídeo.',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: const Color(0xFF6B7280),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              AudioPreviewPlayerWidget(
                audioUrl: _audioUrl,
                audioBytes: _generatedAudioBytes,
                unlocked:
                    _audioUnlocked || ref.watch(adminProvider).isBypassEnabled,
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _downloadFullAudio,
                  icon: Icon(
                    _audioUnlocked
                        ? Icons.download_rounded
                        : Icons.lock_open_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _audioUnlocked
                        ? 'Baixar áudio completo'
                        : 'Áudio completo + download (${formatBrl(kAudioDownloadPrice)})',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (!_audioApproved)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _audioUrl = null;
                            _generatedAudioBytes = null;
                            _audioReviewing = false;
                            _audioApproved = false;
                          });
                          _proceedToAudio();
                        },
                        icon: const Icon(
                          Icons.refresh,
                          color: AppTheme.primary,
                          size: 18,
                        ),
                        label: Text(
                          'Gerar Novamente',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: AppTheme.primary,
                            width: 1.5,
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
                        onPressed: () => setState(() => _audioApproved = true),
                        icon: const Icon(
                          Icons.check_circle_outline_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: Text(
                          'Aprovar Áudio',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(100),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                )
              else
                _buildHeyGenButton(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVoiceGenderSelector() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.record_voice_over_rounded,
                color: AppTheme.primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Voz para Cantar a Música 🎤',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1C1917),
                      ),
                    ),
                    Text(
                      'Escolha o estilo de voz para a Ventura IA compor o áudio cantado',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: const Color(0xFF9CA3AF),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _voiceGender = 'female'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _voiceGender == 'female'
                          ? AppTheme.primary
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _voiceGender == 'female'
                            ? AppTheme.primary
                            : const Color(0xFFE5E7EB),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.female_rounded,
                          color: _voiceGender == 'female'
                              ? Colors.white
                              : const Color(0xFF6B7280),
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Feminina',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _voiceGender == 'female'
                                ? Colors.white
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _voiceGender = 'male'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _voiceGender == 'male'
                          ? AppTheme.primary
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _voiceGender == 'male'
                            ? AppTheme.primary
                            : const Color(0xFFE5E7EB),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.male_rounded,
                          color: _voiceGender == 'male'
                              ? Colors.white
                              : const Color(0xFF6B7280),
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Masculina',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _voiceGender == 'male'
                                ? Colors.white
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _voiceGender = 'cloned'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _voiceGender == 'cloned'
                          ? AppTheme.primary
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _voiceGender == 'cloned'
                            ? AppTheme.primary
                            : const Color(0xFFE5E7EB),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.mic_rounded,
                          color: _voiceGender == 'cloned'
                              ? Colors.white
                              : const Color(0xFF6B7280),
                          size: 18,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Minha Voz',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _voiceGender == 'cloned'
                                ? Colors.white
                                : const Color(0xFF6B7280),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
