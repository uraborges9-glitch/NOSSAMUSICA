import 'dart:async';
import 'dart:io' if (dart.library.html) 'dart:io';

import 'package:camera/camera.dart' show XFile;
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../services/custom_gpu_service.dart';
import '../../services/filme_historia_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import './widgets/family_photo_grid_widget.dart';

class FilmeHistoriaScreen extends StatefulWidget {
  const FilmeHistoriaScreen({super.key});

  @override
  State<FilmeHistoriaScreen> createState() => _FilmeHistoriaScreenState();
}

class _FilmeHistoriaScreenState extends State<FilmeHistoriaScreen> {
  final _titleCtrl = TextEditingController();
  final _storyCtrl = TextEditingController();
  final _eraCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _scriptCtrl = TextEditingController();

  final List<FamilyPhoto> _photos = [];
  String _selectedRole = FilmeHistoriaService.roles.first;

  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  Uint8List? _recordedBytes;
  String? _recordedName;

  bool _isBusy = false;
  String _status = '';
  String? _error;
  String? _videoUrl;

  bool _scriptReady = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _storyCtrl.dispose();
    _eraCtrl.dispose();
    _locationCtrl.dispose();
    _scriptCtrl.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
        withData: true,
        allowMultiple: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      setState(() {
        for (final f in picked.files) {
          if (f.bytes == null) continue;
          _photos.add(
            FamilyPhoto(bytes: f.bytes!, fileName: f.name, role: _selectedRole),
          );
        }
      });
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Não foi possível selecionar as fotos.',
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _toggleRecording() async {
    try {
      if (_isRecording) {
        final path = await _recorder.stop();
        if (path == null || path.isEmpty) {
          setState(() => _isRecording = false);
          return;
        }
        Uint8List bytes;
        if (kIsWeb) {
          final res = await Dio().get<List<int>>(
            path,
            options: Options(responseType: ResponseType.bytes),
          );
          bytes = Uint8List.fromList(res.data ?? <int>[]);
        } else {
          bytes = await XFile(path).readAsBytes();
        }
        if (bytes.isEmpty) {
          setState(() => _isRecording = false);
          return;
        }
        setState(() {
          _isRecording = false;
          _recordedBytes = bytes;
          _recordedName =
              'historia_${DateTime.now().millisecondsSinceEpoch}.${kIsWeb ? 'wav' : 'm4a'}';
        });
        return;
      }

      if (!kIsWeb) {
        final mic = await Permission.microphone.request();
        if (!mic.isGranted) {
          Fluttertoast.showToast(
            msg: 'Permita o microfone para gravar sua história.',
            backgroundColor: Colors.red,
          );
          return;
        }
      }
      if (!await _recorder.hasPermission()) return;

      if (kIsWeb) {
        await _recorder.start(
          const RecordConfig(encoder: AudioEncoder.wav),
          path: 'historia.wav',
        );
      } else {
        final dir = Directory.systemTemp.path;
        await _recorder.start(
          const RecordConfig(),
          path: '$dir/historia_${DateTime.now().millisecondsSinceEpoch}.m4a',
        );
      }
      setState(() => _isRecording = true);
    } catch (e) {
      setState(() => _isRecording = false);
      Fluttertoast.showToast(
        msg: 'Não foi possível gravar o áudio.',
        backgroundColor: Colors.red,
      );
    }
  }

  List<String> get _roleLabels =>
      _photos.map((p) => p.role).toSet().toList(growable: false);

  Future<void> _buildScript() async {
    if (_storyCtrl.text.trim().isEmpty) {
      Fluttertoast.showToast(
        msg: 'Conte a sua história primeiro.',
        backgroundColor: Colors.red,
      );
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
      _status = 'Estruturando o roteiro documental...';
    });
    try {
      final script = await FilmeHistoriaService.instance.buildDocumentaryScript(
        story: _storyCtrl.text,
        era: _eraCtrl.text,
        location: _locationCtrl.text,
        roleLabels: _roleLabels,
      );
      if (!mounted) return;
      setState(() {
        _scriptCtrl.text = script;
        _scriptReady = true;
        _isBusy = false;
        _status = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error = _friendly(e);
      });
      Fluttertoast.showToast(msg: _friendly(e), backgroundColor: Colors.red);
    }
  }

  Future<void> _generateFilm() async {
    if (_scriptCtrl.text.trim().isEmpty) {
      await _buildScript();
      if (!_scriptReady) return;
    }
    if (_photos.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Envie ao menos uma foto da família.',
        backgroundColor: Colors.red,
      );
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
      _videoUrl = null;
      _status = 'Preparando envio...';
    });
    try {
      String? storyAudioUrl;
      if (_recordedBytes != null && _recordedName != null) {
        setState(() => _status = 'Enviando gravação da história...');
        storyAudioUrl = await CustomGpuService.instance.uploadFamilyPhoto(
          bytes: _recordedBytes!,
          fileName: _recordedName!,
        );
      }
      final result = await FilmeHistoriaService.instance.generateFilm(
        title: _titleCtrl.text.trim().isEmpty
            ? 'Filme da Sua História'
            : _titleCtrl.text.trim(),
        script: _scriptCtrl.text.trim(),
        era: _eraCtrl.text.trim(),
        location: _locationCtrl.text.trim(),
        photos: _photos,
        storyAudioUrl: storyAudioUrl,
        onStatus: (s) {
          if (mounted) setState(() => _status = s);
        },
      );
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _status = '';
        _videoUrl = result.videoUrl;
      });
      Fluttertoast.showToast(
        msg: 'Seu filme está pronto!',
        backgroundColor: AppTheme.primary,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = _friendly(e);
      setState(() {
        _isBusy = false;
        _error = msg;
      });
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.red);
    }
  }

  String _friendly(Object e) {
    if (e is PipelineException) return '${e.stepLabel}: ${e.message}';
    return e.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1F2937)),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home-screen'),
        ),
        title: Text(
          'Filme da Sua História',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F2937),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            _sectionTitle('1. Conte a história da sua vida ou família'),
            _field(_titleCtrl, 'Título do filme (opcional)', maxLines: 1),
            const SizedBox(height: 12),
            _field(
              _storyCtrl,
              'Escreva aqui a sua história, as pessoas, os lugares e os momentos marcantes...',
              maxLines: 8,
            ),
            const SizedBox(height: 12),
            _recordCard(),
            const SizedBox(height: 24),
            _sectionTitle('2. Época e localização'),
            Row(
              children: [
                Expanded(
                  child: _field(_eraCtrl, 'Época (ex: Anos 60)', maxLines: 1),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    _locationCtrl,
                    'Local (ex: Cuiabá - MT)',
                    maxLines: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _sectionTitle('3. Fotos da família'),
            FamilyPhotoGridWidget(
              photos: _photos,
              roles: FilmeHistoriaService.roles,
              selectedRole: _selectedRole,
              onRoleSelected: (r) => setState(() => _selectedRole = r),
              onAdd: _isBusy ? null : _pickPhotos,
              onRemove: (i) => setState(() => _photos.removeAt(i)),
              onChangeRole: (i, r) => setState(() => _photos[i].role = r),
            ),
            const SizedBox(height: 24),
            _sectionTitle('4. Roteiro documental'),
            if (_scriptReady)
              _field(_scriptCtrl, 'Roteiro', maxLines: 14)
            else
              Text(
                'A IA vai organizar sua história em cenas, com marcações de época como "Cuiabá, MT - Anos 1960".',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: const Color(0xFF6B7280),
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isBusy ? null : _buildScript,
              icon: const Icon(Icons.auto_awesome),
              label: Text(
                _scriptReady ? 'Refazer roteiro' : 'Gerar roteiro com IA',
                style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primary,
                minimumSize: const Size.fromHeight(48),
                side: BorderSide(color: AppTheme.primary),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isBusy ? null : _generateFilm,
              icon: const Icon(Icons.movie_creation_outlined),
              label: Text(
                'Gerar meu filme',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            if (_isBusy) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                _status,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
            if (_videoUrl != null) ...[
              const SizedBox(height: 24),
              _resultCard(_videoUrl!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: GoogleFonts.outfit(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF1F2937),
      ),
    ),
  );

  Widget _field(TextEditingController c, String hint, {int maxLines = 1}) {
    return TextField(
      controller: c,
      maxLines: maxLines,
      enabled: !_isBusy,
      style: GoogleFonts.outfit(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.outfit(
          fontSize: 13,
          color: const Color(0xFF9CA3AF),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppTheme.primary),
        ),
      ),
    );
  }

  Widget _recordCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _isRecording
                  ? const Color(0xFFFEE2E2)
                  : AppTheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              onPressed: _isBusy ? null : _toggleRecording,
              icon: Icon(
                _isRecording ? Icons.stop : Icons.mic,
                color: _isRecording ? Colors.red : AppTheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _isRecording
                  ? 'Gravando... toque para parar'
                  : (_recordedBytes != null
                        ? 'Gravação anexada à sua história'
                        : 'Ou grave a sua história por voz'),
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFF374151),
              ),
            ),
          ),
          if (_recordedBytes != null && !_isRecording)
            IconButton(
              onPressed: () => setState(() {
                _recordedBytes = null;
                _recordedName = null;
              }),
              icon: const CustomIconWidget(
                iconName: 'delete_outline',
                color: Color(0xFF9CA3AF),
                size: 20,
              ),
            ),
        ],
      ),
    );
  }

  Widget _resultCard(String url) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: AppTheme.primary),
              const SizedBox(width: 8),
              Text(
                'Seu filme está pronto',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            url,
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => context.push(
              '/video-preview-screen',
              extra: {
                'videoUrl': url,
                'songTitle': _titleCtrl.text.trim().isEmpty
                    ? 'Filme da Sua História'
                    : _titleCtrl.text.trim(),
              },
            ),
            icon: const Icon(Icons.play_arrow),
            label: Text(
              'Assistir e baixar',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
