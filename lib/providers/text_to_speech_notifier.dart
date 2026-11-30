import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/aiIntegrations/text_to_speech_service.dart';

class TextToSpeechConfig {
  final String provider;
  final String model;

  const TextToSpeechConfig({required this.provider, required this.model});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextToSpeechConfig &&
          provider == other.provider &&
          model == other.model;

  @override
  int get hashCode => provider.hashCode ^ model.hashCode;
}

class TextToSpeechState {
  final Uint8List? audioBytes;
  final bool isLoading;
  final Exception? error;

  const TextToSpeechState({
    this.audioBytes,
    this.isLoading = false,
    this.error,
  });

  TextToSpeechState copyWith({
    Uint8List? audioBytes,
    bool? isLoading,
    Exception? error,
    bool clearError = false,
    bool clearAudio = false,
  }) {
    return TextToSpeechState(
      audioBytes: clearAudio ? null : (audioBytes ?? this.audioBytes),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class TextToSpeechNotifier extends StateNotifier<TextToSpeechState> {
  final String provider;
  final String model;

  TextToSpeechNotifier({required this.provider, required this.model})
    : super(const TextToSpeechState());

  Future<Uint8List?> speak(
    String input, {
    String? voice,
    Map<String, dynamic> parameters = const {},
  }) async {
    state = const TextToSpeechState(isLoading: true);
    try {
      final bytes = await generateSpeech(
        provider,
        model,
        input,
        voice: voice,
        parameters: parameters,
      );
      state = TextToSpeechState(audioBytes: bytes, isLoading: false);
      return bytes;
    } catch (error) {
      state = TextToSpeechState(
        error: error is Exception ? error : Exception(error.toString()),
        isLoading: false,
      );
      return null;
    }
  }

  void clearAudio() => state = const TextToSpeechState();
}

final textToSpeechNotifierProvider =
    StateNotifierProvider.family<
      TextToSpeechNotifier,
      TextToSpeechState,
      TextToSpeechConfig
    >(
      (ref, config) =>
          TextToSpeechNotifier(provider: config.provider, model: config.model),
    );
