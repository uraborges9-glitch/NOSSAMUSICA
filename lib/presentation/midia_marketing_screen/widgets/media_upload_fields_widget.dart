import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/audio_upload_service.dart';
import '../../../services/custom_gpu_service.dart';
import '../../../theme/app_theme.dart';

/// Campos de upload prontos: foto/avatar do lojista e fotos dos produtos.
/// Os arquivos são hospedados e a URL fica disponível para a Ventura IA.
class MediaUploadFieldsWidget extends StatefulWidget {
  final ValueChanged<List<String>>? onProductUrlsChanged;

  const MediaUploadFieldsWidget({super.key, this.onProductUrlsChanged});

  @override
  State<MediaUploadFieldsWidget> createState() =>
      _MediaUploadFieldsWidgetState();
}

class _MediaUploadFieldsWidgetState extends State<MediaUploadFieldsWidget> {
  static const int _maxProducts = 10;

  Uint8List? _avatarPreview;
  String? _avatarUrl;
  bool _uploadingAvatar = false;

  final List<_ProductItem> _products = [];
  bool _uploadingProducts = false;

  void _toast(String msg, {Color color = Colors.red}) {
    Fluttertoast.showToast(
      msg: msg,
      backgroundColor: color,
      textColor: Colors.white,
      toastLength: Toast.LENGTH_LONG,
    );
  }

  Future<void> _pickAvatar() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.image,
        withData: true,
      );
      final file = res?.files.firstOrNull;
      final bytes = file?.bytes;
      if (file == null || bytes == null) return;
      setState(() {
        _uploadingAvatar = true;
        _avatarPreview = bytes;
      });
      final media = AvatarMedia(
        bytes: bytes,
        fileName: file.name,
        isVideo: false,
      );
      AvatarMediaHolder.instance.media = media;
      final url = await CustomGpuService.instance.ensureAvatarUploaded(media);
      if (!mounted) return;
      setState(() {
        _avatarUrl = url;
        _uploadingAvatar = false;
      });
      _toast('Foto do lojista enviada.', color: Colors.green);
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingAvatar = false);
      _toast(
        'Falha no envio da foto: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  Future<void> _pickProducts() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.image,
        allowMultiple: true,
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final room = _maxProducts - _products.length;
      if (room <= 0) {
        _toast('Limite de $_maxProducts fotos de produtos.');
        return;
      }
      setState(() => _uploadingProducts = true);
      for (final f in res.files.take(room)) {
        final bytes = f.bytes;
        if (bytes == null) continue;
        final url = await AudioUploadService.instance.uploadMedia(
          bytes: bytes,
          fileName: f.name,
          folder: 'product-photos',
        );
        if (!mounted) return;
        setState(() => _products.add(_ProductItem(bytes: bytes, url: url)));
      }
      widget.onProductUrlsChanged?.call(_products.map((p) => p.url).toList());
      if (mounted) setState(() => _uploadingProducts = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingProducts = false);
      _toast(
        'Falha no envio dos produtos: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  void _removeProduct(int i) {
    setState(() => _products.removeAt(i));
    widget.onProductUrlsChanged?.call(_products.map((p) => p.url).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Foto do lojista (avatar)',
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1C1917),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Envie sua foto para clonar o avatar do vídeo.',
          style: GoogleFonts.outfit(
            fontSize: 12,
            color: const Color(0xFF6B7280),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              clipBehavior: Clip.antiAlias,
              child: _avatarPreview != null
                  ? Image.memory(
                      _avatarPreview!,
                      fit: BoxFit.cover,
                      semanticLabel: 'Foto enviada do lojista',
                    )
                  : const Icon(
                      Icons.person_rounded,
                      size: 36,
                      color: Color(0xFF9CA3AF),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton.icon(
                    onPressed: _uploadingAvatar ? null : _pickAvatar,
                    icon: _uploadingAvatar
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_rounded, size: 18),
                    label: Text(
                      _avatarUrl == null ? 'Enviar foto' : 'Trocar foto',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (_avatarUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '✓ Pronta para o vídeo',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: const Color(0xFF16A34A),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'Fotos dos produtos',
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1C1917),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Envie as fotos dos produtos que deseja mostrar (até $_maxProducts).',
          style: GoogleFonts.outfit(
            fontSize: 12,
            color: const Color(0xFF6B7280),
          ),
        ),
        const SizedBox(height: 10),
        if (_products.isNotEmpty)
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _products.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        _products[i].bytes,
                        width: 84,
                        height: 84,
                        fit: BoxFit.cover,
                        semanticLabel: 'Foto do produto ${i + 1}',
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () => _removeProduct(i),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(3),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        if (_products.isNotEmpty) const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _uploadingProducts ? null : _pickProducts,
          icon: _uploadingProducts
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_photo_alternate_outlined, size: 18),
          label: Text(
            _uploadingProducts ? 'Enviando...' : 'Adicionar fotos de produtos',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w600,
              color: AppTheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductItem {
  final Uint8List bytes;
  final String url;
  const _ProductItem({required this.bytes, required this.url});
}
