import 'dart:convert';

import '../../../services/ventura_service.dart';

/// Generates a scenario image through the Ventura IA
/// (`action: generate_image`). Returns an OpenAI-shaped map
/// (`data[0].b64_json`) so existing callers keep working.
Future<Map<String, dynamic>> generateImage(
  String provider,
  String model,
  String prompt, {
  Map<String, dynamic> parameters = const {},
}) async {
  final result = await VenturaService.instance.run(
    VenturaAction.generateImage,
    {'prompt': prompt, ...parameters},
  );
  final b64 = result.imageBase64;
  if (b64 == null || b64.isEmpty) {
    throw const VenturaException('A Ventura não retornou a imagem do cenário.');
  }
  // Validate that it is decodable base64 before handing it to the UI.
  base64Decode(b64);
  return {
    'data': [
      {'b64_json': b64},
    ],
  };
}
