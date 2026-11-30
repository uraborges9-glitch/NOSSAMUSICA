import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import './ventura_service.dart';

/// Thrown when an audio upload to Supabase Storage fails.
class AudioUploadException implements Exception {
  final String message;
  AudioUploadException(this.message);

  @override
  String toString() => message;
}

/// Uploads audio bytes to Supabase Storage and returns a public URL.
class AudioUploadService {
  AudioUploadService._();
  static final AudioUploadService instance = AudioUploadService._();

  static const String bucket = 'product-media';
  static const String folder = 'professional-audio';

  /// Max accepted size: 50 MB (matches bucket limit).
  static const int maxBytes = 50 * 1024 * 1024;

  /// Validity of generated signed URLs (2 hours).
  static const int signedUrlSeconds = 2 * 60 * 60;

  /// Returns a URL that the video server can download WITHOUT any user
  /// session token (avoids 403 Forbidden).
  ///
  /// - Supabase Storage URLs (public, authenticated or signed): converted
  ///   to a fresh signed URL (or the public URL when the bucket is public).
  /// - Any other external URL: probed; if blocked/unreachable for anonymous
  ///   readers, the file is downloaded and re-hosted in the public bucket.
  Future<String> resolveAccessibleAudioUrl(String url) async {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw AudioUploadException('A URL do áudio é inválida.');
    }

    final storageRef = _parseSupabaseStorageUrl(uri);
    if (storageRef != null) {
      final (srcBucket, objectPath) = storageRef;
      // Our own public bucket: the public URL is already readable by the GPU
      // server without any token, so no signing/probing is needed.
      if (srcBucket == bucket && trimmed.contains('/object/public/')) {
        return trimmed;
      }
      try {
        final storage = Supabase.instance.client.storage.from(srcBucket);
        final signed = await storage.createSignedUrl(
          objectPath,
          signedUrlSeconds,
        );
        debugPrint(
          '[AudioUpload] URL assinada gerada para $srcBucket/$objectPath',
        );
        return signed;
      } catch (e) {
        debugPrint(
          '[AudioUpload] createSignedUrl falhou ($e). Tentando URL pública/rehost.',
        );
      }
    }

    if (await _isAnonymouslyReadable(trimmed)) {
      return trimmed;
    }
    // On web a blocked probe is usually CORS, not a real 403: the GPU server
    // reads the file server-side, so keep the original URL.
    if (kIsWeb) {
      return trimmed;
    }

    // Not readable anonymously -> download (with the user session if the
    // URL belongs to Supabase) and re-host in the public bucket.
    debugPrint(
      '[AudioUpload] URL externa bloqueada. Re-hospedando no bucket público.',
    );
    final headers = <String, String>{};
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    // Custom headers force a CORS preflight on web, so the session token is
    // only attached on native platforms.
    if (!kIsWeb && token != null && uri.host.endsWith('supabase.co')) {
      headers['Authorization'] = 'Bearer $token';
    }
    try {
      final res = await Dio().get<List<int>>(
        trimmed,
        options: Options(
          responseType: ResponseType.bytes,
          headers: headers.isEmpty ? null : headers,
          validateStatus: (s) => s != null && s < 600,
        ),
      );
      final code = res.statusCode ?? 0;
      if (code < 200 || code >= 300 || res.data == null || res.data!.isEmpty) {
        throw AudioUploadException(
          'Não foi possível ler o áudio externo (HTTP $code).',
        );
      }
      final segs = uri.pathSegments;
      final name = segs.isNotEmpty && segs.last.contains('.')
          ? Uri.decodeComponent(segs.last)
          : 'audio_externo.mp3';
      return uploadAudio(bytes: Uint8List.fromList(res.data!), fileName: name);
    } on AudioUploadException {
      rethrow;
    } catch (e) {
      throw AudioUploadException('Falha ao importar o áudio externo: $e');
    }
  }

  Future<bool> _isAnonymouslyReadable(String url) async {
    try {
      // Simple GET without custom headers (a `Range` header would trigger a
      // CORS preflight on web and a false 403). Only the status is needed.
      final res = await Dio().get<dynamic>(
        url,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: kIsWeb ? null : const Duration(seconds: 15),
          validateStatus: (s) => s != null && s < 600,
        ),
      );
      final code = res.statusCode ?? 0;
      debugPrint('[AudioUpload] Sonda anônima: HTTP $code');
      return code >= 200 && code < 300;
    } catch (e) {
      debugPrint('[AudioUpload] Sonda anônima falhou: $e');
      return false;
    }
  }

  /// Extracts (bucket, objectPath) from a Supabase Storage URL.
  (String, String)? _parseSupabaseStorageUrl(Uri uri) {
    final supabaseUrl = const String.fromEnvironment('SUPABASE_URL');
    final supabaseHost = Uri.tryParse(supabaseUrl)?.host ?? '';
    if (supabaseHost.isEmpty || uri.host != supabaseHost) return null;
    final segs = uri.pathSegments;
    final objIdx = segs.indexOf('object');
    if (objIdx < 0 || segs.length < objIdx + 4) return null;
    // /storage/v1/object/(public|sign|authenticated)/<bucket>/<path...>
    final bucketName = segs[objIdx + 2];
    final path = segs.sublist(objIdx + 3).join('/');
    if (bucketName.isEmpty || path.isEmpty) return null;
    return (bucketName, Uri.decodeComponent(path));
  }

  /// Uploads [bytes] and returns the public URL of the stored audio.
  Future<String> uploadAudio({
    required Uint8List bytes,
    required String fileName,
  }) {
    return uploadMedia(bytes: bytes, fileName: fileName, folder: folder);
  }

  /// Uploads any media (audio, image, video) to the public bucket and
  /// returns its public URL. The file name is sanitized first.
  Future<String> uploadMedia({
    required Uint8List bytes,
    required String fileName,
    String folder = AudioUploadService.folder,
  }) async {
    debugPrint(
      '[AudioUpload] Início: arquivo="$fileName" tamanho=${bytes.length} bytes',
    );

    if (bytes.isEmpty) {
      throw AudioUploadException('O arquivo está vazio.');
    }
    if (bytes.length > maxBytes) {
      throw AudioUploadException('Arquivo muito grande. O limite é 50 MB.');
    }

    final ext = _extension(fileName);
    final safeName = _sanitize(fileName);
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}_$safeName';
    final mime = _mimeType(ext);

    try {
      final storage = Supabase.instance.client.storage.from(bucket);
      await storage
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: mime, upsert: false),
          )
          .timeout(
            VenturaService.requestTimeout,
            onTimeout: () => throw AudioUploadException(
              'O envio do áudio excedeu 3 minutos. Tente novamente.',
            ),
          );
      final publicUrl = storage.getPublicUrl(path);
      debugPrint('[AudioUpload] Sucesso: $publicUrl (mime=$mime)');
      if (publicUrl.isEmpty) {
        throw AudioUploadException(
          'Upload concluído mas a URL pública não foi gerada.',
        );
      }
      return publicUrl;
    } on StorageException catch (e) {
      debugPrint(
        '[AudioUpload] StorageException status=${e.statusCode} msg=${e.message}',
      );
      throw AudioUploadException(
        'Falha no upload (${e.statusCode ?? '-'}): ${e.message}',
      );
    } on AudioUploadException {
      rethrow;
    } catch (e) {
      debugPrint('[AudioUpload] Erro inesperado: $e');
      throw AudioUploadException('Falha no upload: $e');
    }
  }

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    return dot >= 0 ? name.substring(dot + 1).toLowerCase() : 'mp3';
  }

  String _sanitize(String name) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot + 1) : 'mp3';

    String clean(String input) {
      const from = 'àáâãäåèéêëìíîïòóôõöùúûüçñýÿÀÁÂÃÄÅÈÉÊËÌÍÎÏÒÓÔÕÖÙÚÛÜÇÑÝ';
      const to = 'aaaaaaeeeeiiiiooooouuuucnyyAAAAAAEEEEIIIIOOOOOUUUUCNY';
      final buf = StringBuffer();
      for (final ch in input.split('')) {
        final i = from.indexOf(ch);
        buf.write(i >= 0 ? to[i] : ch);
      }
      return buf
          .toString()
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
          .replaceAll(RegExp(r'_+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
    }

    var safeBase = clean(base);
    if (safeBase.isEmpty) safeBase = 'audio';
    if (safeBase.length > 60) safeBase = safeBase.substring(0, 60);
    var safeExt = clean(ext).toLowerCase();
    if (safeExt.isEmpty) safeExt = 'mp3';
    return '$safeBase.$safeExt';
  }

  String _mimeType(String ext) {
    switch (ext) {
      case 'wav':
        return 'audio/wav';
      case 'm4a':
        return 'audio/mp4';
      case 'aac':
        return 'audio/aac';
      case 'ogg':
        return 'audio/ogg';
      case 'flac':
        return 'audio/flac';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'mp4':
        return 'video/mp4';
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case 'mp3':
      default:
        return 'audio/mpeg';
    }
  }
}
