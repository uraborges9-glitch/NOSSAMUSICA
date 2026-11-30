import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/services/aiIntegrations/chat_completion_service.dart';
import './custom_gpu_service.dart';

/// A family photo with its role label (Pai, Mãe, Irmãos, Filhos, Netos).
class FamilyPhoto {
  final Uint8List bytes;
  final String fileName;
  String role;
  String? url;

  FamilyPhoto({
    required this.bytes,
    required this.fileName,
    required this.role,
    this.url,
  });
}

/// Result of the "Filme da Sua História" pipeline.
class FilmeHistoriaResult {
  final String script;
  final String videoUrl;
  final String? audioUrl;

  const FilmeHistoriaResult({
    required this.script,
    required this.videoUrl,
    this.audioUrl,
  });
}

/// Orchestrates: LLM documentary script -> family photo upload -> GPU render.
class FilmeHistoriaService {
  FilmeHistoriaService._();
  static final FilmeHistoriaService instance = FilmeHistoriaService._();

  static const List<String> roles = ['Pai', 'Mãe', 'Irmãos', 'Filhos', 'Netos'];

  /// Structures the story into a documentary script with period markers
  /// (e.g. "Cuiabá, MT - Anos 1960"). The text is written by the Ventura IA.
  Future<String> buildDocumentaryScript({
    required String story,
    required String era,
    required String location,
    required List<String> roleLabels,
  }) async {
    const system =
        'Você é um roteirista de documentários biográficos em português do Brasil. '
        'Transforme a história do cliente em um ROTEIRO DOCUMENTAL dividido em cenas numeradas. '
        'Cada cena DEVE começar com uma marcação visual de época em uma linha própria, '
        'no formato exato: [MARCAÇÃO: Cidade, UF - Anos 19X0], seguida de "NARRAÇÃO:" '
        'e de "IMAGEM:" descrevendo a ambientação visual (restauração de fotos antigas, '
        'cores, figurino, cenário) e quais familiares aparecem. '
        'Use SOMENTE fatos presentes na história. Finalize com uma cena de encerramento emotiva. '
        'Não use markdown além do formato pedido.';

    final user =
        '''ÉPOCA: ${era.trim().isEmpty ? 'não informada' : era.trim()}
LOCALIZAÇÃO: ${location.trim().isEmpty ? 'não informada' : location.trim()}
FAMILIARES COM FOTO: ${roleLabels.isEmpty ? 'nenhum' : roleLabels.join(', ')}

HISTÓRIA:
${story.trim()}''';

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': system},
      {'role': 'user', 'content': user},
    ];

    Object? lastError;

    try {
      final res = await getChatCompletion(
        'VENTURA',
        'ventura',
        messages,
        parameters: {'max_tokens': 1800},
      );
      final text = _extract(res);
      if (text.isNotEmpty) return text;
    } catch (e) {
      lastError = e;
      debugPrint('[Filme] Ventura falhou: $e');
    }

    throw PipelineException(
      PipelineStep.gpuServer,
      'Não foi possível estruturar o roteiro: ${lastError ?? 'resposta vazia'}',
    );
  }

  String _extract(Map<String, dynamic> res) {
    try {
      final choices = res['choices'] as List?;
      final content = choices?.first?['message']?['content'];
      return (content ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  /// Uploads the photos (in batches of 10), sends script + labeled photos to
  /// the custom GPU server and returns the final MP4.
  Future<FilmeHistoriaResult> generateFilm({
    required String title,
    required String script,
    required String era,
    required String location,
    required List<FamilyPhoto> photos,
    String? storyAudioUrl,
    void Function(String status)? onStatus,
  }) async {
    if (!CustomGpuService.isConfigured) {
      throw PipelineException(
        PipelineStep.gpuServer,
        CustomGpuService.notConfiguredMessage,
      );
    }

    final batches = CustomGpuService.toBatches<FamilyPhoto>(photos);
    var uploaded = 0;
    for (final batch in batches) {
      for (final p in batch) {
        uploaded++;
        onStatus?.call('Enviando foto $uploaded de ${photos.length}...');
        if (p.url == null) {
          try {
            p.url = await CustomGpuService.instance.uploadFamilyPhoto(
              bytes: p.bytes,
              fileName: p.fileName,
            );
          } on DioException catch (e) {
            throw PipelineException(
              PipelineStep.audioUpload,
              'Falha ao enviar foto ${p.fileName}: ${e.message}',
            );
          } catch (e) {
            throw PipelineException(
              PipelineStep.audioUpload,
              'Falha ao enviar foto ${p.fileName}: $e',
            );
          }
        }
      }
    }

    final result = await CustomGpuService.instance.generateFilm(
      title: title,
      script: script,
      era: era,
      location: location,
      familyMedia: [
        for (final p in photos) {'url': p.url, 'role': p.role, 'type': 'photo'},
      ],
      storyAudioUrl: storyAudioUrl,
      onStatusUpdate: onStatus,
    );

    final remote = result.videoUrl;
    if (remote == null) {
      throw PipelineException(
        PipelineStep.videoRender,
        'A Ventura IA concluiu, mas não entregou o MP4 final.',
      );
    }

    onStatus?.call('Salvando o filme...');
    final saved = await CustomGpuService.instance.saveFinalMediaToSupabase(
      remoteUrl: remote,
      fileName: 'filme_${DateTime.now().millisecondsSinceEpoch}.mp4',
    );

    return FilmeHistoriaResult(
      script: script,
      videoUrl: saved,
      audioUrl: result.audioUrl,
    );
  }
}
