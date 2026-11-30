import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/plan_notifier.dart';
import '../../services/audio_upload_service.dart';
import '../../theme/app_theme.dart';

/// Painel de upload da artista Urassa Borges para o feed do streaming.
/// Acessível somente ao login [kArtistEmail].
class ArtistUploadScreen extends StatefulWidget {
  const ArtistUploadScreen({super.key});

  @override
  State<ArtistUploadScreen> createState() => _ArtistUploadScreenState();
}

class _ArtistUploadScreenState extends State<ArtistUploadScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _genreCtrl = TextEditingController();

  PlatformFile? _media;
  PlatformFile? _cover;
  bool _isVideo = false;
  bool _uploading = false;

  bool get _allowed =>
      isArtistEmail(Supabase.instance.client.auth.currentUser?.email);

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _genreCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: _isVideo
          ? ['mp4', 'mov', 'webm']
          : ['mp3', 'wav', 'm4a'],
      withData: true,
      allowMultiple: false,
    );
    if (picked == null || picked.files.isEmpty) return;
    setState(() => _media = picked.files.first);
  }

  Future<void> _pickCover() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
      allowMultiple: false,
    );
    if (picked == null || picked.files.isEmpty) return;
    setState(() => _cover = picked.files.first);
  }

  Future<void> _publish() async {
    if (_titleCtrl.text.trim().isEmpty ||
        _media?.bytes == null ||
        _cover?.bytes == null) {
      Fluttertoast.showToast(
        msg: 'Informe título, arquivo e capa.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    setState(() => _uploading = true);
    try {
      final mediaUrl = await AudioUploadService.instance.uploadMedia(
        bytes: _media!.bytes!,
        fileName: _media!.name,
        folder: 'artist-feed',
      );
      final coverUrl = await AudioUploadService.instance.uploadMedia(
        bytes: _cover!.bytes!,
        fileName: _cover!.name,
        folder: 'artist-feed',
      );
      final user = Supabase.instance.client.auth.currentUser;
      await Supabase.instance.client.from('artist_tracks').insert({
        'title': _titleCtrl.text.trim(),
        'media_type': _isVideo ? 'video' : 'audio',
        'media_url': mediaUrl,
        'cover_url': coverUrl,
        'description': _descCtrl.text.trim(),
        'genre': _genreCtrl.text.trim(),
        'uploaded_by_email': user?.email ?? kArtistEmail,
      });
      if (!mounted) return;
      Fluttertoast.showToast(
        msg: 'Publicado no feed do streaming.',
        backgroundColor: Colors.green,
      );
      setState(() {
        _titleCtrl.clear();
        _descCtrl.clear();
        _genreCtrl.clear();
        _media = null;
        _cover = null;
      });
    } catch (e) {
      Fluttertoast.showToast(
        msg:
            'Erro ao publicar: ${e.toString().replaceFirst('Exception: ', '')}',
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) {
      return Scaffold(
        appBar: AppBar(title: const Text('Painel da artista')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Acesso restrito à artista.',
              style: GoogleFonts.outfit(fontSize: 15),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Painel da artista',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('MP3'),
                  icon: Icon(Icons.audiotrack_rounded),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Vídeo vertical'),
                  icon: Icon(Icons.smartphone_rounded),
                ),
              ],
              selected: {_isVideo},
              onSelectionChanged: (s) => setState(() {
                _isVideo = s.first;
                _media = null;
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Título',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _genreCtrl,
              decoration: const InputDecoration(
                labelText: 'Gênero',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Descrição / metadados',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickMedia,
              icon: Icon(
                _isVideo
                    ? Icons.video_file_outlined
                    : Icons.audio_file_outlined,
              ),
              label: Text(
                _media?.name ??
                    (_isVideo ? 'Escolher vídeo vertical' : 'Escolher MP3'),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickCover,
              icon: const Icon(Icons.image_outlined),
              label: Text(
                _cover?.name ?? 'Escolher capa',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _uploading ? null : _publish,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: _uploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_outlined),
                label: Text(
                  _uploading ? 'Publicando...' : 'Publicar no feed',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
