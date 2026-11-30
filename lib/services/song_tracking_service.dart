import 'package:supabase_flutter/supabase_flutter.dart';

/// Service to track music generation in Supabase for admin monitoring.
class SongTrackingService {
  static SongTrackingService? _instance;
  static SongTrackingService get instance =>
      _instance ??= SongTrackingService._();
  SongTrackingService._();

  final _client = Supabase.instance.client;

  /// Records a new song generation attempt.
  /// Returns the song record ID (UUID) or null on failure.
  Future<String?> recordSongStart({
    required String songTitle,
    required String musicStyle,
    String? lyrics,
    bool isAdminBypass = false,
    int creditsUsed = 0,
    String voiceGender = 'female',
  }) async {
    try {
      final user = _client.auth.currentUser;
      final response = await _client
          .from('generated_songs')
          .insert({
            'user_id': user?.id,
            'user_email': user?.email ?? 'Usuário anônimo',
            'song_title': songTitle,
            'music_style': musicStyle,
            'lyrics': lyrics,
            'song_status': 'generating',
            'is_admin_bypass': isAdminBypass,
            'credits_used': creditsUsed,
            'voice_gender': voiceGender,
          })
          .select('id')
          .single();

      return response['id'] as String?;
    } catch (_) {
      // Non-critical — don't block music generation if tracking fails
      return null;
    }
  }

  /// Records a lyrics-only generation in the history (shown in the streaming).
  Future<void> recordLyricsGenerated({
    required String songTitle,
    required String musicStyle,
    required String lyrics,
  }) async {
    try {
      final user = _client.auth.currentUser;
      await _client.from('generated_songs').insert({
        'user_id': user?.id,
        'user_email': user?.email ?? 'Usuário anônimo',
        'song_title': songTitle,
        'music_style': musicStyle,
        'lyrics': lyrics,
        'song_status': 'completed',
      });
    } catch (_) {
      // Non-critical
    }
  }

  /// Updates a song record when generation completes.
  /// [gpuJobId] is the job id returned by the Ventura IA API. It is stored in
  /// the legacy-named `suno_task_id` column (column name kept for existing data).
  Future<void> recordSongComplete({
    required String songId,
    required String audioUrl,
    String? imageUrl,
    String? gpuJobId,
    String? videoUrl,
  }) async {
    try {
      await _client
          .from('generated_songs')
          .update({
            'audio_url': audioUrl,
            'image_url': imageUrl,
            'suno_task_id': gpuJobId,
            if (videoUrl != null) 'video_url': videoUrl,
            'song_status': 'completed',
          })
          .eq('id', songId);
    } catch (_) {
      // Non-critical
    }
  }

  /// Updates a song record with a generated video URL.
  Future<void> recordVideoComplete({
    required String songId,
    required String videoUrl,
  }) async {
    try {
      await _client
          .from('generated_songs')
          .update({'video_url': videoUrl})
          .eq('id', songId);
    } catch (_) {
      // Non-critical
    }
  }

  /// Marks a song generation as failed.
  Future<void> recordSongFailed(String songId) async {
    try {
      await _client
          .from('generated_songs')
          .update({'song_status': 'failed'})
          .eq('id', songId);
    } catch (_) {
      // Non-critical
    }
  }

  /// Fetches all completed songs for the current user, ordered by newest first.
  Future<List<Map<String, dynamic>>> fetchUserSongs() async {
    try {
      final user = _client.auth.currentUser;
      if (user == null) return [];

      final response = await _client
          .from('generated_songs')
          .select(
            'id, song_title, music_style, audio_url, image_url, video_url, created_at, song_status',
          )
          .eq('user_id', user.id)
          .eq('song_status', 'completed')
          .order('created_at', ascending: false)
          .limit(50);

      return List<Map<String, dynamic>>.from(response as List);
    } catch (_) {
      return [];
    }
  }
}
