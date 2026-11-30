import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Frente 1: Streaming Exclusivo (assinatura para ouvir o feed da artista) ──
const double kStreamingMonthlyPrice = 6.99;
const double kStreamingAnnualMonthlyPrice = 5.99;
const double kStreamingAnnualTotalPrice = 71.88;
const int kStreamingTrialDays = 7;

// ── Frente 2: Criação sob demanda (avulsa, por etapa) ──
const double kAudioDownloadPrice = 35.0;
const double kVideoUnitPrice = 65.0;

/// Download do vídeo para o dispositivo: exige assinatura ativa + R$ 65,00.
const double kVideoDownloadPrice = 65.0;
const int kAudioPreviewSeconds = 40;

/// E-mail de login que libera o painel de upload da artista no streaming.
const String kArtistEmail = 'uraborges9@gmail.com';

bool isArtistEmail(String? email) =>
    email != null && email.trim().toLowerCase() == kArtistEmail;

String formatBrl(double v) =>
    'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

enum PlanType { none, monthly, annual }

class PlanState {
  /// Assinatura do Streaming Exclusivo.
  final PlanType plan;
  final DateTime? subscribedAt;

  /// Início dos 7 dias grátis de streaming (primeiro uso do app).
  final DateTime? trialStartedAt;

  /// Downloads completos de áudio liberados (R$ 35,00 cada).
  final int audioCredits;

  /// Vídeos pagos antecipadamente (R$ 65,00 cada).
  final int videoCredits;
  final bool isLoading;

  const PlanState({
    this.plan = PlanType.none,
    this.subscribedAt,
    this.trialStartedAt,
    this.audioCredits = 0,
    this.videoCredits = 0,
    this.isLoading = false,
  });

  bool get hasActivePlan => plan != PlanType.none;
  bool get hasStreaming => hasActivePlan;

  /// Dias grátis de streaming contados desde o primeiro acesso.
  bool get isInFreeTrial {
    if (hasActivePlan) return false;
    final start = trialStartedAt;
    if (start == null) return true;
    return DateTime.now().difference(start).inDays < kStreamingTrialDays;
  }

  /// Pode assistir ao streaming: assinatura ativa ou dentro dos 7 dias grátis.
  bool get canWatchStreaming => hasActivePlan || isInFreeTrial;

  /// Assinatura paga ativa (necessária para baixar vídeos).
  bool get canPayVideoDownload => hasActivePlan;
  bool get canDownloadAudio => audioCredits > 0;
  bool get canGenerateVideo => videoCredits > 0;
  bool get canDownloadVideo => videoCredits > 0 && hasActivePlan;

  PlanState copyWith({
    PlanType? plan,
    DateTime? subscribedAt,
    DateTime? trialStartedAt,
    int? audioCredits,
    int? videoCredits,
    bool? isLoading,
  }) {
    return PlanState(
      plan: plan ?? this.plan,
      subscribedAt: subscribedAt ?? this.subscribedAt,
      trialStartedAt: trialStartedAt ?? this.trialStartedAt,
      audioCredits: audioCredits ?? this.audioCredits,
      videoCredits: videoCredits ?? this.videoCredits,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// Duas frentes independentes: assinatura de streaming + serviços avulsos
/// (áudio completo e vídeo).
class PlanNotifier extends StateNotifier<PlanState> {
  static const _kPlan = 'streaming_plan_type';
  static const _kSince = 'streaming_subscribed_at';
  static const _kAudios = 'ondemand_audio_credits';
  static const _kVideos = 'plan_video_credits';
  static const _kTrialStart = 'streaming_trial_started_at';

  PlanNotifier() : super(const PlanState(isLoading: true)) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final planName = prefs.getString(_kPlan) ?? 'none';
    final plan = PlanType.values.firstWhere(
      (p) => p.name == planName,
      orElse: () => PlanType.none,
    );
    final sinceRaw = prefs.getString(_kSince);
    var trialRaw = prefs.getString(_kTrialStart);
    if (trialRaw == null) {
      trialRaw = DateTime.now().toIso8601String();
      await prefs.setString(_kTrialStart, trialRaw);
    }
    state = PlanState(
      plan: plan,
      subscribedAt: sinceRaw != null ? DateTime.tryParse(sinceRaw) : null,
      trialStartedAt: DateTime.tryParse(trialRaw),
      audioCredits: prefs.getInt(_kAudios) ?? 0,
      videoCredits: prefs.getInt(_kVideos) ?? 0,
    );
  }

  Future<void> activatePlan(PlanType plan) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    await prefs.setString(_kPlan, plan.name);
    await prefs.setString(_kSince, now.toIso8601String());
    state = state.copyWith(plan: plan, subscribedAt: now);
  }

  Future<void> addAudioCredit([int amount = 1]) async {
    final v = state.audioCredits + amount;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kAudios, v);
    state = state.copyWith(audioCredits: v);
  }

  Future<bool> consumeAudio() async {
    if (!state.canDownloadAudio) return false;
    final v = state.audioCredits - 1;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kAudios, v);
    state = state.copyWith(audioCredits: v);
    return true;
  }

  Future<void> addVideoCredit([int amount = 1]) async {
    final v = state.videoCredits + amount;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kVideos, v);
    state = state.copyWith(videoCredits: v);
  }

  Future<bool> consumeVideo() async {
    if (!state.canGenerateVideo) return false;
    final v = state.videoCredits - 1;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kVideos, v);
    state = state.copyWith(videoCredits: v);
    return true;
  }

  Future<void> refundVideo() => addVideoCredit(1);
}

final planProvider = StateNotifierProvider<PlanNotifier, PlanState>(
  (ref) => PlanNotifier(),
);
