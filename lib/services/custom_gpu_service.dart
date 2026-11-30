import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Headers;

import './audio_upload_service.dart';
import './ventura_service.dart';

/// Pipeline step in which a failure happened (used for friendly alerts).
enum PipelineStep { audioPick, audioUpload, gpuServer, videoRender }

/// Exception carrying the pipeline step where the failure happened.
class PipelineException implements Exception {
  final PipelineStep step;
  final String message;
  PipelineException(this.step, this.message);

  String get stepLabel {
    switch (step) {
      case PipelineStep.audioPick:
        return 'Seleção da mídia';
      case PipelineStep.audioUpload:
        return 'Upload da mídia';
      case PipelineStep.gpuServer:
        return 'Ventura IA';
      case PipelineStep.videoRender:
        return 'Renderização do vídeo';
    }
  }

  @override
  String toString() => message;
}

/// Holds the avatar media (photo or short video) captured by the client.
class AvatarMedia {
  final Uint8List bytes;
  final String fileName;
  final bool isVideo;

  /// Public URL after the upload to Supabase Storage (null until uploaded).
  String? url;

  AvatarMedia({
    required this.bytes,
    required this.fileName,
    required this.isVideo,
    this.url,
  });
}

/// In-memory holder so the avatar captured in the capture screen is
/// available in the generation screens.
class AvatarMediaHolder {
  AvatarMediaHolder._();
  static final AvatarMediaHolder instance = AvatarMediaHolder._();

  AvatarMedia? media;

  bool get hasMedia => media != null;
  void clear() => media = null;
}

/// Finished product delivered by the Ventura IA.
class GpuJobResult {
  final String jobId;
  final String? audioUrl;
  final String? videoUrl;
  final String? title;

  const GpuJobResult({
    required this.jobId,
    this.audioUrl,
    this.videoUrl,
    this.title,
  });
}

/// Media pipeline of "Nossa Música" (song, voice/avatar cloning, video).
///
/// Every call goes to the Ventura IA through [VenturaService] (single POST
/// with an `action`). Ventura orchestrates ElevenLabs (voice, music, audio,
/// avatar) and HeyGen (video / scenes) and delivers the finished product back.
/// The app never calls those providers directly. Supabase Storage
/// is used ONLY as a file host so Ventura can read the user's uploads by URL.
class CustomGpuService {
  CustomGpuService._();
  static final CustomGpuService instance = CustomGpuService._();

  /// Maximum number of items per batch (Propagandista module).
  static const int batchSize = 10;

  /// The pipeline is available when the Ventura API is configured.
  static bool get isConfigured => VenturaService.isConfigured;

  static const String notConfiguredMessage =
      VenturaService.notConfiguredMessage;

  /// Splits [items] in batches of [batchSize] (10) for the Propagandista.
  static List<List<T>> toBatches<T>(List<T> items) {
    final out = <List<T>>[];
    for (var i = 0; i < items.length; i += batchSize) {
      out.add(
        items.sublist(
          i,
          i + batchSize > items.length ? items.length : i + batchSize,
        ),
      );
    }
    return out;
  }

  PipelineException _wrap(Object e, PipelineStep step) {
    if (e is PipelineException) return e;
    return PipelineException(step, e.toString());
  }

  /// Checks the Ventura connection (replaces the old GPU diagnostics).
  Future<GpuDiagResult> diagnose() async {
    if (!VenturaService.isConfigured) {
      return const GpuDiagResult(
        reachable: false,
        configured: false,
        error: VenturaService.notConfiguredMessage,
      );
    }
    try {
      await VenturaService.instance.send(VenturaAction.getStatus, {
        'ping': true,
      });
      return const GpuDiagResult(reachable: true, configured: true);
    } on VenturaException catch (e) {
      // An HTTP answer (even 4xx for a fake job) proves the API is reachable
      // and the key was accepted; auth/network failures are reported.
      final code = e.statusCode;
      final authOrNetwork = code == null || code == 401 || code == 403;
      return GpuDiagResult(
        reachable: !authOrNetwork,
        configured: true,
        error: authOrNetwork ? e.message : null,
      );
    }
  }

  /// Uploads the avatar media to Supabase Storage (file host) and returns its
  /// public URL, so Ventura can read it.
  Future<String> ensureAvatarUploaded(AvatarMedia media) async {
    if (media.url != null && media.url!.isNotEmpty) return media.url!;
    final url = await AudioUploadService.instance.uploadMedia(
      bytes: media.bytes,
      fileName: media.fileName,
      folder: 'avatar-media',
    );
    media.url = url;
    return url;
  }

  /// Checks that an uploaded media URL is publicly readable (no headers, so
  /// no CORS preflight). A network-level failure on web (CORS) is not treated
  /// as unreachable because the browser hides the real status.
  Future<bool> isUrlReachable(String url) async {
    try {
      final res = await Dio().get<dynamic>(
        url,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: kIsWeb ? null : const Duration(seconds: 15),
          validateStatus: (s) => s != null && s < 600,
        ),
      );
      final code = res.statusCode ?? 0;
      if (res.data is ResponseBody) {
        try {
          (res.data as ResponseBody).stream.drain<void>();
        } catch (_) {}
      }
      return code >= 200 && code < 300;
    } on DioException catch (e) {
      debugPrint('[Ventura] isUrlReachable falhou: ${e.type.name}');
      return kIsWeb;
    } catch (_) {
      return kIsWeb;
    }
  }

  /// Uploads a family photo / story recording to `family-media` (file host)
  /// and returns its public URL.
  Future<String> uploadFamilyPhoto({
    required Uint8List bytes,
    required String fileName,
  }) {
    return AudioUploadService.instance.uploadMedia(
      bytes: bytes,
      fileName: fileName,
      folder: 'family-media',
    );
  }

  /// "Filme da Sua História": sends the documentary script + labeled family
  /// photos to Ventura (`generate_video`) and returns the finished MP4.
  Future<GpuJobResult> generateFilm({
    required String title,
    required String script,
    required String era,
    required String location,
    required List<Map<String, dynamic>> familyMedia,
    String? storyAudioUrl,
    void Function(String status)? onStatusUpdate,
  }) async {
    if (!isConfigured) {
      throw PipelineException(PipelineStep.gpuServer, notConfiguredMessage);
    }
    if (script.trim().isEmpty) {
      throw PipelineException(
        PipelineStep.gpuServer,
        'O roteiro documental está vazio.',
      );
    }
    if (familyMedia.isEmpty) {
      throw PipelineException(
        PipelineStep.gpuServer,
        'Envie ao menos uma foto de família.',
      );
    }
    try {
      final r = await VenturaService.instance.run(VenturaAction.generateVideo, {
        'mode': 'film',
        'title': title,
        'script': script,
        'era': era,
        'location': location,
        'family_media': familyMedia,
        if (storyAudioUrl != null) 'story_audio_url': storyAudioUrl,
      }, onStatus: onStatusUpdate);
      return GpuJobResult(
        jobId: r.jobId ?? '',
        audioUrl: r.audioUrl,
        videoUrl: r.videoUrl,
        title: title,
      );
    } catch (e) {
      throw _wrap(e, PipelineStep.videoRender);
    }
  }

  /// Song / video generation through Ventura.
  ///
  /// [generateMusic] → `generate_audio` (lyrics + style → voice/music via
  /// ElevenLabs inside Ventura). [generateVideo] → `generate_video`
  /// (audio + avatar + scenario → HeyGen inside Ventura). When both are set,
  /// the audio is produced first and then fed to the video step.
  Future<GpuJobResult> generateMedia({
    required String lyrics,
    required String title,
    required String style,
    String? avatarUrl,
    bool avatarIsVideo = false,
    String? voiceSampleUrl,
    String? audioUrl,
    String? visualScenario,
    String? avatarId,
    bool generateMusic = true,
    bool generateVideo = false,
    int batchIndex = 1,
    int batchTotal = 1,
    int batchItems = 1,
    void Function(String status)? onStatusUpdate,
    void Function(String taskId)? onTaskId,
  }) async {
    if (!isConfigured) {
      throw PipelineException(PipelineStep.gpuServer, notConfiguredMessage);
    }
    if (batchItems > batchSize) {
      throw PipelineException(
        PipelineStep.gpuServer,
        'Cada lote aceita no máximo $batchSize itens.',
      );
    }

    String jobId = '';
    String? outAudio = audioUrl;
    String? outVideo;

    try {
      if (generateMusic) {
        final r = await VenturaService.instance.run(
          VenturaAction.generateAudio,
          {
            'lyrics': lyrics,
            'title': title,
            'style': style,
            'language': 'pt-BR',
            if (voiceSampleUrl != null) 'voice_sample_url': voiceSampleUrl,
            if (avatarUrl != null) 'avatar_url': avatarUrl,
            'batch': {'index': batchIndex, 'total': batchTotal},
          },
          onStatus: onStatusUpdate,
          onJobId: onTaskId,
        );
        jobId = r.jobId ?? jobId;
        outAudio = r.audioUrl ?? outAudio;
      }

      if (generateVideo) {
        final r = await VenturaService.instance.run(
          VenturaAction.generateVideo,
          {
            'lyrics': lyrics,
            'title': title,
            'style': style,
            if (outAudio != null) 'audio_url': outAudio,
            if (avatarUrl != null) 'avatar_url': avatarUrl,
            if (avatarId != null && avatarId.isNotEmpty) 'avatar_id': avatarId,
            'avatar_is_video': avatarIsVideo,
            if (voiceSampleUrl != null) 'voice_sample_url': voiceSampleUrl,
            if (visualScenario != null && visualScenario.isNotEmpty)
              'visual_scenario': visualScenario,
            'batch': {'index': batchIndex, 'total': batchTotal},
          },
          onStatus: onStatusUpdate,
          onJobId: onTaskId,
        );
        jobId = r.jobId ?? jobId;
        outVideo = r.videoUrl;
        outAudio = r.audioUrl ?? outAudio;
      }
    } catch (e) {
      throw _wrap(
        e,
        generateVideo && !generateMusic
            ? PipelineStep.videoRender
            : PipelineStep.gpuServer,
      );
    }

    return GpuJobResult(
      jobId: jobId,
      audioUrl: outAudio,
      videoUrl: outVideo,
      title: title,
    );
  }

  /// Sends a generated video to Ventura IA, which uses OpenAI or Gemini to
  /// analyze and refine it (script, subtitles, edit polish) and delivers the
  /// finished video for the Content Creator showcase. If the refinement step
  /// is unavailable, the original video is returned so delivery never blocks.
  Future<GpuJobResult> refineVideo({
    required String videoUrl,
    required String title,
    String? lyrics,
    void Function(String status)? onStatusUpdate,
  }) async {
    try {
      final r = await VenturaService.instance.run(VenturaAction.refineVideo, {
        'video_url': videoUrl,
        'title': title,
        if (lyrics != null && lyrics.isNotEmpty) 'lyrics': lyrics,
        'refine_with': ['openai', 'gemini'],
        'refine_targets': ['script', 'subtitles', 'edit_polish'],
        'deliver_to': 'content_creator_showcase',
        'brand': VenturaService.brand,
      }, onStatus: onStatusUpdate);
      return GpuJobResult(
        jobId: r.jobId ?? '',
        videoUrl: r.videoUrl ?? videoUrl,
        title: title,
      );
    } catch (e) {
      debugPrint('[Ventura] refine_video indisponível: $e. Usando original.');
      return GpuJobResult(jobId: '', videoUrl: videoUrl, title: title);
    }
  }

  /// Downloads the final media delivered by Ventura and stores it in Supabase
  /// Storage (public bucket, used only as file host) so the player/download
  /// never depends on the temporary Ventura URL. Returns the public URL.
  Future<String> saveFinalMediaToSupabase({
    required String remoteUrl,
    required String fileName,
  }) async {
    try {
      // Audio delivered by /speech arrives as audio/mpeg base64 (data: URI).
      if (remoteUrl.startsWith('data:')) {
        final comma = remoteUrl.indexOf(',');
        final bytes = base64Decode(remoteUrl.substring(comma + 1));
        if (bytes.isEmpty) {
          throw PipelineException(
            PipelineStep.gpuServer,
            'A Ventura entregou um áudio vazio.',
          );
        }
        return await AudioUploadService.instance.uploadMedia(
          bytes: Uint8List.fromList(bytes),
          fileName: fileName,
          folder: 'final-media',
        );
      }
      // Plain GET without custom headers (no CORS preflight on web).
      final res = await Dio().get<List<int>>(
        remoteUrl,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: kIsWeb ? null : VenturaService.requestTimeout,
          validateStatus: (s) => s != null && s < 600,
        ),
      );
      final code = res.statusCode ?? 0;
      if (code < 200 || code >= 300 || res.data == null || res.data!.isEmpty) {
        throw PipelineException(
          PipelineStep.gpuServer,
          'Não foi possível baixar a mídia final (HTTP $code) em $remoteUrl.',
        );
      }
      return await AudioUploadService.instance.uploadMedia(
        bytes: Uint8List.fromList(res.data!),
        fileName: fileName,
        folder: 'final-media',
      );
    } on PipelineException {
      rethrow;
    } catch (e) {
      debugPrint('[Ventura] Falha ao salvar a mídia: $e. Usando URL original.');
      // Fall back to the Ventura URL so the client can still play it.
      return remoteUrl;
    }
  }

  /// Convenience: the current Supabase user id (used by callers for logs).
  static String? get currentUserId =>
      Supabase.instance.client.auth.currentUser?.id;
}

/// Result of the Ventura connection check.
class GpuDiagResult {
  final bool reachable;
  final bool configured;
  final String? error;

  const GpuDiagResult({
    required this.reachable,
    required this.configured,
    this.error,
  });

  bool get allSecretsOk => configured;

  String get summary {
    if (!configured) return error ?? VenturaService.notConfiguredMessage;
    if (!reachable) return error ?? 'A API da Ventura está inacessível.';
    return 'Ventura IA conectada: ${VenturaService.activeUrl}';
  }
}
