import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import './audio_upload_service.dart';
import './custom_gpu_service.dart';

/// Status values stored in `video_render_jobs.render_status`.
class RenderStatus {
  static const processingAudio = 'processing_audio';
  static const renderingGpu = 'rendering_gpu';
  static const mergingVideo = 'merging_video';
  static const savedSupabase = 'saved_supabase';
  static const completed = 'completed';
  static const failed = 'failed';

  static String label(String status) {
    switch (status) {
      case processingAudio:
        return 'Processando áudio';
      case renderingGpu:
        return 'Renderizando vídeo na GPU';
      case mergingVideo:
        return 'Unindo takes com transições';
      case savedSupabase:
        return 'Salvo no Supabase';
      case completed:
        return 'Concluído';
      case failed:
        return 'Falha na geração';
      default:
        return 'Processando';
    }
  }
}

/// One short scene of the dynamic timeline.
class VideoTake {
  final int index;
  final double startSeconds;
  final double durationSeconds;
  final String prompt;

  const VideoTake({
    required this.index,
    required this.startSeconds,
    required this.durationSeconds,
    required this.prompt,
  });
}

/// Snapshot of a render job row (used by the realtime stream).
class RenderJobState {
  final String id;
  final String status;
  final String message;
  final int totalTakes;
  final int completedTakes;
  final String? videoUrl;
  final String? error;

  const RenderJobState({
    required this.id,
    required this.status,
    required this.message,
    required this.totalTakes,
    required this.completedTakes,
    this.videoUrl,
    this.error,
  });

  factory RenderJobState.fromMap(Map<String, dynamic> m) => RenderJobState(
    id: m['id'].toString(),
    status: (m['render_status'] ?? RenderStatus.processingAudio).toString(),
    message: (m['status_message'] ?? '').toString(),
    totalTakes: (m['total_takes'] as num?)?.toInt() ?? 0,
    completedTakes: (m['completed_takes'] as num?)?.toInt() ?? 0,
    videoUrl: m['video_url']?.toString(),
    error: m['error_message']?.toString(),
  );

  String get label {
    final base = RenderStatus.label(status);
    if (status == RenderStatus.renderingGpu && totalTakes > 0) {
      return '$base ($completedTakes/$totalTakes takes)';
    }
    return base;
  }
}

/// Final output of a render.
class VideoRenderResult {
  final String jobId;
  final String videoUrl;
  final double durationSeconds;
  final int takes;

  const VideoRenderResult({
    required this.jobId,
    required this.videoUrl,
    required this.durationSeconds,
    required this.takes,
  });
}

/// Orchestrates the music-video render exclusively through the Ventura IA
/// (which drives HeyGen internally). No AI provider is called from here.
class VideoRenderService {
  VideoRenderService._();
  static final VideoRenderService instance = VideoRenderService._();

  static const double minTakeSeconds = 10;
  static const double maxTakeSeconds = 15;
  static const double crossfadeSeconds = 1.0;

  static bool get isConfigured => CustomGpuService.isConfigured;

  static const String notConfiguredMessage =
      CustomGpuService.notConfiguredMessage;

  SupabaseClient get _client => Supabase.instance.client;

  // ── Timeline slicing ────────────────────────────────────────────────

  /// Splits [totalSeconds] in takes of 10–15 s covering the whole track.
  /// Audio shorter than 10 s becomes a single take.
  static List<VideoTake> planTakes({
    required double totalSeconds,
    required String scenario,
    String? lyrics,
  }) {
    final total = totalSeconds <= 0 ? minTakeSeconds : totalSeconds;
    int count = (total / ((minTakeSeconds + maxTakeSeconds) / 2)).round();
    if (count < 1) count = 1;
    while (count > 1 && total / count < minTakeSeconds) {
      count--;
    }
    while (total / count > maxTakeSeconds) {
      count++;
    }

    final base = total / count;
    final lines = (lyrics ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final takes = <VideoTake>[];
    double cursor = 0;
    for (var i = 0; i < count; i++) {
      final isLast = i == count - 1;
      final dur = isLast ? (total - cursor) : base;
      final hint = lines.isEmpty
          ? ''
          : ' Mood inspired by the lyric: "${lines[(i * lines.length ~/ count).clamp(0, lines.length - 1)]}".';
      takes.add(
        VideoTake(
          index: i,
          startSeconds: cursor,
          durationSeconds: dur,
          prompt:
              'Cinematic music video scene ${i + 1} of $count: $scenario.$hint '
              'Smooth camera movement, rich lighting, high quality, no text.',
        ),
      );
      cursor += dur;
    }
    return takes;
  }

  // ── Public entry point ──────────────────────────────────────────────

  /// Creates the job in Supabase and runs the whole pipeline on our GPU.
  Future<VideoRenderResult> render({
    required String audioUrl,
    required double audioDurationSeconds,
    required String scenario,
    required String title,
    String? lyrics,
    String? songId,
    int creditsUsed = 0,
    void Function(RenderJobState state)? onState,
  }) async {
    if (!isConfigured) {
      throw PipelineException(PipelineStep.gpuServer, notConfiguredMessage);
    }
    if (audioDurationSeconds <= 0) {
      throw PipelineException(
        PipelineStep.audioUpload,
        'Não foi possível ler a duração do áudio.',
      );
    }

    final takes = planTakes(
      totalSeconds: audioDurationSeconds,
      scenario: scenario,
      lyrics: lyrics,
    );

    final jobId = await _createJob(
      title: title,
      audioUrl: audioUrl,
      duration: audioDurationSeconds,
      totalTakes: takes.length,
      songId: songId,
      creditsUsed: creditsUsed,
    );

    RenderJobState state = RenderJobState(
      id: jobId,
      status: RenderStatus.processingAudio,
      message: 'Processando áudio',
      totalTakes: takes.length,
      completedTakes: 0,
    );
    onState?.call(state);

    Future<void> push(
      String status, {
      int? completed,
      String? videoUrl,
      String? error,
    }) async {
      state = RenderJobState(
        id: jobId,
        status: status,
        message: RenderStatus.label(status),
        totalTakes: takes.length,
        completedTakes: completed ?? state.completedTakes,
        videoUrl: videoUrl ?? state.videoUrl,
        error: error,
      );
      onState?.call(state);
      await _updateJob(jobId, {
        'render_status': status,
        'status_message': RenderStatus.label(status),
        if (completed != null) 'completed_takes': completed,
        if (videoUrl != null) 'video_url': videoUrl,
        if (error != null) 'error_message': error,
      });
    }

    try {
      final accessibleAudio = await AudioUploadService.instance
          .resolveAccessibleAudioUrl(audioUrl);
      await push(RenderStatus.processingAudio);

      // A single job renders the whole clip with the audio on our GPU.
      await push(RenderStatus.renderingGpu, completed: 0);
      final avatar = AvatarMediaHolder.instance.media;
      String? avatarUrl;
      if (avatar != null) {
        avatarUrl = await CustomGpuService.instance.ensureAvatarUploaded(
          avatar,
        );
      }
      final job = await CustomGpuService.instance.generateMedia(
        lyrics: lyrics ?? '',
        title: title,
        style: 'Profissional',
        avatarUrl: avatarUrl,
        avatarIsVideo: avatar?.isVideo ?? false,
        audioUrl: accessibleAudio,
        visualScenario: scenario,
        generateMusic: false,
        generateVideo: true,
        onStatusUpdate: (_) {},
      );
      if (job.videoUrl == null) {
        throw PipelineException(
          PipelineStep.videoRender,
          'A Ventura IA concluiu sem entregar o vídeo MP4.',
        );
      }
      final saved = await CustomGpuService.instance.saveFinalMediaToSupabase(
        remoteUrl: job.videoUrl!,
        fileName: 'videoclipe_$jobId.mp4',
      );
      await push(
        RenderStatus.savedSupabase,
        completed: takes.length,
        videoUrl: saved,
      );
      await _linkToSong(songId, saved);
      await push(
        RenderStatus.completed,
        completed: takes.length,
        videoUrl: saved,
      );
      return VideoRenderResult(
        jobId: jobId,
        videoUrl: saved,
        durationSeconds: audioDurationSeconds,
        takes: takes.length,
      );
    } catch (e) {
      final msg = e is PipelineException
          ? e.message
          : e.toString().replaceFirst('Exception: ', '');
      await push(RenderStatus.failed, error: msg);
      rethrow;
    }
  }

  /// Realtime stream of a job row (Supabase Realtime).
  Stream<RenderJobState> watchJob(String jobId) {
    return _client
        .from('video_render_jobs')
        .stream(primaryKey: ['id'])
        .eq('id', jobId)
        .where((rows) => rows.isNotEmpty)
        .map((rows) => RenderJobState.fromMap(rows.first));
  }

  /// Publica (ou mantém fora) o vídeo do Painel do Profissional no
  /// Streaming Nossa Música, conforme o aceite expresso do profissional.
  Future<void> setStreamingOptIn(String jobId, bool optIn) async {
    await _updateJob(jobId, {
      'streaming_opt_in': optIn,
      'streaming_opt_in_at': optIn ? DateTime.now().toIso8601String() : null,
    });
  }

  // ── Supabase helpers ────────────────────────────────────────────────

  Future<String> _createJob({
    required String title,
    required String audioUrl,
    required double duration,
    required int totalTakes,
    String? songId,
    int creditsUsed = 0,
  }) async {
    final user = _client.auth.currentUser;
    final row = await _client
        .from('video_render_jobs')
        .insert({
          'user_id': user?.id,
          'song_id': songId,
          'title': title,
          'audio_url': audioUrl,
          'audio_duration_seconds': double.parse(duration.toStringAsFixed(2)),
          'total_takes': totalTakes,
          'gpu_provider': 'custom',
          'render_status': RenderStatus.processingAudio,
          'status_message': RenderStatus.label(RenderStatus.processingAudio),
          'credits_used': creditsUsed,
        })
        .select('id')
        .single();
    return row['id'].toString();
  }

  Future<void> _updateJob(String id, Map<String, dynamic> values) async {
    try {
      await _client.from('video_render_jobs').update(values).eq('id', id);
    } catch (e) {
      debugPrint('[VideoRender] Falha ao atualizar status no Supabase: $e');
    }
  }

  Future<void> _linkToSong(String? songId, String videoUrl) async {
    if (songId == null || songId.isEmpty) return;
    try {
      await _client
          .from('generated_songs')
          .update({'video_url': videoUrl})
          .eq('id', songId);
    } catch (e) {
      debugPrint('[VideoRender] Falha ao vincular vídeo à música: $e');
    }
  }
}
