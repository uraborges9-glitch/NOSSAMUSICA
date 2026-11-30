import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../providers/chat_notifier.dart';
import '../../services/custom_gpu_service.dart';
import '../../services/content_ethics_filter.dart';
import '../../services/song_tracking_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/terms_of_use_content.dart';
import './widgets/step_indicator_widget.dart';
import './widgets/step_three_widget.dart';

class StorySubmissionScreen extends ConsumerStatefulWidget {
  const StorySubmissionScreen({super.key});

  @override
  ConsumerState<StorySubmissionScreen> createState() =>
      _StorySubmissionScreenState();
}

class _StorySubmissionScreenState extends ConsumerState<StorySubmissionScreen> {
  int _currentStep = 0;
  bool _isGenerating = false;
  String _generationStatus = '';

  // Step 0 — unified free-form story
  final _storyController = TextEditingController();
  final _visualScenarioController = TextEditingController();

  // Step 1 — style & tone
  String _selectedStyle = 'Sertanejo';
  String _selectedTone = 'Romântico';

  // All text/lyrics generation goes through the Ventura IA (OpenAI inside).
  static const _venturaConfig = ChatConfig(
    provider: 'VENTURA',
    model: 'ventura',
    streaming: false,
  );

  final List<String> _musicStyles = [
    'Sertanejo',
    'MPB',
    'Pop',
    'Funk',
    'Rock',
    'Gospel',
    'Pagode',
    'Samba',
    'Forró',
    'Rap',
    'Trap',
    'Eletrônica',
  ];

  final List<String> _tones = [
    'Romântico',
    'Alegre',
    'Nostálgico',
    'Apaixonado',
    'Melancólico',
  ];

  @override
  void dispose() {
    _storyController.dispose();
    _visualScenarioController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0) {
      // Validate story field
      if (_storyController.text.trim().isEmpty) {
        Fluttertoast.showToast(
          msg: 'Conte sua história antes de continuar.',
          backgroundColor: Colors.orange,
        );
        return;
      }
      // Validate visual scenario field (mandatory)
      if (_visualScenarioController.text.trim().isEmpty) {
        Fluttertoast.showToast(
          msg: 'O campo "Cenário Visual" é obrigatório.',
          backgroundColor: Colors.orange,
        );
        return;
      }
      setState(() => _currentStep = 1);
    } else {
      _generateLyrics();
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    } else {
      context.pop();
    }
  }

  String _buildSongTitle() {
    // Extract a short title from the first sentence of the story
    final story = _storyController.text.trim();
    if (story.isEmpty) return 'Minha Música';
    final firstSentence = story.split(RegExp(r'[.!?\n]')).first.trim();
    if (firstSentence.length <= 30) return firstSentence;
    return '${firstSentence.substring(0, 28)}…';
  }

  void _generateLyrics() async {
    // Mandatory fields captured explicitly before calling Ventura IA.
    final storyText = _storyController.text.trim();
    final visualScenario = _visualScenarioController.text.trim();

    if (storyText.isEmpty || visualScenario.isEmpty) {
      final msg = storyText.isEmpty
          ? 'Conte sua história antes de gerar a letra.'
          : 'O campo "Cenário Visual" é obrigatório.';
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.orange);
      if (mounted) setState(() => _currentStep = 0);
      return;
    }

    // Lembrete dos Termos de Uso antes de gerar a letra.
    final termsOk = await confirmGenerationTerms(context);
    if (!termsOk || !mounted) return;

    // Diretriz de ética interna: bloqueia palavrões/conteúdo pornográfico.
    if (ContentEthicsFilter.isBlocked([storyText, visualScenario])) {
      Fluttertoast.showToast(
        msg: ContentEthicsFilter.blockedMessage,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    setState(() {
      _isGenerating = true;
      _generationStatus = 'Ventura IA estruturando narrativa...';
    });

    final songTitle = _buildSongTitle();

    // Fields sent explicitly to Ventura so it knows what is story/scenario.
    final venturaFields = <String, dynamic>{
      'story': storyText,
      'scenario': visualScenario,
      'style': _selectedStyle,
      'tone': _selectedTone,
      'require_story_scenario': true,
    };

    // ── Step 1: Ventura enriches the narrative ─────────────────────
    final narrativeSystemPrompt =
        '''Você é um especialista em narrativa biográfica e direção criativa musical.
Analise a história fornecida e estruture uma narrativa rica.

RETORNE um JSON com exatamente estes campos:
{
  "narrativa_enriquecida": "Narrativa biográfica detalhada e poética em português",
  "elementos_chave": ["elemento1", "elemento2", "elemento3"],
  "tom_emocional": "Tom emocional predominante",
  "momentos_marcantes": ["momento1", "momento2"]
}

IMPORTANTE: Não invente nomes nem detalhes que não estejam na história original.
Retorne APENAS o JSON, sem explicações adicionais.''';

    final narrativeUserMessage =
        '''Analise e estruture esta história para criação musical:

$storyText

Cenário visual: $visualScenario
Estilo: $_selectedStyle | Tom: $_selectedTone''';

    String enrichedNarrative = storyText;

    try {
      await ref
          .read(chatNotifierProvider(_venturaConfig).notifier)
          .sendMessage(
            [
              {'role': 'system', 'content': narrativeSystemPrompt},
              {'role': 'user', 'content': narrativeUserMessage},
            ],
            parameters: {
              'max_tokens': 800,
              'temperature': 0.7,
              ...venturaFields,
            },
          );

      if (!mounted) return;

      final narrativeState = ref.read(chatNotifierProvider(_venturaConfig));
      if (narrativeState.response.isNotEmpty && narrativeState.error == null) {
        enrichedNarrative =
            'NARRATIVA ESTRUTURADA:\n${narrativeState.response}\n\nHISTÓRIA ORIGINAL:\n$storyText';
      } else if (narrativeState.error != null) {
        debugPrint(
          '[Lyrics] Ventura narrative step error: ${narrativeState.error}',
        );
      }
    } catch (e) {
      debugPrint('[Lyrics] Ventura narrative step exception: $e');
      enrichedNarrative = storyText;
    }

    if (!mounted) return;
    setState(
      () => _generationStatus = 'Ventura IA criando a letra da música...',
    );

    // ── Step 2: Generate lyrics through Ventura ───────────────────
    final systemPrompt =
        '''Você é um compositor profissional brasileiro especializado em criar letras de músicas personalizadas.

REGRAS OBRIGATÓRIAS:
1. A letra deve ter: [Verso 1], [Pré-Refrão] (opcional), [Refrão], [Verso 2], [Pré-Refrão] (opcional), [Refrão], [Ponte], [Refrão Final]
2. Use APENAS os nomes e detalhes que o próprio usuário mencionou na história — nunca invente nomes
3. Se o usuário não citou nomes, escreva a letra sem nomes específicos
4. Incorpore detalhes específicos da história (sentimentos, lugares, momentos)
5. O estilo musical e tom devem influenciar o vocabulário e a cadência das rimas
6. Escreva em português brasileiro
7. A letra deve ser poética, emotiva e adequada para ser cantada
8. Retorne APENAS a letra formatada, sem explicações adicionais''';

    final userMessage =
        '''Crie uma letra de música no estilo $_selectedStyle com tom $_selectedTone baseada nesta narrativa:

$enrichedNarrative

Título sugerido: $songTitle''';

    String generatedLyrics = '';
    String? lyricsError;

    // ── Lyrics via Ventura (OpenAI runs inside Ventura) ───────────
    try {
      await ref
          .read(chatNotifierProvider(_venturaConfig).notifier)
          .sendMessage(
            [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userMessage},
            ],
            parameters: {
              'max_tokens': 1200,
              'temperature': 0.8,
              ...venturaFields,
            },
          );

      if (!mounted) return;

      final chatState = ref.read(chatNotifierProvider(_venturaConfig));
      if (chatState.error == null && chatState.response.trim().isNotEmpty) {
        generatedLyrics = chatState.response.trim();
      } else {
        lyricsError =
            chatState.error?.toString() ?? 'Resposta vazia da Ventura';
        debugPrint('[Lyrics] Ventura failed: $lyricsError');
      }
    } catch (e) {
      lyricsError = e.toString();
      debugPrint('[Lyrics] Ventura exception: $e');
    }

    if (!mounted) return;

    if (generatedLyrics.isEmpty) {
      setState(() {
        _isGenerating = false;
        _generationStatus = '';
      });

      // Show both toast and snackbar for maximum visibility on device
      final errorMsg = (lyricsError ?? 'Erro desconhecido').replaceFirst(
        'Exception: ',
        '',
      );
      Fluttertoast.showToast(
        msg: 'Erro ao gerar letra: $errorMsg',
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Falha ao gerar letra: $errorMsg',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'Tentar novamente',
              textColor: Colors.white,
              onPressed: _generateLyrics,
            ),
          ),
        );
      }
      return;
    }

    setState(() {
      _isGenerating = false;
      _generationStatus = '';
    });

    // Histórico de geração: a letra entra no Streaming Nossa Música.
    SongTrackingService.instance.recordLyricsGenerated(
      songTitle: songTitle,
      musicStyle: _selectedStyle,
      lyrics: generatedLyrics,
    );

    if (mounted) {
      context.push(
        '/generated-lyrics-screen',
        extra: {
          'storyText': storyText,
          'musicStyle': _selectedStyle,
          'songTitle': songTitle,
          'generatedLyrics': generatedLyrics,
          'visualScenario': visualScenario,
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // Gradient header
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
                    onTap: _prevStep,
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
                          'Criar Minha Música',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Passo ${_currentStep + 1} de 2',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.white.withAlpha(204),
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
                      color: Colors.white.withAlpha(51),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${((_currentStep + 1) / 2 * 100).round()}%',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Step indicator
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: StepIndicatorWidget(
                currentStep: _currentStep,
                totalSteps: 2,
              ),
            ),

            const SizedBox(height: 20),

            // Step content
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0.05, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(_currentStep),
                  child: _buildCurrentStep(),
                ),
              ),
            ),

            // Bottom action
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: _isGenerating ? null : _nextStep,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  child: _isGenerating
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _generationStatus.isNotEmpty
                                    ? _generationStatus
                                    : 'Gerando com IA...',
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _currentStep < 1 ? 'Próximo →' : 'Gerar Letra ✨',
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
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

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return _StoryAndScenarioStep(
          storyController: _storyController,
          visualScenarioController: _visualScenarioController,
        );
      case 1:
        return StepThreeWidget(
          musicStyles: _musicStyles,
          tones: _tones,
          selectedStyle: _selectedStyle,
          selectedTone: _selectedTone,
          onStyleSelected: (s) => setState(() => _selectedStyle = s),
          onToneSelected: (t) => setState(() => _selectedTone = t),
          visualScenarioController: _visualScenarioController,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

// ── Step 0: Unified story + mandatory visual scenario ──────────────

class _StoryAndScenarioStep extends StatelessWidget {
  final TextEditingController storyController;
  final TextEditingController visualScenarioController;

  const _StoryAndScenarioStep({
    required this.storyController,
    required this.visualScenarioController,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Conte sua história 🎵',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Escreva livremente — sentimentos, memórias, enredo. A IA cria a letra a partir do que você contar.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),

          // Free-form story field
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(13),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.edit_note_rounded,
                          color: AppTheme.primary,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Sua história',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF374151),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: storyController,
                  maxLines: 8,
                  maxLength: 1500,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    color: const Color(0xFF1C1917),
                    height: 1.6,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        'Ex: Era uma tarde de chuva quando nos encontramos pela primeira vez numa livraria em São Paulo. Ele estava lendo o mesmo livro que eu tinha na mão...\n\nConte o que quiser — a IA não vai inventar nomes, só usa o que você escrever.',
                    hintStyle: GoogleFonts.outfit(
                      fontSize: 13,
                      color: const Color(0xFFD1D5DB),
                      height: 1.6,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF9FAFB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.primary,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                    counterStyle: GoogleFonts.outfit(
                      fontSize: 11,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Mandatory visual scenario field
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.primary.withAlpha(80),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.videocam_outlined,
                          color: AppTheme.primary,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Cenário Visual',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF374151),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Obrigatório',
                                  style: GoogleFonts.outfit(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'Orienta o avatar e o videoclipe gerado pela IA',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: const Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: visualScenarioController,
                  maxLines: 4,
                  maxLength: 500,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: const Color(0xFF1C1917),
                    height: 1.5,
                  ),
                  decoration: InputDecoration(
                    hintText:
                        'Descreva o cenário visual do videoclipe...\n\nEx: Palco de show iluminado com luzes roxas, pôr do sol na praia, estúdio futurista com neon azul.',
                    hintStyle: GoogleFonts.outfit(
                      fontSize: 13,
                      color: const Color(0xFFD1D5DB),
                      height: 1.5,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF9FAFB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.primary,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.all(14),
                    counterStyle: GoogleFonts.outfit(
                      fontSize: 11,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withAlpha(12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: AppTheme.primary,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Usado para gerar a imagem do clipe e orientar a animação do seu avatar.',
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
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Client avatar capture (camera / upload)
          const _AvatarCaptureCard(),

          const SizedBox(height: 16),

          // Info tip
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.lightbulb_outline,
                  color: AppTheme.primary,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Dica: Quanto mais detalhes na história, mais personalizada e emocionante será sua letra!',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: const Color(0xFF4C1D95),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Card that lets the client record/take a photo or upload media for the
/// personalized avatar. The result is stored in [AvatarMediaHolder] and sent
/// to the GPU server together with the lyrics.
class _AvatarCaptureCard extends StatefulWidget {
  const _AvatarCaptureCard();

  @override
  State<_AvatarCaptureCard> createState() => _AvatarCaptureCardState();
}

class _AvatarCaptureCardState extends State<_AvatarCaptureCard> {
  Future<void> _openCapture() async {
    await context.push('/voice-avatar-recording-screen');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final media = AvatarMediaHolder.instance.media;
    final hasMedia = media != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasMedia ? const Color(0xFF16A34A) : const Color(0xFFE5E7EB),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              hasMedia
                  ? Icons.check_circle_rounded
                  : Icons.face_retouching_natural,
              color: hasMedia ? const Color(0xFF16A34A) : AppTheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasMedia ? 'Avatar pronto' : 'Seu avatar (opcional)',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF374151),
                  ),
                ),
                Text(
                  hasMedia
                      ? media.fileName
                      : 'Grave um vídeo, tire uma foto ou envie um arquivo',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: const Color(0xFF9CA3AF),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _openCapture,
            child: Text(
              hasMedia ? 'Trocar' : 'Adicionar',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
