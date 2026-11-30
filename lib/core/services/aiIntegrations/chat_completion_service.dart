import 'dart:async';

import '../../../services/ventura_service.dart';

String _extractText(VenturaResult r) {
  final t = (r.text ?? '').trim();
  if (t.isNotEmpty) return t;
  final raw = r.raw;
  final choices = raw['choices'];
  if (choices is List && choices.isNotEmpty && choices.first is Map) {
    final msg = (choices.first as Map)['message'];
    if (msg is Map && msg['content'] != null) {
      return msg['content'].toString().trim();
    }
  }
  return '';
}

/// Chat / lyrics / text generation delivered by the Ventura IA
/// (`action: generate_lyrics`). Ventura talks to OpenAI internally.
///
/// Returns an OpenAI-shaped map (`choices[0].message.content`) so existing
/// callers keep working. [provider] and [model] are accepted only for
/// backwards compatibility and are NOT forwarded.
Future<Map<String, dynamic>> getChatCompletion(
  String provider,
  String model,
  List<Map<String, dynamic>> messages, {
  Map<String, dynamic> parameters = const {},
}) async {
  final params = <String, dynamic>{'messages': messages, ...parameters};
  // Consolidated prompt from the conversation, in case the route requires it.
  if ((params['prompt'] ?? '').toString().trim().isEmpty) {
    final consolidated = messages
        .map((m) => (m['content'] ?? '').toString().trim())
        .where((c) => c.isNotEmpty)
        .join('\n\n');
    if (consolidated.isEmpty) {
      throw const VenturaException(
        'O prompt está vazio. Informe o conteúdo antes de gerar.',
      );
    }
    params['prompt'] = consolidated;
  }
  final result = await VenturaService.instance.run(
    VenturaAction.generateLyrics,
    params,
  );
  final text = _extractText(result);
  return {
    'choices': [
      {
        'index': 0,
        'message': {'role': 'assistant', 'content': text},
        'finish_reason': 'stop',
      },
    ],
    'content': text,
  };
}

/// Streaming-compatible variant. Ventura delivers the finished text, which is
/// emitted as a single OpenAI-style `delta.content` chunk.
Future<void> getStreamingChatCompletion(
  String provider,
  String model,
  List<Map<String, dynamic>> messages, {
  required void Function(Map<String, dynamic> chunk) onChunk,
  required void Function() onComplete,
  required void Function(Exception error) onError,
  Map<String, dynamic> parameters = const {},
}) async {
  try {
    final res = await getChatCompletion(
      provider,
      model,
      messages,
      parameters: parameters,
    );
    final text = (res['content'] ?? '').toString();
    if (text.isNotEmpty) {
      onChunk({
        'choices': [
          {
            'delta': {'content': text},
          },
        ],
      });
    }
    onComplete();
  } catch (error) {
    onError(error is Exception ? error : Exception(error.toString()));
  }
}
