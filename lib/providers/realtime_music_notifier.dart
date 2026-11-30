import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Represents a song record from the generated_songs table.
class SongRecord {
  final String id;
  final String? userId;
  final String? userEmail;
  final String songTitle;
  final String musicStyle;
  final String status; // 'generating' | 'completed' | 'failed'
  final String? audioUrl;
  final String? imageUrl;
  final int creditsUsed;
  final bool isAdminBypass;
  final DateTime createdAt;

  const SongRecord({
    required this.id,
    this.userId,
    this.userEmail,
    required this.songTitle,
    required this.musicStyle,
    required this.status,
    this.audioUrl,
    this.imageUrl,
    required this.creditsUsed,
    required this.isAdminBypass,
    required this.createdAt,
  });

  factory SongRecord.fromMap(Map<String, dynamic> map) {
    return SongRecord(
      id: map['id'] as String? ?? '',
      userId: map['user_id'] as String?,
      userEmail: map['user_email'] as String?,
      songTitle: map['song_title'] as String? ?? 'Música Gerada',
      musicStyle: map['music_style'] as String? ?? '',
      status: map['song_status'] as String? ?? 'generating',
      audioUrl: map['audio_url'] as String?,
      imageUrl: map['image_url'] as String?,
      creditsUsed: map['credits_used'] as int? ?? 0,
      isAdminBypass: map['is_admin_bypass'] as bool? ?? false,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  SongRecord copyWith({String? status, String? audioUrl, String? imageUrl}) {
    return SongRecord(
      id: id,
      userId: userId,
      userEmail: userEmail,
      songTitle: songTitle,
      musicStyle: musicStyle,
      status: status ?? this.status,
      audioUrl: audioUrl ?? this.audioUrl,
      imageUrl: imageUrl ?? this.imageUrl,
      creditsUsed: creditsUsed,
      isAdminBypass: isAdminBypass,
      createdAt: createdAt,
    );
  }
}

class RealtimeMusicState {
  final List<SongRecord> songs;
  final bool isLoading;
  final String? error;
  final bool isConnected;

  const RealtimeMusicState({
    this.songs = const [],
    this.isLoading = false,
    this.error,
    this.isConnected = false,
  });

  RealtimeMusicState copyWith({
    List<SongRecord>? songs,
    bool? isLoading,
    String? error,
    bool? isConnected,
  }) {
    return RealtimeMusicState(
      songs: songs ?? this.songs,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      isConnected: isConnected ?? this.isConnected,
    );
  }
}

class RealtimeMusicNotifier extends StateNotifier<RealtimeMusicState> {
  RealtimeMusicNotifier() : super(const RealtimeMusicState(isLoading: true)) {
    _init();
  }

  final _client = Supabase.instance.client;
  RealtimeChannel? _channel;

  Future<void> _init() async {
    await _fetchInitial();
    _subscribeRealtime();
  }

  Future<void> _fetchInitial() async {
    try {
      final data = await _client
          .from('generated_songs')
          .select()
          .order('created_at', ascending: false)
          .limit(50);

      final songs = (data as List)
          .map((e) => SongRecord.fromMap(e as Map<String, dynamic>))
          .toList();

      state = state.copyWith(songs: songs, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Erro ao carregar músicas: $e',
      );
    }
  }

  void _subscribeRealtime() {
    _channel = _client
        .channel('realtime-songs')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'generated_songs',
          callback: (payload) {
            final newRecord = SongRecord.fromMap(payload.newRecord);
            final updated = [newRecord, ...state.songs];
            state = state.copyWith(songs: updated, isConnected: true);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'generated_songs',
          callback: (payload) {
            final updated = SongRecord.fromMap(payload.newRecord);
            final songs = state.songs.map((s) {
              return s.id == updated.id ? updated : s;
            }).toList();
            state = state.copyWith(songs: songs, isConnected: true);
          },
        )
        .subscribe((status, [error]) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            state = state.copyWith(isConnected: true);
          } else if (status == RealtimeSubscribeStatus.channelError) {
            state = state.copyWith(isConnected: false);
          }
        });
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, error: null);
    await _fetchInitial();
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}

final realtimeMusicProvider =
    StateNotifierProvider<RealtimeMusicNotifier, RealtimeMusicState>(
      (ref) => RealtimeMusicNotifier(),
    );
