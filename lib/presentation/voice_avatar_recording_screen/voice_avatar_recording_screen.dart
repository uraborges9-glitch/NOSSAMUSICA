import 'dart:async';

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../services/audio_upload_service.dart';
import '../../services/custom_gpu_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/gpu_diagnostic_box.dart';

const String kRequiredPhrase = 'Quero cantar a música da minha história.';

class VoiceAvatarRecordingScreen extends StatefulWidget {
  const VoiceAvatarRecordingScreen({super.key});

  @override
  State<VoiceAvatarRecordingScreen> createState() =>
      _VoiceAvatarRecordingScreenState();
}

class _VoiceAvatarRecordingScreenState extends State<VoiceAvatarRecordingScreen>
    with SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraInitialized = false;
  bool _isRecording = false;
  bool _isRecordingComplete = false;
  bool _hasPermissions = false;
  bool _isInitializing = true;
  String? _errorMessage;
  XFile? _recordedVideo;

  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  static const int _maxRecordingSeconds = 30;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isCloningVoice = false;
  String? _clonedVoiceId;
  String? _cloningError;

  // Captured avatar media (photo taken with the camera or uploaded file)
  Uint8List? _photoBytes;
  String? _mediaFileName;
  bool _mediaIsVideo = true;

  // GPU lip-sync state
  bool _isGeneratingHeyGenVideo = false;
  String? _heygenVideoUrl;
  String _heygenStatus = '';

  // GPU /diag check
  bool _isRunningDiag = false;
  String? _diagResult;
  bool _diagOk = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _initializeCamera();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _recordingTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    if (kIsWeb) {
      // Web: request browser permissions
      setState(() {
        _isInitializing = false;
        _hasPermissions = true;
      });
      await _setupCamera();
      return;
    }

    // Mobile: request permissions
    final cameraStatus = await Permission.camera.request();
    final micStatus = await Permission.microphone.request();

    if (!cameraStatus.isGranted || !micStatus.isGranted) {
      setState(() {
        _isInitializing = false;
        _hasPermissions = false;
        _errorMessage =
            'Permissões de câmera e microfone são necessárias para gravar.';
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
          _errorMessage = 'Nenhuma câmera disponível neste dispositivo.';
        });
        return;
      }

      // Prefer front camera for avatar capture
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
          _errorMessage = 'Erro ao inicializar câmera: ${e.toString()}';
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
      setState(() => _errorMessage = 'Erro ao iniciar gravação: $e');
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
    } catch (e) {
      setState(() {
        _isRecording = false;
        _errorMessage = 'Erro ao parar gravação: $e';
      });
    }
  }

  void _resetRecording() {
    setState(() {
      _isRecordingComplete = false;
      _recordedVideo = null;
      _photoBytes = null;
      _mediaFileName = null;
      _recordingSeconds = 0;
    });
  }

  /// Takes a photo of the client's face with the camera.
  Future<void> _takePhoto() async {
    if (_cameraController == null || !_isCameraInitialized || _isRecording) {
      return;
    }
    try {
      final file = await _cameraController!.takePicture();
      final bytes = await file.readAsBytes();
      setState(() {
        _photoBytes = bytes;
        _mediaFileName = file.name.isNotEmpty ? file.name : 'avatar.jpg';
        _mediaIsVideo = false;
        _recordedVideo = null;
        _isRecordingComplete = true;
      });
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Não foi possível tirar a foto. Tente novamente.',
        backgroundColor: Colors.red,
      );
    }
  }

  /// Lets the client upload an existing photo or short video.
  Future<void> _pickMediaFile() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'mp4', 'mov', 'webm'],
        withData: true,
        allowMultiple: false,
      );
      if (picked == null || picked.files.isEmpty) return;
      final file = picked.files.first;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        Fluttertoast.showToast(
          msg: 'Não foi possível ler o arquivo escolhido.',
          backgroundColor: Colors.red,
        );
        return;
      }
      if (bytes.length > AudioUploadService.maxBytes) {
        Fluttertoast.showToast(
          msg: 'Arquivo muito grande. O limite é 50 MB.',
          backgroundColor: Colors.red,
        );
        return;
      }
      final ext = file.name.split('.').last.toLowerCase();
      final isVideo = ['mp4', 'mov', 'webm'].contains(ext);
      setState(() {
        _photoBytes = bytes;
        _mediaFileName = file.name;
        _mediaIsVideo = isVideo;
        _recordedVideo = null;
        _isRecordingComplete = true;
      });
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Falha ao selecionar o arquivo.',
        backgroundColor: Colors.red,
      );
    }
  }

  /// Reads the captured/uploaded media as [AvatarMedia].
  Future<AvatarMedia?> _currentMedia() async {
    if (_recordedVideo != null) {
      final bytes = await _recordedVideo!.readAsBytes();
      final name = _recordedVideo!.name.isNotEmpty
          ? _recordedVideo!.name
          : 'avatar_video.mp4';
      return AvatarMedia(bytes: bytes, fileName: name, isVideo: true);
    }
    if (_photoBytes != null) {
      return AvatarMedia(
        bytes: _photoBytes!,
        fileName: _mediaFileName ?? 'avatar.jpg',
        isVideo: _mediaIsVideo,
      );
    }
    return null;
  }

  /// Saves the avatar media (uploaded to Supabase Storage) and returns it to
  /// the previous screen so it is sent to the GPU server with the lyrics.
  void _confirmRecording() async {
    setState(() {
      _isCloningVoice = true;
      _cloningError = null;
    });

    try {
      final media = await _currentMedia();
      if (media == null) {
        throw Exception('Grave um vídeo, tire uma foto ou envie um arquivo.');
      }
      final uploadedUrl = await CustomGpuService.instance.ensureAvatarUploaded(
        media,
      );
      // Verify that the stored avatar is really reachable (public URL).
      final reachable = await CustomGpuService.instance.isUrlReachable(
        uploadedUrl,
      );
      if (!reachable) {
        media.url = null;
        throw Exception(
          'O avatar foi enviado, mas a URL pública não está acessível. '
          'Tente novamente.',
        );
      }
      AvatarMediaHolder.instance.media = media;

      setState(() {
        _isCloningVoice = false;
        _clonedVoiceId = media.url;
      });

      Fluttertoast.showToast(
        msg: media.isVideo
            ? 'Avatar e voz salvos! Serão usados no seu videoclipe.'
            : 'Avatar salvo! Para clonar a voz, grave um vídeo falando a frase.',
        backgroundColor: media.isVideo ? Colors.green : Colors.orange,
        toastLength: Toast.LENGTH_LONG,
      );

      if (mounted) {
        context.pop({
          'videoPath': _recordedVideo?.path,
          'videoName': media.fileName,
          'avatarUrl': media.url,
        });
      }
    } catch (e) {
      setState(() {
        _isCloningVoice = false;
        _cloningError = e.toString().replaceFirst('Exception: ', '');
      });
      Fluttertoast.showToast(
        msg: 'Não foi possível salvar o avatar: $_cloningError',
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  Future<void> _runGpuDiag() async {
    setState(() {
      _isRunningDiag = true;
      _diagResult = null;
    });
    final r = await CustomGpuService.instance.diagnose();
    if (!mounted) return;
    setState(() {
      _isRunningDiag = false;
      _diagOk = r.reachable && r.allSecretsOk;
      _diagResult = r.summary;
    });
  }

  Future<void> _generateHeyGenFromRecording() async {
    if (!CustomGpuService.isConfigured) {
      Fluttertoast.showToast(
        msg: CustomGpuService.notConfiguredMessage,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    setState(() {
      _isGeneratingHeyGenVideo = true;
      _heygenVideoUrl = null;
      _heygenStatus = 'Etapa 1/2: enviando avatar...';
    });

    PipelineStep currentStep = PipelineStep.audioUpload;

    try {
      final media = await _currentMedia();
      if (media == null) {
        throw PipelineException(
          PipelineStep.audioPick,
          'Grave um vídeo, tire uma foto ou envie um arquivo primeiro.',
        );
      }
      final avatarUrl = await CustomGpuService.instance.ensureAvatarUploaded(
        media,
      );
      AvatarMediaHolder.instance.media = media;
      Fluttertoast.showToast(
        msg: 'Etapa 1/2 concluída: avatar enviado.',
        backgroundColor: Colors.green,
      );

      currentStep = PipelineStep.videoRender;
      if (mounted) {
        setState(() => _heygenStatus = 'Etapa 2/2: gerando vídeo...');
      }
      final job = await CustomGpuService.instance.generateMedia(
        lyrics: kRequiredPhrase,
        title: 'Vídeo Profissional',
        style: 'Avatar',
        avatarUrl: avatarUrl,
        avatarIsVideo: media.isVideo,
        voiceSampleUrl: media.isVideo ? avatarUrl : null,
        generateMusic: false,
        generateVideo: true,
        onStatusUpdate: (status) {
          if (mounted) setState(() => _heygenStatus = status);
        },
      );
      if (job.videoUrl == null) {
        throw PipelineException(
          PipelineStep.videoRender,
          'A Ventura IA concluiu sem entregar o vídeo MP4.',
        );
      }
      final videoUrl = await CustomGpuService.instance.saveFinalMediaToSupabase(
        remoteUrl: job.videoUrl!,
        fileName: 'avatar_video.mp4',
      );

      if (!mounted) return;
      setState(() {
        _isGeneratingHeyGenVideo = false;
        _heygenVideoUrl = videoUrl;
        _heygenStatus = '';
      });

      context.push(
        '/video-preview-screen',
        extra: {
          'videoUrl': videoUrl,
          'songTitle': 'Vídeo Profissional',
          'musicStyle': 'Avatar GPU',
        },
      );
    } catch (e) {
      if (!mounted) return;
      final failedStep = e is PipelineException ? e.step : currentStep;
      final label = PipelineException(failedStep, '').stepLabel;
      final msg =
          'Falha na etapa "$label": ${e.toString().replaceFirst('Exception: ', '')}';
      debugPrint('[VoiceAvatar] ERRO — $msg');
      setState(() {
        _isGeneratingHeyGenVideo = false;
        _heygenStatus = '';
        _cloningError = msg;
      });
      Fluttertoast.showToast(
        msg: 'Falha na etapa "$label". Veja o diagnóstico completo na tela.',
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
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
                  'Gravação de Voz & Avatar 🎤',
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Captura facial (foto ou vídeo) para o avatar',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: Colors.white.withAlpha(204),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }

    if (!_hasPermissions || _errorMessage != null) {
      return _buildPermissionError();
    }

    if (_isRecordingComplete) {
      return _buildRecordingComplete();
    }

    return _buildRecordingView();
  }

  Widget _buildPermissionError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.red.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.no_photography_outlined,
                color: Colors.red,
                size: 40,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Permissões Necessárias',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _errorMessage ??
                  'Permissões de câmera e microfone são necessárias.',
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: Colors.white.withAlpha(180),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _initializeCamera,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              label: Text(
                'Tentar Novamente',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordingView() {
    return Column(
      children: [
        // Camera preview
        Expanded(
          flex: 3,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Camera feed
              if (_isCameraInitialized && _cameraController != null)
                ClipRect(child: CameraPreview(_cameraController!))
              else
                Container(
                  color: const Color(0xFF1A1A2E),
                  child: const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  ),
                ),

              // Recording indicator
              if (_isRecording)
                Positioned(
                  top: 16,
                  left: 16,
                  child: AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) => Transform.scale(
                      scale: _pulseAnimation.value,
                      child: child,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.fiber_manual_record,
                            color: Colors.white,
                            size: 10,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'REC ${_formatTime(_recordingSeconds)}',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Progress bar at bottom of camera
              if (_isRecording)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    value: _recordingSeconds / _maxRecordingSeconds,
                    backgroundColor: Colors.white.withAlpha(40),
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.red),
                    minHeight: 4,
                  ),
                ),
            ],
          ),
        ),

        // Instructions & controls
        Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFF0A0A0F),
          child: Column(
            children: [
              // Required phrase
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(20),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.primary.withAlpha(80)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.record_voice_over_rounded,
                          color: AppTheme.primary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Diga em voz alta:',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '"$kRequiredPhrase"',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.4,
                        fontStyle: FontStyle.italic,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Info chips
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildInfoChip(Icons.face_retouching_natural, 'Avatar IA'),
                  const SizedBox(width: 8),
                  _buildInfoChip(Icons.graphic_eq_rounded, 'Lip-Sync'),
                  const SizedBox(width: 8),
                  _buildInfoChip(Icons.timer_outlined, 'Máx 30s'),
                ],
              ),

              const SizedBox(height: 16),

              // Record button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSideAction(
                    Icons.photo_camera_rounded,
                    'Tirar foto',
                    _takePhoto,
                  ),
                  GestureDetector(
                    onTap: _isRecording ? _stopRecording : _startRecording,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: _isRecording ? 72 : 80,
                      height: _isRecording ? 72 : 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isRecording ? Colors.red : Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color:
                                (_isRecording ? Colors.red : AppTheme.primary)
                                    .withAlpha(80),
                            blurRadius: 20,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isRecording
                            ? Icons.stop_rounded
                            : Icons.fiber_manual_record,
                        color: _isRecording ? Colors.white : Colors.red,
                        size: _isRecording ? 36 : 44,
                      ),
                    ),
                  ),
                  _buildSideAction(
                    Icons.upload_file_rounded,
                    'Enviar arquivo',
                    _pickMediaFile,
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Text(
                _isRecording
                    ? 'Toque para parar a gravação'
                    : 'Toque para iniciar a gravação',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: Colors.white.withAlpha(153),
                ),
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRecordingComplete() {
    if (_isCloningVoice) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Processando seu avatar...',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Estamos enviando sua mídia\npara o servidor. Aguarde...',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: Colors.white.withAlpha(180),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF16A34A), Color(0xFF4ADE80)],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF16A34A).withAlpha(80),
                  blurRadius: 24,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 52,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Gravação Concluída! ✅',
            style: GoogleFonts.outfit(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _recordedVideo != null
                ? 'Duração: ${_formatTime(_recordingSeconds)}'
                : 'Arquivo: ${_mediaFileName ?? 'avatar'}',
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: Colors.white.withAlpha(180),
            ),
          ),
          const SizedBox(height: 20),

          // What was captured
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A2E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.primary.withAlpha(40)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'O que será processado:',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                _buildCaptureItem(
                  Icons.face_retouching_natural,
                  'Amostra Facial',
                  'Para geração do avatar personalizado',
                  const Color(0xFF9F67F5),
                ),
                const SizedBox(height: 8),
                _buildCaptureItem(
                  Icons.graphic_eq_rounded,
                  'Servidor GPU próprio',
                  'Animação do seu avatar com lip-sync',
                  AppTheme.primary,
                ),
                const SizedBox(height: 8),
                _buildCaptureItem(
                  Icons.record_voice_over_rounded,
                  'Frase de Teste',
                  '"$kRequiredPhrase"',
                  const Color(0xFF16A34A),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isRunningDiag ? null : _runGpuDiag,
            icon: _isRunningDiag
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.health_and_safety_outlined, size: 18),
            label: Text(
              _isRunningDiag ? 'Testando...' : 'Testar conexão GPU (/diag)',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withAlpha(80)),
            ),
          ),
          if (_diagResult != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_diagOk ? Colors.green : AppTheme.error).withAlpha(30),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(
                  color: (_diagOk ? Colors.green : AppTheme.error).withAlpha(
                    90,
                  ),
                ),
              ),
              child: SelectableText(
                _diagResult!,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ],

          if (_cloningError != null) ...[
            const SizedBox(height: 12),
            GpuDiagnosticBox(
              text: _cloningError!,
              textColor: Colors.white.withAlpha(220),
              backgroundColor: AppTheme.error.withAlpha(20),
              borderColor: AppTheme.error.withAlpha(60),
            ),
          ],

          const SizedBox(height: 20),

          // HeyGen lip-sync section (professional area)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.primary.withAlpha(30),
                  const Color(0xFF9F67F5).withAlpha(30),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.primary.withAlpha(60)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.videocam_outlined,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Videoclipe com Avatar (GPU)',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Gere um vídeo com lip-sync usando a sua própria foto ou vídeo.',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.white.withAlpha(180),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                if (_isGeneratingHeyGenVideo)
                  Row(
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
                          _heygenStatus.isNotEmpty
                              ? _heygenStatus
                              : 'Gerando vídeo...',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: Colors.white.withAlpha(200),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                else if (_heygenVideoUrl != null)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push(
                        '/video-preview-screen',
                        extra: {
                          'videoUrl': _heygenVideoUrl,
                          'songTitle': 'Vídeo Profissional',
                          'musicStyle': 'Avatar GPU',
                        },
                      ),
                      icon: const Icon(Icons.play_circle_outline, size: 18),
                      label: Text(
                        'Ver Videoclipe',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _generateHeyGenFromRecording,
                      icon: const Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: AppTheme.primary,
                      ),
                      label: Text(
                        'Gerar Lip-Sync (GPU)',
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
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _resetRecording,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    'Regravar',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withAlpha(80)),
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
                  onPressed: _confirmRecording,
                  icon: const Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: Colors.white,
                  ),
                  label: Text(
                    'Salvar Avatar & Enviar',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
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
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withAlpha(180), size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: Colors.white.withAlpha(180),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaptureItem(
    IconData icon,
    String title,
    String subtitle,
    Color color,
  ) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withAlpha(30),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  color: Colors.white.withAlpha(153),
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ],
          ),
        ),
        Icon(Icons.check_circle_rounded, color: color, size: 18),
      ],
    );
  }

  Widget _buildSideAction(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: _isRecording ? null : onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(25),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withAlpha(60)),
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: Colors.white.withAlpha(180),
            ),
          ),
        ],
      ),
    );
  }
}
