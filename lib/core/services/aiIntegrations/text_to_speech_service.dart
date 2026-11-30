import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../services/ventura_service.dart';

/// Synthesizes speech through the Ventura IA (`action: text_to_speech`).
/// Ventura uses ElevenLabs internally and returns the finished audio.
///
/// Returns raw audio bytes. [provider] and [model] are kept only for
/// backwards compatibility and are not forwarded.
Future<Uint8List> generateSpeech(
  String provider,
  String model,
  String input, {
  String? voice,
  Map<String, dynamic> parameters = const {},
}) async {
  final result = await VenturaService.instance.run(VenturaAction.textToSpeech, {
    'text': input,
    if (voice != null) 'voice': voice,
    ...parameters,
  });

  final b64 = result.raw['audio_base64'] ?? result.raw['audioBase64'];
  if (b64 is String && b64.isNotEmpty) {
    return base64Decode(b64);
  }

  final url = result.audioUrl;
  if (url == null || url.isEmpty) {
    throw const VenturaException('A Ventura não retornou o áudio da narração.');
  }
  final res = await Dio().get<List<int>>(
    url,
    options: Options(responseType: ResponseType.bytes),
  );
  return Uint8List.fromList(res.data ?? const <int>[]);
}
