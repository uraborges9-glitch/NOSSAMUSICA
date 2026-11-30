import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/plan_notifier.dart';
import '../../services/ventura_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/plan_checkout_dialog.dart';
import '../../widgets/terms_of_use_content.dart';
import './widgets/clip_result_sheet.dart';

/// Streaming Nossa Música: catálogo com as faixas do artista e todas as
/// letras/músicas geradas pelos clientes (histórico de geração).
/// Cada item é exibido em janela: capa ao lado, nome da música e o artista
/// grafado exatamente como [kArtistDisplayName].
class StreamingCatalogScreen extends ConsumerStatefulWidget {
  const StreamingCatalogScreen({super.key});

  @override
  ConsumerState<StreamingCatalogScreen> createState() =>
      _StreamingCatalogScreenState();
}

class _StreamingCatalogScreenState
    extends ConsumerState<StreamingCatalogScreen> {
  static const String _artistName = kArtistDisplayName;

  List<Map<String, dynamic>> _tracks = [];
  bool _loading = true;
  String? _error;
  String? _generatingId;
  final AudioPlayer _player = AudioPlayer();
  String? _playingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final client = Supabase.instance.client;
    final items = <Map<String, dynamic>>[];
    try {
      final artist = await client
          .from('artist_tracks')
          .select()
          .order('created_at', ascending: false);
      for (final r in List<Map<String, dynamic>>.from(artist as List)) {
        items.add({
          'id': 'artist_${r['id']}',
          'source': 'artist',
          'title': r['title'],
          'cover_url': r['cover_url'],
          'media_url': r['media_url'],
          'media_type': r['media_type'] ?? 'audio',
          'genre': r['genre'],
          'created_at': r['created_at'],
        });
      }
    } catch (_) {
      // Catálogo do artista indisponível: segue com o histórico de gerações.
    }
    try {
      final gen = await client
          .from('streaming_public_songs')
          .select()
          .order('created_at', ascending: false)
          .limit(200);
      for (final r in List<Map<String, dynamic>>.from(gen as List)) {
        items.add({
          'id': 'gen_${r['id']}',
          'source': 'generated',
          'title': r['song_title'],
          'cover_url': r['cover_url'],
          'media_url': r['video_url'] ?? r['audio_url'],
          'audio_url': r['audio_url'],
          'media_type': (r['video_url'] ?? '').toString().isNotEmpty
              ? 'video'
              : 'audio',
          'genre': r['music_style'],
          'status': r['song_status'],
          'created_at': r['created_at'],
        });
      }
    } catch (e) {
      if (items.isEmpty && mounted) {
        setState(() {
          _error = 'Não foi possível carregar o streaming: $e';
          _loading = false;
        });
        return;
      }
    }
    try {
      final pro = await client
          .from('streaming_professional_videos')
          .select()
          .order('created_at', ascending: false)
          .limit(100);
      for (final r in List<Map<String, dynamic>>.from(pro as List)) {
        items.add({
          'id': 'pro_${r['id']}',
          'source': 'professional',
          'title': r['title'],
          'cover_url': null,
          'media_url': r['video_url'],
          'media_type': 'video',
          'genre': 'Profissional',
          'created_at': r['created_at'],
        });
      }
    } catch (_) {
      // Vídeos de profissionais indisponíveis: segue sem eles.
    }
    items.sort(
      (a, b) => (b['created_at'] ?? '').toString().compareTo(
        (a['created_at'] ?? '').toString(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _tracks = items;
      _loading = false;
    });
  }

  Future<void> _togglePlay(Map<String, dynamic> t) async {
    final id = t['id'].toString();
    final url = (t['audio_url'] ?? t['media_url'] ?? '').toString();
    if (url.isEmpty || (t['media_type'] == 'video' && t['audio_url'] == null)) {
      Fluttertoast.showToast(
        msg: 'Esta faixa não tem áudio disponível.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    try {
      if (_playingId == id && _player.playing) {
        await _player.pause();
        if (mounted) setState(() {});
        return;
      }
      await _player.setUrl(url);
      setState(() => _playingId = id);
      await _player.play();
      if (mounted) setState(() {});
    } catch (_) {
      Fluttertoast.showToast(
        msg: 'Não foi possível reproduzir esta faixa.',
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _generateClip(Map<String, dynamic> track) async {
    final id = track['id'].toString();
    final mediaUrl = (track['media_url'] ?? '').toString();
    final title = (track['title'] ?? 'Faixa').toString();
    if (mediaUrl.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Esta faixa não tem arquivo de mídia.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    setState(() => _generatingId = id);
    try {
      final clip = await VenturaService.instance.generateSocialClip(
        videoUrl: mediaUrl,
        trackTitle: title,
        artistName: _artistName,
      );
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => ClipResultSheet(
          clip: clip,
          trackTitle: title,
          coverUrl: track['cover_url']?.toString(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Fluttertoast.showToast(
        msg: e.toString(),
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    } finally {
      if (mounted) setState(() => _generatingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        title: Text(
          'Streaming Nossa Música',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w800),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(color: Colors.red),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _load,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }
    if (_tracks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Nenhuma faixa publicada ainda no Streaming Nossa Música.',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(fontSize: 15),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _tracks.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) =>
            i == 0 ? _planBanner() : _trackCard(_tracks[i - 1]),
      ),
    );
  }

  Widget _planBanner() {
    final plan = ref.watch(planProvider);
    final String text;
    var showCta = false;
    if (plan.hasActivePlan) {
      text =
          'Assinatura ativa. Assistir é livre e você pode baixar vídeos por ${formatBrl(kVideoDownloadPrice)} cada.';
    } else if (plan.isInFreeTrial) {
      final start = plan.trialStartedAt ?? DateTime.now();
      final left =
          (kStreamingTrialDays - DateTime.now().difference(start).inDays).clamp(
            0,
            kStreamingTrialDays,
          );
      text =
          'Você tem $left dia(s) grátis de streaming. Depois, assine por ${formatBrl(kStreamingMonthlyPrice)}/mês ou ${formatBrl(kStreamingAnnualMonthlyPrice)}/mês no anual.';
      showCta = true;
    } else {
      text =
          'Seus $kStreamingTrialDays dias grátis terminaram. Assine por ${formatBrl(kStreamingMonthlyPrice)}/mês ou ${formatBrl(kStreamingAnnualMonthlyPrice)}/mês no anual para continuar.';
      showCta = true;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE9FE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.outfit(
                fontSize: 12,
                height: 1.4,
                color: const Color(0xFF4C1D95),
              ),
            ),
          ),
          if (showCta)
            TextButton(
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const PlanCheckoutDialog(),
              ),
              child: Text(
                'Assinar',
                style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }

  Widget _coverPlaceholder() => Container(
    color: const Color(0xFFEDE9FE),
    child: const Icon(Icons.album, color: AppTheme.primary, size: 32),
  );

  Widget _trackCard(Map<String, dynamic> t) {
    final id = t['id'].toString();
    final cover = (t['cover_url'] ?? '').toString();
    final isArtist = t['source'] == 'artist';
    final busy = _generatingId == id;
    final playing = _playingId == id && _player.playing;
    final title = (t['title'] ?? '').toString().trim();
    final genre = (t['genre'] ?? '').toString();
    final status = (t['status'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: cover.isEmpty
                      ? _coverPlaceholder()
                      : Image.network(
                          cover,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _coverPlaceholder(),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.isEmpty ? 'Música Gerada' : title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _artistName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                    ),
                    if (genre.isNotEmpty || status == 'failed')
                      Text(
                        status == 'failed' ? 'Geração não concluída' : genre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _togglePlay(t),
                icon: Icon(
                  playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                  color: AppTheme.primary,
                  size: 40,
                ),
              ),
            ],
          ),
          if (isArtist) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _generatingId != null
                    ? null
                    : () => _generateClip(t),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.movie_creation_outlined),
                label: Text(
                  busy ? 'Gerando clipe...' : 'Gerar Clipe 40s',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
