import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../services/custom_gpu_service.dart';
import './widgets/ad_narration_widget.dart';
import './widgets/media_upload_fields_widget.dart';

/// Mídia Marketing screen (Propagandista) — three tabs:
///   1. Gravação (camera recording)
///   2. Avatar (avatar video generated on the self-hosted GPU server)
///   3. Voz (voice sample sent to the GPU server)
class MidiaMarketingScreen extends StatefulWidget {
  const MidiaMarketingScreen({super.key});

  @override
  State<MidiaMarketingScreen> createState() => _MidiaMarketingScreenState();
}

class _MidiaMarketingScreenState extends State<MidiaMarketingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Camera state ──────────────────────────────────────────────────
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  bool _isRecording = false;
  bool _isRecordingComplete = false;
  bool _hasPermissions = false;
  bool _isInitializing = true;
  String? _cameraError;
  XFile? _recordedVideo;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  static const int _maxRecordingSeconds = 60;

  // ── Avatar state ──────────────────────────────────────────────────
  bool _isGeneratingAvatar = false;
  String? _avatarVideoUrl;
  String _avatarStatus = '';
  String? _avatarError;
  String _selectedAvatarId = 'Daisy-inskirt-20220818';

  // Propagandista batch marker (batches of 10 media items)
  int _batchIndex = 1;
  int _batchItems = 0;

  final List<Map<String, String>> _avatarPresets = [
    {'id': 'Daisy-inskirt-20220818', 'label': 'Daisy', 'emoji': '👩'},
    {'id': 'josh_lite3_20230714', 'label': 'Josh', 'emoji': '👨'},
    {'id': 'Anna_public_3_20240108', 'label': 'Anna', 'emoji': '👩‍🦰'},
    {'id': 'Tyler-incasualsuit-20220721', 'label': 'Tyler', 'emoji': '🧑‍💼'},
  ];

  // ── Voice cloning state ───────────────────────────────────────────
  bool _isCloningVoice = false;
  String? _clonedVoiceId;
  String? _cloningError;
  String _voiceStatus = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _initializeCamera();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _recordingTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  // ── Camera setup ──────────────────────────────────────────────────

  Future<void> _initializeCamera() async {
    if (kIsWeb) {
      setState(() {
        _isInitializing = false;
        _hasPermissions = true;
      });
      await _setupCamera();
      return;
    }

    final cameraStatus = await Permission.camera.request();
    final micStatus = await Permission.microphone.request();

    if (!cameraStatus.isGranted || !micStatus.isGranted) {
      setState(() {
        _isInitializing = false;
        _hasPermissions = false;
        _cameraError = 'Permissões de câmera e microfone são necessárias.';
      });
      return;
    }

    setState(() => _hasPermissions = true);
    await _setupCamera();
  }

  Future<void> _setupCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _cameraError = 'Nenhuma câmera disponível neste dispositivo.';
        });
        return;
      }

      final camera = _cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );

      _cameraController = CameraController(
        camera,
        kIsWeb ? ResolutionPreset.medium : ResolutionPreset.high,
        enableAudio: true,
      );

      await _cameraController!.initialize();

      if (!kIsWeb) {
        try {
          await _cameraController!.setFocusMode(FocusMode.auto);
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _isInitializing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _cameraError = 'Erro ao inicializar câmera: $e';
        });
      }
    }
  }

  Future<void> _startRecording() async {
    if (_cameraController == null || !_isCameraInitialized) return;
    try {
      await _cameraController!.startVideoRecording();
      setState(() {
        _isRecording = true;
        _recordingSeconds = 0;
      });
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _recordingSeconds++);
        if (_recordingSeconds >= _maxRecordingSeconds) {
          _stopRecording();
        }
      });
    } catch (e) {
      setState(() => _cameraError = 'Erro ao iniciar gravação: $e');
    }
  }

  Future<void> _stopRecording() async {
    if (_cameraController == null || !_isRecording) return;
    _recordingTimer?.cancel();
    try {
      final file = await _cameraController!.stopVideoRecording();
      setState(() {
        _isRecording = false;
        _isRecordingComplete = true;
        _recordedVideo = file;
      });
      Fluttertoast.showToast(
        msg: 'Gravação concluída! Acesse as abas Avatar ou Voz.',
        backgroundColor: AppTheme.primary,
        textColor: Colors.white,
        toastLength: Toast.LENGTH_LONG,
      );
    } catch (e) {
      setState(() {
        _isRecording = false;
        _cameraError = 'Erro ao parar gravação: $e';
      });
    }
  }

  void _resetRecording() {
    setState(() {
      _isRecordingComplete = false;
      _recordedVideo = null;
      _recordingSeconds = 0;
      _cameraError = null;
    });
  }

  // ── Avatar generation ─────────────────────────────────────────────

  Future<void> _generateAvatarVideo() async {
    if (_recordedVideo == null) {
      Fluttertoast.showToast(
        msg: 'Grave um vídeo primeiro na aba Gravação.',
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

    // Batch rule: at most 10 items per batch; the 11th starts a new batch.
    if (_batchItems >= CustomGpuService.batchSize) {
      _batchIndex++;
      _batchItems = 0;
    }
    _batchItems++;

    setState(() {
      _isGeneratingAvatar = true;
      _avatarVideoUrl = null;
      _avatarError = null;
      _avatarStatus = 'Lendo vídeo gravado...';
    });

    try {
      final bytes = await _recordedVideo!.readAsBytes();
      final fileName = _recordedVideo!.name.isNotEmpty
          ? _recordedVideo!.name
          : 'recording.mp4';

      final media = AvatarMedia(
        bytes: Uint8List.fromList(bytes),
        fileName: fileName,
        isVideo: true,
      );
      AvatarMediaHolder.instance.media = media;

      if (mounted) setState(() => _avatarStatus = 'Enviando avatar...');
      final avatarUrl = await CustomGpuService.instance.ensureAvatarUploaded(
        media,
      );

      final job = await CustomGpuService.instance.generateMedia(
        lyrics: '',
        title: 'Vídeo Marketing',
        style: 'Marketing',
        avatarUrl: avatarUrl,
        avatarIsVideo: true,
        generateMusic: false,
        generateVideo: true,
        batchIndex: _batchIndex,
        batchTotal: _batchIndex,
        batchItems: _batchItems,
        onStatusUpdate: (status) {
          if (mounted) setState(() => _avatarStatus = status);
        },
      );
      if (job.videoUrl == null) {
        throw Exception('A Ventura IA concluiu sem entregar o vídeo MP4.');
      }

      if (mounted) setState(() => _avatarStatus = 'Salvando vídeo...');
      final videoUrl = await CustomGpuService.instance.saveFinalMediaToSupabase(
        remoteUrl: job.videoUrl!,
        fileName: 'marketing_video.mp4',
      );

      if (!mounted) return;
      setState(() {
        _isGeneratingAvatar = false;
        _avatarVideoUrl = videoUrl;
        _avatarStatus = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGeneratingAvatar = false;
        _avatarError = e.toString().replaceFirst('Exception: ', '');
        _avatarStatus = '';
      });
    }
  }

  // ── Voice sample (sent to the GPU server) ─────────────────────────

  Future<void> _cloneVoice() async {
    if (_recordedVideo == null) {
      Fluttertoast.showToast(
        msg: 'Grave um vídeo primeiro na aba Gravação.',
        backgroundColor: Colors.orange,
      );
      return;
    }

    setState(() {
      _isCloningVoice = true;
      _clonedVoiceId = null;
      _cloningError = null;
      _voiceStatus = 'Lendo áudio do vídeo gravado...';
    });

    try {
      final bytes = await _recordedVideo!.readAsBytes();
      final fileName = _recordedVideo!.name.isNotEmpty
          ? _recordedVideo!.name
          : 'voice_sample.mp4';

      setState(() => _voiceStatus = 'Enviando amostra de voz...');

      final media = AvatarMedia(
        bytes: Uint8List.fromList(bytes),
        fileName: fileName,
        isVideo: true,
      );
      AvatarMediaHolder.instance.media = media;
      final url = await CustomGpuService.instance.ensureAvatarUploaded(media);

      if (!mounted) return;
      setState(() {
        _isCloningVoice = false;
        _clonedVoiceId = url;
        _voiceStatus = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCloningVoice = false;
        _cloningError = e.toString().replaceFirst('Exception: ', '');
        _voiceStatus = '';
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildRecordingTab(),
                  _buildAvatarTab(),
                  _buildVoiceTab(),
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: const AdNarrationWidget(),
                  ),
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: const MediaUploadFieldsWidget(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7C3AED), Color(0xFFDB2777)],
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
                  'Mídia Marketing 🎬',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Câmera · Avatar · Clonagem de Voz',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.white.withAlpha(204),
                  ),
                ),
              ],
            ),
          ),
          if (_isRecordingComplete)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.withAlpha(51),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withAlpha(128)),
              ),
              child: Text(
                '● Gravado',
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: Colors.greenAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: AppTheme.primary,
        unselectedLabelColor: const Color(0xFF9CA3AF),
        indicatorColor: AppTheme.primary,
        indicatorWeight: 2.5,
        labelStyle: GoogleFonts.outfit(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.outfit(
          fontSize: 13,
          fontWeight: FontWeight.w400,
        ),
        tabs: const [
          Tab(text: 'Gravação'),
          Tab(text: 'Avatar'),
          Tab(text: 'Voz'),
          Tab(text: 'Narração'),
          Tab(text: 'Uploads'),
        ],
      ),
    );
  }

  // ── Tab 1: Recording ──────────────────────────────────────────────

  Widget _buildRecordingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Grave seu vídeo de apresentação',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'O áudio será usado para gerar seu avatar e clonar sua voz.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 16),
          _buildCameraPreview(),
          const SizedBox(height: 16),
          _buildRecordingControls(),
          if (_isRecordingComplete) ...[
            const SizedBox(height: 12),
            _buildRecordingDoneCard(),
          ],
        ],
      ),
    );
  }

  Widget _buildCameraPreview() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: Container(
          color: const Color(0xFF1C1917),
          child: _buildCameraContent(),
        ),
      ),
    );
  }

  Widget _buildCameraContent() {
    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_cameraError != null && !_isRecordingComplete) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off, color: Colors.white54, size: 48),
              const SizedBox(height: 12),
              Text(
                _cameraError!,
                style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_isRecordingComplete) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.greenAccent, size: 64),
            const SizedBox(height: 12),
            Text(
              'Vídeo gravado!',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${_recordingSeconds}s capturados',
              style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (!_isCameraInitialized || _cameraController == null) {
      return const Center(
        child: Text(
          'Câmera não disponível',
          style: TextStyle(color: Colors.white54),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(_cameraController!),
        if (_isRecording)
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.circle, color: Colors.white, size: 8),
                  const SizedBox(width: 4),
                  Text(
                    '${_recordingSeconds}s',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRecordingControls() {
    if (_isRecordingComplete) return const SizedBox.shrink();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (!_isRecording)
          ElevatedButton.icon(
            onPressed: _isCameraInitialized ? _startRecording : null,
            icon: const Icon(Icons.fiber_manual_record, color: Colors.white),
            label: Text(
              'Iniciar Gravação',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        else
          ElevatedButton.icon(
            onPressed: _stopRecording,
            icon: const Icon(Icons.stop, color: Colors.white),
            label: Text(
              'Parar (${_maxRecordingSeconds - _recordingSeconds}s)',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF374151),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRecordingDoneCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withAlpha(77)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: Colors.green, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gravação pronta!',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.green,
                  ),
                ),
                Text(
                  'Acesse as abas Avatar ou Voz para continuar.',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _resetRecording,
            child: Text(
              'Regravar',
              style: GoogleFonts.outfit(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Tab 2: Avatar ─────────────────────────────────────────────────

  Widget _buildAvatarTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Gerar Avatar em Vídeo',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Escolha um avatar e gere um vídeo com sua voz gravada.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 16),
          _buildAvatarSelector(),
          const SizedBox(height: 16),
          if (!_isRecordingComplete)
            _buildWarningCard(
              'Grave um vídeo primeiro na aba Gravação.',
              Icons.videocam_off,
            ),
          if (_isGeneratingAvatar) _buildStatusCard(_avatarStatus),
          if (_avatarError != null) _buildErrorCard(_avatarError!),
          if (_avatarVideoUrl != null) _buildAvatarResultCard(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (_isRecordingComplete && !_isGeneratingAvatar)
                  ? _generateAvatarVideo
                  : null,
              icon: _isGeneratingAvatar
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.smart_toy, color: Colors.white),
              label: Text(
                _isGeneratingAvatar
                    ? 'Gerando Avatar...'
                    : 'Gerar Avatar (Servidor GPU)',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Escolha o Avatar',
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF374151),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: _avatarPresets.map((avatar) {
            final isSelected = _selectedAvatarId == avatar['id'];
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedAvatarId = avatar['id']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primaryContainer
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primary
                          : const Color(0xFFE5E7EB),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        avatar['emoji']!,
                        style: const TextStyle(fontSize: 22),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        avatar['label']!,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: isSelected
                              ? AppTheme.primary
                              : const Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildAvatarResultCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withAlpha(77)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Text(
                'Avatar gerado com sucesso!',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => context.push(
              '/video-preview-screen',
              extra: {
                'videoUrl': _avatarVideoUrl,
                'songTitle': 'Vídeo Marketing',
                'musicStyle': 'Avatar GPU',
              },
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_circle, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'Assistir Vídeo',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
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

  // ── Tab 3: Voice Cloning ──────────────────────────────────────────

  Widget _buildVoiceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          Text(
            'Clonar Sua Voz',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Crie uma voz personalizada a partir do áudio gravado para usar em apresentações de marketing.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          _buildVoiceCloningInfo(),
          const SizedBox(height: 16),
          if (!_isRecordingComplete)
            _buildWarningCard(
              'Grave um vídeo primeiro na aba Gravação.',
              Icons.mic_off,
            ),
          if (_isCloningVoice) _buildStatusCard(_voiceStatus),
          if (_cloningError != null) _buildErrorCard(_cloningError!),
          if (_clonedVoiceId != null) _buildVoiceResultCard(),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (_isRecordingComplete && !_isCloningVoice)
                  ? _cloneVoice
                  : null,
              icon: _isCloningVoice
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.record_voice_over, color: Colors.white),
              label: Text(
                _isCloningVoice
                    ? 'Salvando amostra...'
                    : 'Salvar Amostra de Voz',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDB2777),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceCloningInfo() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F3FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primary.withAlpha(51)),
      ),
      child: Column(
        children: [
          _buildInfoRow(
            Icons.mic,
            'Amostra de voz',
            'Extraída do vídeo gravado na aba Gravação',
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            Icons.auto_awesome,
            'Tecnologia',
            'Servidor GPU próprio (open-source)',
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            Icons.check_circle_outline,
            'Resultado',
            'Sua amostra de voz foi salva e será usada pelo servidor GPU em suas músicas e apresentações',
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primary, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF374151),
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVoiceResultCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withAlpha(77)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Text(
                'Amostra de voz salva com sucesso!',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Arquivo: $_clonedVoiceId',
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: const Color(0xFF6B7280),
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            'Sua amostra de voz foi salva e será usada pelo servidor GPU em músicas e apresentações.',
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: const Color(0xFF374151),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ── Shared helpers ────────────────────────────────────────────────

  Widget _buildWarningCard(String message, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withAlpha(77)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: Colors.orange.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(String status) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.primary.withAlpha(51)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              color: AppTheme.primary,
              strokeWidth: 2,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              status.isNotEmpty ? status : 'Processando...',
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: AppTheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withAlpha(77)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: Colors.red.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
