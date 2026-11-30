import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';

import '../providers/plan_notifier.dart';
import '../services/custom_gpu_service.dart';
import '../services/ventura_service.dart';
import '../theme/app_theme.dart';

/// Resultado da escolha feita em "Produzir Vídeo".
class VideoProductionChoice {
  final String scenario;
  final String? avatarId;
  final bool usesOwnPhoto;

  const VideoProductionChoice({
    required this.scenario,
    this.avatarId,
    this.usesOwnPhoto = false,
  });
}

/// Tela "Produzir Vídeo": descrição do cenário + avatar (foto própria ou
/// lista de avatares fornecida pela Ventura IA). Retorna a escolha ao fechar.
class VideoProductionDialog extends StatefulWidget {
  final String initialScenario;
  final bool alreadyPaid;

  const VideoProductionDialog({
    super.key,
    this.initialScenario = '',
    this.alreadyPaid = false,
  });

  @override
  State<VideoProductionDialog> createState() => _VideoProductionDialogState();
}

class _VideoProductionDialogState extends State<VideoProductionDialog> {
  late final TextEditingController _scenarioCtrl;
  List<VenturaAvatar> _avatars = const [];
  bool _loadingAvatars = true;
  String? _avatarsError;
  String? _selectedAvatarId;
  String? _ownPhotoName;

  @override
  void initState() {
    super.initState();
    _scenarioCtrl = TextEditingController(text: widget.initialScenario);
    _ownPhotoName = AvatarMediaHolder.instance.media?.fileName;
    _loadAvatars();
  }

  @override
  void dispose() {
    _scenarioCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAvatars() async {
    if (!VenturaService.isConfigured) {
      setState(() {
        _loadingAvatars = false;
        _avatarsError = 'Lista de avatares indisponível no momento.';
      });
      return;
    }
    try {
      final list = await VenturaService.instance.fetchAvatars();
      if (!mounted) return;
      setState(() {
        _avatars = list;
        _loadingAvatars = false;
        if (list.isEmpty) {
          _avatarsError = 'A Ventura IA ainda não liberou avatares.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAvatars = false;
        _avatarsError = 'Não foi possível carregar os avatares da Ventura IA.';
      });
    }
  }

  Future<void> _pickOwnPhoto() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
        allowMultiple: false,
      );
      if (picked == null || picked.files.isEmpty) return;
      final f = picked.files.first;
      if (f.bytes == null) {
        Fluttertoast.showToast(
          msg: 'Não foi possível ler a foto.',
          backgroundColor: Colors.red,
        );
        return;
      }
      AvatarMediaHolder.instance.media = AvatarMedia(
        bytes: f.bytes!,
        fileName: f.name,
        isVideo: false,
      );
      setState(() {
        _ownPhotoName = f.name;
        _selectedAvatarId = null;
      });
    } catch (_) {
      Fluttertoast.showToast(
        msg: 'Não foi possível escolher a foto.',
        backgroundColor: Colors.red,
      );
    }
  }

  void _confirm() {
    final scenario = _scenarioCtrl.text.trim();
    if (scenario.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Descreva o cenário do vídeo.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    final usesOwn = _selectedAvatarId == null && _ownPhotoName != null;
    if (_selectedAvatarId == null && !usesOwn) {
      Fluttertoast.showToast(
        msg: 'Envie sua foto ou escolha um avatar.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    Navigator.of(context).pop(
      VideoProductionChoice(
        scenario: scenario,
        avatarId: _selectedAvatarId,
        usesOwnPhoto: usesOwn,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Produzir Vídeo',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Vídeo de até 3 minutos, gerado junto com a produção e publicado no Streaming Nossa Música. Assistir é livre.',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: const Color(0xFF6B7280),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _scenarioCtrl,
              maxLines: 3,
              style: GoogleFonts.outfit(fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Descreva o cenário',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Avatar',
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickOwnPhoto,
              icon: const Icon(Icons.add_a_photo_outlined, size: 18),
              label: Text(
                _ownPhotoName == null
                    ? 'Enviar minha foto'
                    : 'Foto: $_ownPhotoName',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Ou escolha um avatar da Ventura IA',
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 8),
            _buildAvatarList(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.outfit(color: const Color(0xFF9CA3AF)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _confirm,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                    ),
                    child: Text(
                      'Produzir',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarList() {
    if (_loadingAvatars) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_avatarsError != null) {
      return Text(
        _avatarsError!,
        style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF9CA3AF)),
      );
    }
    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _avatars.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final a = _avatars[i];
          final selected = a.id == _selectedAvatarId;
          return GestureDetector(
            onTap: () => setState(() => _selectedAvatarId = a.id),
            child: SizedBox(
              width: 72,
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? AppTheme.primary
                            : const Color(0xFFE5E7EB),
                        width: selected ? 3 : 1,
                      ),
                    ),
                    child: ClipOval(
                      child: a.previewUrl == null
                          ? const Icon(Icons.person_outline, size: 32)
                          : CachedNetworkImage(
                              imageUrl: a.previewUrl!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) =>
                                  const Icon(Icons.person_outline, size: 32),
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(fontSize: 11),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
