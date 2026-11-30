import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Thrown when a request to the Ventura IA API cannot be completed.
class VenturaException implements Exception {
  final String message;
  final int? statusCode;
  final bool notConfigured;

  const VenturaException(
    this.message, {
    this.statusCode,
    this.notConfigured = false,
  });

  @override
  String toString() => message;
}

/// Normalized product returned by Ventura (every field is optional because
/// each action returns a different finished product).
class VenturaResult {
  final String action;
  final String? jobId;
  final String status;
  final String? text;
  final String? audioUrl;
  final String? videoUrl;
  final String? imageUrl;
  final String? imageBase64;
  final String? voiceId;
  final String? avatarId;
  final Map<String, dynamic> raw;

  const VenturaResult({
    required this.action,
    required this.status,
    required this.raw,
    this.jobId,
    this.text,
    this.audioUrl,
    this.videoUrl,
    this.imageUrl,
    this.imageBase64,
    this.voiceId,
    this.avatarId,
  });

  bool get isCompleted => const [
    'completed',
    'complete',
    'done',
    'succeeded',
    'success',
    'ready',
  ].contains(status);

  bool get isFailed =>
      const ['failed', 'error', 'cancelled', 'canceled'].contains(status);
}

/// Ventura action names accepted by the single orchestration endpoint.
class VenturaAction {
  VenturaAction._();
  static const generateLyrics = 'generate_lyrics';
  static const generateAudio = 'generate_audio';
  static const generateVideo = 'generate_video';
  static const refineVideo = 'refine_video';
  static const cloneVoice = 'clone_voice';
  static const cloneAvatar = 'clone_avatar';
  static const textToSpeech = 'text_to_speech';
  static const generateImage = 'generate_image';
  static const getStatus = 'get_status';
  static const listAvatars = 'list_avatars';
}

/// Avatar item from the static list kept by the Ventura IA backend.
class VenturaAvatar {
  final String id;
  final String name;
  final String? previewUrl;

  const VenturaAvatar({required this.id, required this.name, this.previewUrl});
}

/// Finished social clip (40s, vertical 9:16) plus its promotional caption.
class VenturaSocialClip {
  final String videoUrl;
  final String caption;
  final Map<String, dynamic> raw;

  const VenturaSocialClip({
    required this.videoUrl,
    required this.caption,
    required this.raw,
  });
}

/// The ONLY gateway of the app to every AI capability.
///
/// The app sends a single `POST` carrying `{ "action": ..., "params": {...} }`
/// to the Ventura IA backend. Ventura routes internally to OpenAI (lyrics),
/// ElevenLabs (voice cloning, music, audio, avatar) and HeyGen (video /
/// scenes) and returns the finished product to the app. The app never calls
/// those providers directly.
class VenturaService {
  VenturaService._();
  static final VenturaService instance = VenturaService._();

  static const String _urlRaw = String.fromEnvironment('VENTURA_API_URL');
  static const String _keyRaw = String.fromEnvironment('VENTURA_API_KEY');
  static const String _routeRaw = String.fromEnvironment(
    'VENTURA_API_ROUTE',
    defaultValue: '/api/ventura/integration/generate',
  );

  // Per-endpoint URLs issued by Ventura IA (keys of env.json).
  static const String _urlChat = String.fromEnvironment('url_chat');
  static const String _urlGenerate = String.fromEnvironment('url_generate');
  static const String _urlSpeech = String.fromEnvironment('url_speech');
  static const String _urlLeads = String.fromEnvironment('url_leads');
  static const String _urlStatus = String.fromEnvironment('url_status');
  static const String _brandRaw = String.fromEnvironment('brand');
  // env.json stores the brand ("musica") under the key `ventura_chat`.
  static const String _brandFromChatKey = String.fromEnvironment(
    'ventura_chat',
  );

  /// Cleans only the edges of the key (spaces, quotes, an accidental
  /// "Bearer " prefix). The inside of the key is never altered.
  static String _cleanKey(String raw) {
    var k = raw.trim();
    if (k.length >= 2 &&
        ((k.startsWith('"') && k.endsWith('"')) ||
            (k.startsWith("'") && k.endsWith("'")))) {
      k = k.substring(1, k.length - 1).trim();
    }
    if (k.toLowerCase().startsWith('bearer ')) {
      k = k.substring(7).trim();
    }
    return k;
  }

  static String get _apiKey => _cleanKey(_keyRaw);

  static String get brand {
    final b = _brandRaw.trim();
    if (b.isNotEmpty) return b;
    final c = _brandFromChatKey.trim();
    if (c.isNotEmpty && !_validUrl(c)) return c;
    return 'musica';
  }

  static String _stripSlash(String s) {
    var v = s.trim();
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }

  static bool _validUrl(String s) {
    final uri = Uri.tryParse(s.trim());
    return uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// Endpoint for a given action, taken from the url_* keys of env.json.
  static String _endpointFor(String action) {
    switch (action) {
      case VenturaAction.getStatus:
        return _urlStatus.trim().isNotEmpty ? _urlStatus : _urlGenerate;
      case VenturaAction.textToSpeech:
      case VenturaAction.cloneVoice:
        return _urlSpeech.trim().isNotEmpty ? _urlSpeech : _urlGenerate;
      case VenturaAction.generateLyrics:
        return _urlGenerate.trim().isNotEmpty ? _urlGenerate : _urlChat;
      default:
        return _urlGenerate.trim().isNotEmpty ? _urlGenerate : _urlChat;
    }
  }

  /// Route actually used: never empty (falls back to the default Ventura route).
  static String get _route {
    var r = _routeRaw.trim();
    if (r.isEmpty) r = '/api/ventura/integration/generate';
    return r.startsWith('/') ? r : '/$r';
  }

  /// Candidate endpoints, in order. Dedicated url_* endpoints come first; the
  /// VENTURA_API_URL base + route is used when they are not provided.
  static List<String> _candidateUrlsFor(String action) {
    final result = <String>[];
    void addExact(String raw) {
      final b = _stripSlash(raw);
      if (b.isEmpty || !_validUrl(b)) return;
      if (!result.contains(b)) result.add(b);
    }

    void addBase(String base) {
      final b = _stripSlash(base);
      if (b.isEmpty || !_validUrl(b)) return;
      final uri = Uri.parse(b);
      final hasPath = uri.path.isNotEmpty && uri.path != '/';
      final full = hasPath ? b : '$b$_route';
      if (!result.contains(full)) result.add(full);
    }

    addExact(_endpointFor(action));
    if (action != VenturaAction.getStatus) addExact(_urlChat);
    addBase(_urlRaw);
    return result;
  }

  static bool get _hasDedicatedEndpoints =>
      _validUrl(_urlGenerate) || _validUrl(_urlChat);

  static String get _url {
    final c = _candidateUrlsFor(VenturaAction.generateLyrics);
    return c.isEmpty ? '' : c.first;
  }

  /// Base address currently in use (for diagnostics; never includes the key).
  static String get activeUrl => _url;

  static bool get isConfigured {
    if (_apiKey.isEmpty) return false;
    if (!_hasDedicatedEndpoints && !_validUrl(_url)) return false;
    final k = _apiKey.toLowerCase();
    return !(k.contains('your-') || k.contains('placeholder'));
  }

  static const String notConfiguredMessage =
      'A API da Ventura não está configurada. Defina VENTURA_API_KEY e as '
      'URLs url_generate / url_chat / url_status (ou VENTURA_API_URL) no env.json.';

  /// Timeout (3 minutes / 180 s) shared by every Ventura request, audio
  /// upload and Edge Function call, so long jobs don't drop prematurely.
  static const Duration requestTimeout = Duration(seconds: 180);

  Dio _dio({Duration? receiveTimeout, int authStyle = 0}) => Dio(
    BaseOptions(
      connectTimeout: requestTimeout,
      sendTimeout: kIsWeb ? null : requestTimeout,
      receiveTimeout: receiveTimeout ?? requestTimeout,
      responseType: ResponseType.json,
      followRedirects: true,
      maxRedirects: 5,
      validateStatus: (s) => s != null && s >= 200 && s < 300,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        ..._authHeaders(authStyle),
      },
    ),
  );

  /// 0 = Authorization: Bearer only (lightest CORS preflight)
  /// 1 = x-api-key only
  /// 2 = Authorization: Bearer + x-api-key + X-Ventura-Key
  static Map<String, String> _authHeaders(int style) {
    final brandHeader = {'x-brand': brand};
    switch (style) {
      case 1:
        return {'x-api-key': _apiKey, ...brandHeader};
      case 2:
        return {
          'Authorization': 'Bearer $_apiKey',
          'x-api-key': _apiKey,
          'X-Ventura-Key': _apiKey,
          ...brandHeader,
        };
      default:
        return {'Authorization': 'Bearer $_apiKey', ...brandHeader};
    }
  }

  static bool _isCheckpointBody(dynamic data) {
    if (data is! String) return false;
    final t = data.toLowerCase();
    return t.contains('vercel security checkpoint') ||
        t.contains("we're verifying your browser");
  }

  VenturaException _toException(Object error) {
    if (error is VenturaException) return error;
    if (error is DioException) {
      final code = error.response?.statusCode;
      final data = error.response?.data;
      final fullUrl = error.requestOptions.uri.toString();
      final method = error.requestOptions.method;
      if (_isCheckpointBody(data)) {
        return VenturaException(
          'O servidor da Ventura bloqueou a requisição com o Vercel Security '
          'Checkpoint (HTTP ${code ?? 429}) em $method $fullUrl. Peça à '
          'Ventura para liberar essa rota no firewall e permitir CORS para '
          'este domínio.',
          statusCode: code,
        );
      }
      var reason = '';
      if (data is Map) {
        reason = (data['error'] ?? data['detail'] ?? data['message'] ?? '')
            .toString();
        if (reason.isEmpty) reason = jsonEncode(data);
      } else if (data is String && !data.toLowerCase().contains('<html')) {
        reason = data.trim();
      }
      if (code == 401 || code == 403) {
        return VenturaException(
          'A Ventura recusou a chave de acesso (HTTP $code'
          '${reason.isEmpty ? '' : ' - $reason'}). '
          'Requisição: $method $fullUrl. Brand: "$brand".',
          statusCode: code,
        );
      }
      if (code == 429) {
        return VenturaException(
          'Limite de uso da Ventura atingido (HTTP 429) em $method $fullUrl'
          '${reason.isEmpty ? '' : ' - $reason'}.',
          statusCode: code,
        );
      }
      if (code != null) {
        return VenturaException(
          'A Ventura respondeu HTTP $code${reason.isEmpty ? '' : ': $reason'} '
          '($method $fullUrl)',
          statusCode: code,
        );
      }
      final corsHint = kIsWeb && error.type == DioExceptionType.connectionError
          ? ' Possível bloqueio de CORS/OPTIONS: o servidor precisa responder '
                'ao preflight OPTIONS com Access-Control-Allow-Origin, '
                'Access-Control-Allow-Methods (POST, OPTIONS) e '
                'Access-Control-Allow-Headers (authorization, content-type).'
          : '';
      final detail = (error.message ?? error.error?.toString() ?? '').trim();
      return VenturaException(
        'Não foi possível alcançar a Ventura (${error.type.name}) em '
        '$method $fullUrl.${detail.isEmpty ? '' : ' Detalhe: $detail.'}'
        '$corsHint',
      );
    }
    return VenturaException(error.toString());
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      final t = data.trim();
      if (t.startsWith('{')) {
        try {
          final d = jsonDecode(t);
          if (d is Map) return Map<String, dynamic>.from(d);
        } catch (_) {}
      }
      return {'text': data};
    }
    return <String, dynamic>{};
  }

  /// Looks a key up at the top level and inside `data` / `result` / `output`.
  dynamic _find(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v != null && v.toString().trim().isNotEmpty) return v;
    }
    for (final wrap in const ['data', 'result', 'output']) {
      final inner = m[wrap];
      if (inner is Map) {
        final found = _find(Map<String, dynamic>.from(inner), keys);
        if (found != null) return found;
      }
    }
    return null;
  }

  VenturaResult _parse(String action, Map<String, dynamic> m) {
    final status = (_find(m, ['status', 'state']) ?? 'completed')
        .toString()
        .toLowerCase();
    final text = _find(m, ['lyrics', 'text', 'content', 'letra']);
    return VenturaResult(
      action: action,
      status: status,
      jobId: _find(m, ['job_id', 'jobId', 'task_id', 'id'])?.toString(),
      text: text?.toString(),
      audioUrl: _find(m, ['audio_url', 'audioUrl', 'audio'])?.toString(),
      videoUrl: _find(m, ['video_url', 'videoUrl', 'video'])?.toString(),
      imageUrl: _find(m, ['image_url', 'imageUrl'])?.toString(),
      imageBase64: _find(m, [
        'image_base64',
        'b64_json',
        'imageBase64',
      ])?.toString(),
      voiceId: _find(m, ['voice_id', 'voiceId'])?.toString(),
      avatarId: _find(m, ['avatar_id', 'avatarId'])?.toString(),
      raw: m,
    );
  }

  /// Single POST to Ventura. Returns the parsed product (may still be
  /// `processing` for long jobs; use [run] to wait for completion).
  Future<VenturaResult> send(
    String action,
    Map<String, dynamic> params, {
    Duration? receiveTimeout,
  }) async {
    if (!isConfigured) {
      throw const VenturaException(notConfiguredMessage, notConfigured: true);
    }
    try {
      final safeParams = action == VenturaAction.generateLyrics
          ? _prepareLyricsParams(params)
          : params;
      final body = {
        'brand': brand,
        'action': action,
        'params': safeParams,
        ...safeParams,
        'message': _buildMessage(action, safeParams),
      };
      final urls = _candidateUrlsFor(action);
      if (urls.isEmpty) {
        throw const VenturaException(
          'Nenhuma URL válida da Ventura foi montada. Verifique '
          'VENTURA_API_URL (e VENTURA_API_ROUTE) no env.json.',
          notConfigured: true,
        );
      }
      Object? lastError;
      final attempts = <String>[];
      for (var i = 0; i < urls.length; i++) {
        try {
          DioException? authError;
          Response<dynamic>? res;
          // Try Bearer first; on 401/403 retry with the other header styles.
          for (var style = 0; style < 3; style++) {
            try {
              res = await _dio(
                receiveTimeout: receiveTimeout,
                authStyle: style,
              ).post<dynamic>(urls[i], data: body);
              authError = null;
              break;
            } on DioException catch (e) {
              final c = e.response?.statusCode;
              attempts.add(
                '${Uri.parse(urls[i]).path} [estilo $style] -> ${c ?? e.type.name}',
              );
              if (c == 401 || c == 403) {
                authError = e;
                continue;
              }
              rethrow;
            }
          }
          if (res == null) throw authError!;
          if (_isCheckpointBody(res.data)) {
            throw VenturaException(
              'O servidor da Ventura respondeu com o Vercel Security '
              'Checkpoint em ${Uri.parse(urls[i]).path}.',
              statusCode: res.statusCode,
            );
          }
          return _parse(action, _asMap(res.data));
        } on DioException catch (e) {
          lastError = e;
          final code = e.response?.statusCode;
          // 401/403 on one candidate route may only mean that route is
          // guarded by a different middleware, so try the next candidate.
          final tryNext =
              code == 401 ||
              code == 403 ||
              code == 404 ||
              code == 405 ||
              e.type == DioExceptionType.connectionError;
          if (!tryNext || i == urls.length - 1) {
            if ((code == 401 || code == 403) && attempts.isNotEmpty) {
              throw VenturaException(
                'A Ventura recusou a chave (HTTP $code). Tentativas: '
                '${attempts.join(' | ')}. Brand enviado: "$brand". '
                'Verifique no projeto Ventura IA se a VENTURA_API_KEY de '
                'PRODUÇÃO (não só a de staging) está ativa, não expirou e '
                'vale para este brand.',
                statusCode: code,
              );
            }
            rethrow;
          }
        }
      }
      throw lastError ?? const VenturaException(notConfiguredMessage);
    } catch (e) {
      throw _toException(e);
    }
  }

  /// Builds the explicit lyrics payload: `story`, `scenario` and a
  /// consolidated, structured `prompt`. Throws before any request is fired
  /// when story or scenario are empty (avoids HTTP 400 "missing prompt").
  static Map<String, dynamic> _prepareLyricsParams(
    Map<String, dynamic> params,
  ) {
    String clean(dynamic v) {
      final s = (v ?? '').toString().trim();
      return s.toLowerCase() == 'null' || s.toLowerCase() == 'undefined'
          ? ''
          : s;
    }

    final existingPrompt = clean(params['prompt']);
    final strict = params['require_story_scenario'] == true;
    final story = clean(params['story'] ?? params['historia']);
    final scenario = clean(
      params['scenario'] ?? params['cenario'] ?? params['visual_scenario'],
    );

    if (strict) {
      if (story.isEmpty) {
        throw const VenturaException(
          'A história está vazia. Conte sua história antes de gerar a letra.',
        );
      }
      if (scenario.isEmpty) {
        throw const VenturaException(
          'O cenário está vazio. Preencha o "Cenário Visual" antes de gerar a letra.',
        );
      }
    }

    final out = Map<String, dynamic>.from(params)
      ..remove('require_story_scenario');

    if (story.isNotEmpty && scenario.isNotEmpty) {
      final style = clean(params['style'] ?? params['estilo']);
      final tone = clean(params['tone'] ?? params['tom']);
      final structured = StringBuffer()
        ..writeln(
          'Crie a letra de uma música em português do Brasil com base nos '
          'dados abaixo.',
        )
        ..writeln()
        ..writeln('CENÁRIO:')
        ..writeln(scenario)
        ..writeln()
        ..writeln('HISTÓRIA:')
        ..writeln(story);
      if (style.isNotEmpty) structured.writeln('\nESTILO MUSICAL: $style');
      if (tone.isNotEmpty) structured.writeln('TOM: $tone');
      if (existingPrompt.isNotEmpty) {
        structured.writeln('\nINSTRUÇÕES ADICIONAIS:\n$existingPrompt');
      }
      out['story'] = story;
      out['scenario'] = scenario;
      out['historia'] = story;
      out['cenario'] = scenario;
      out['prompt'] = structured.toString().trim();
      // Payload structure expected by Ventura IA for Nossa Música.
      out['origem'] = 'nossa_musica';
      out['etapa_atual'] = 'gerar_letra';
      out['prompts'] = {'historia_musica': story, 'cenario_video': scenario};
    } else if (existingPrompt.isNotEmpty) {
      out['prompt'] = existingPrompt;
    }

    if (clean(out['prompt']).isEmpty) {
      throw const VenturaException(
        'O prompt está vazio. Informe o conteúdo antes de gerar.',
      );
    }
    return out;
  }

  /// Builds the mandatory top-level `message` field expected by the
  /// ventura_chat route. Never returns an empty string.
  static String _buildMessage(String action, Map<String, dynamic> params) {
    String clean(dynamic v) {
      final s = (v ?? '').toString().trim();
      final l = s.toLowerCase();
      return l == 'null' || l == 'undefined' ? '' : s;
    }

    final direct = clean(params['message']);
    if (direct.isNotEmpty) return direct;
    final prompt = clean(params['prompt']);
    if (prompt.isNotEmpty) return prompt;

    final lyrics = clean(params['lyrics'] ?? params['letra']);
    final title = clean(params['title']);
    final style = clean(params['style'] ?? params['estilo']);
    if (action == VenturaAction.generateAudio && lyrics.isNotEmpty) {
      final b = StringBuffer()
        ..writeln(
          'Gere a música cantada em português do Brasil a partir da letra '
          'abaixo.',
        );
      if (title.isNotEmpty) b.writeln('TÍTULO: $title');
      if (style.isNotEmpty) b.writeln('ESTILO MUSICAL: $style');
      b
        ..writeln()
        ..writeln('LETRA:')
        ..writeln(lyrics);
      return b.toString().trim();
    }

    final text = clean(
      params['text'] ?? params['story'] ?? params['historia'] ?? lyrics,
    );
    if (text.isNotEmpty) return text;
    if (title.isNotEmpty) return title;
    return 'Ação: $action';
  }

  /// Ready-made avatar list kept by the Ventura IA backend. The app never
  /// calls HeyGen directly: it only reads this list from Ventura.
  Future<List<VenturaAvatar>> fetchAvatars() async {
    final res = await send(VenturaAction.listAvatars, {});
    dynamic list = res.raw['avatars'];
    if (list == null) {
      for (final wrap in const ['data', 'result', 'output']) {
        final inner = res.raw[wrap];
        if (inner is Map && inner['avatars'] != null) {
          list = inner['avatars'];
          break;
        }
        if (inner is List) {
          list = inner;
          break;
        }
      }
    }
    if (list is! List) return const [];
    final out = <VenturaAvatar>[];
    for (final item in list) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final id = (m['avatar_id'] ?? m['id'] ?? '').toString();
      if (id.isEmpty) continue;
      out.add(
        VenturaAvatar(
          id: id,
          name: (m['avatar_name'] ?? m['name'] ?? id).toString(),
          previewUrl:
              (m['preview_image_url'] ?? m['preview_url'] ?? m['image_url'])
                  ?.toString(),
        ),
      );
    }
    return out;
  }

  /// Sends [action] and, when Ventura answers with an async job, polls the
  /// same endpoint with `get_status` until the finished product is delivered.
  Future<VenturaResult> run(
    String action,
    Map<String, dynamic> params, {
    void Function(String status)? onStatus,
    void Function(String jobId)? onJobId,
    Duration pollInterval = const Duration(seconds: 5),
    int maxAttempts = 360,
  }) async {
    if (action == VenturaAction.generateAudio) {
      onStatus?.call('Gerando áudio com a Ventura IA...');
      return generateSpeechAudio(params);
    }
    var result = await send(action, params);
    final jobId = result.jobId;
    if (jobId != null && jobId.isNotEmpty) onJobId?.call(jobId);

    var attempts = 0;
    while (!result.isCompleted && !result.isFailed) {
      if (jobId == null || jobId.isEmpty) break;
      if (attempts++ >= maxAttempts) {
        throw const VenturaException(
          'A Ventura demorou demais para entregar o produto. Tente novamente.',
        );
      }
      onStatus?.call(_statusLabel(result.status));
      await Future<void>.delayed(pollInterval);
      result = await send(VenturaAction.getStatus, {
        'job_id': jobId,
        'task_id': jobId,
        'original_action': action,
      });
    }

    if (result.isFailed) {
      final reason = _find(result.raw, ['error', 'message', 'detail']);
      throw VenturaException(
        'A Ventura não conseguiu concluir "$action"'
        '${reason == null ? '.' : ': $reason'}',
      );
    }
    return result;
  }

  static const String _speechRouteRaw = String.fromEnvironment(
    'VENTURA_SPEECH_ROUTE',
    defaultValue: '/api/ventura/integration/speech',
  );

  /// Speech endpoint: explicit `url_speech` when it already carries the
  /// path, otherwise origin + /api/ventura/integration/speech.
  static String? _speechUrl() {
    final dedicated = _stripSlash(_urlSpeech);
    if (_validUrl(dedicated)) {
      final u = Uri.parse(dedicated);
      if (u.path.isNotEmpty && u.path != '/') return dedicated;
    }
    final origin = _clipOrigin();
    if (origin == null) return null;
    final route = _speechRouteRaw.startsWith('/')
        ? _speechRouteRaw
        : '/$_speechRouteRaw';
    return '$origin$route';
  }

  /// Audio generation through POST /api/ventura/integration/speech.
  /// Sends the `text` field, reads `audio.base64` (audio/mpeg) and surfaces
  /// `error.code` when Ventura reports a failure.
  Future<VenturaResult> generateSpeechAudio(Map<String, dynamic> params) async {
    if (!isConfigured) {
      throw const VenturaException(notConfiguredMessage, notConfigured: true);
    }
    final url = _speechUrl();
    if (url == null) {
      throw const VenturaException(
        'Endereço da Ventura IA não configurado. Defina VENTURA_API_URL no env.json.',
        notConfigured: true,
      );
    }
    final text = _buildMessage(VenturaAction.generateAudio, params).trim();
    if (text.isEmpty) {
      throw const VenturaException(
        'O texto da música está vazio. Gere a letra antes de criar o áudio.',
      );
    }
    try {
      Response<dynamic>? res;
      DioException? authError;
      for (var style = 0; style < 3; style++) {
        try {
          res = await _dio(
            authStyle: style,
          ).post<dynamic>(url, data: {'text': text, 'brand': brand});
          authError = null;
          break;
        } on DioException catch (e) {
          final c = e.response?.statusCode;
          if (c == 401 || c == 403) {
            authError = e;
            continue;
          }
          rethrow;
        }
      }
      if (res == null) throw authError!;
      if (_isCheckpointBody(res.data)) {
        throw VenturaException(
          'O servidor da Ventura respondeu com o Vercel Security Checkpoint '
          'em $url.',
          statusCode: res.statusCode,
        );
      }
      final map = _asMap(res.data);
      final err = map['error'];
      if (err != null && err.toString().trim().isNotEmpty && err != false) {
        final code = err is Map
            ? (err['code'] ?? err['message'] ?? 'unknown_error')
            : err;
        throw VenturaException('Erro da Ventura (error.code): $code');
      }
      final audio = map['audio'];
      String? b64;
      if (audio is Map) {
        b64 = (audio['base64'] ?? '').toString();
      } else {
        b64 = _find(map, ['base64', 'audio_base64'])?.toString();
      }
      if (b64 == null || b64.trim().isEmpty) {
        throw const VenturaException(
          'A Ventura respondeu sem o áudio (audio.base64 vazio).',
        );
      }
      var clean = b64.trim();
      final comma = clean.indexOf(',');
      if (clean.startsWith('data:') && comma > 0) {
        clean = clean.substring(comma + 1);
      }
      final mime = audio is Map
          ? (audio['mimeType'] ?? 'audio/mpeg').toString()
          : 'audio/mpeg';
      final dataUri =
          'data:${mime.isEmpty ? 'audio/mpeg' : mime};base64,$clean';
      return VenturaResult(
        action: VenturaAction.generateAudio,
        status: 'completed',
        jobId: _find(map, ['job_id', 'jobId', 'id'])?.toString(),
        audioUrl: dataUri,
        raw: map,
      );
    } catch (e) {
      if (e is DioException) {
        final data = e.response?.data;
        final m = _asMap(data);
        final err = m['error'];
        if (err != null) {
          final code = err is Map ? (err['code'] ?? err['message']) : err;
          if (code != null && code.toString().isNotEmpty) {
            throw VenturaException(
              'Erro da Ventura (error.code): $code',
              statusCode: e.response?.statusCode,
            );
          }
        }
      }
      throw _toException(e);
    }
  }

  static const String _clipRouteRaw = String.fromEnvironment(
    'VENTURA_CLIP_ROUTE',
    defaultValue: '/api/ventura/social/clip',
  );
  static const String _appUrlRaw = String.fromEnvironment(
    'APP_URL',
    defaultValue: 'https://nossamusica-k9op-prod.rocketpreview.app',
  );

  /// Direct-access URL of the app sent to Ventura as `app_url`.
  static String get appUrl => _stripSlash(_appUrlRaw);

  /// Origin (scheme + host) of the Ventura server, taken from the configured
  /// url_* keys or VENTURA_API_URL.
  static String? _clipOrigin() {
    for (final raw in [
      _urlGenerate,
      _urlChat,
      _urlStatus,
      _urlSpeech,
      _urlRaw,
    ]) {
      final v = _stripSlash(raw);
      if (_validUrl(v)) {
        final u = Uri.parse(v);
        return '${u.scheme}://${u.authority}';
      }
    }
    return null;
  }

  /// Asks Ventura IA to cut a 40-second vertical (9:16) clip focused on the
  /// chorus of [videoUrl] and to write the promotional caption.
  /// POST {origin}/api/ventura/social/clip with the `x-Ventura-Key` header.
  Future<VenturaSocialClip> generateSocialClip({
    required String videoUrl,
    String? trackTitle,
    String? artistName,
  }) async {
    if (!isConfigured) {
      throw const VenturaException(notConfiguredMessage, notConfigured: true);
    }
    final origin = _clipOrigin();
    if (origin == null) {
      throw const VenturaException(
        'Endereço da Ventura IA não configurado. Defina url_generate ou '
        'VENTURA_API_URL no env.json.',
        notConfigured: true,
      );
    }
    final route = _clipRouteRaw.startsWith('/')
        ? _clipRouteRaw
        : '/$_clipRouteRaw';
    final url = '$origin$route';
    final body = <String, dynamic>{
      'brand': brand,
      'video_url': videoUrl,
      'app_url': appUrl,
      'duration_seconds': 40,
      'aspect_ratio': '9:16',
      'focus': 'chorus',
      'platforms': const ['youtube_shorts', 'instagram_reels', 'tiktok'],
      if (trackTitle != null && trackTitle.isNotEmpty)
        'track_title': trackTitle,
      if (artistName != null && artistName.isNotEmpty)
        'artist_name': artistName,
    };
    try {
      final res = await _dio(receiveTimeout: requestTimeout).post<dynamic>(
        url,
        data: body,
        options: Options(
          headers: {
            'x-Ventura-Key': _apiKey,
            'x-api-key': _apiKey,
            'Authorization': 'Bearer $_apiKey',
          },
        ),
      );
      if (_isCheckpointBody(res.data)) {
        throw VenturaException(
          'O servidor da Ventura respondeu com o Vercel Security Checkpoint '
          'em $route.',
          statusCode: res.statusCode,
        );
      }
      var map = _asMap(res.data);
      var clip = _parseClip(map);

      // Async job: poll the same route with the job id until the clip is ready.
      final jobId = _find(map, [
        'job_id',
        'jobId',
        'task_id',
        'id',
      ])?.toString();
      var attempts = 0;
      while (clip.videoUrl.isEmpty && jobId != null && jobId.isNotEmpty) {
        final status = (_find(map, ['status', 'state']) ?? '')
            .toString()
            .toLowerCase();
        if (const [
          'failed',
          'error',
          'cancelled',
          'canceled',
        ].contains(status)) {
          final reason = _find(map, ['error', 'message', 'detail']);
          throw VenturaException(
            'A Ventura não conseguiu gerar o clipe'
            '${reason == null ? '.' : ': $reason'}',
          );
        }
        if (attempts++ >= 120) {
          throw const VenturaException(
            'A Ventura demorou demais para entregar o clipe. Tente novamente.',
          );
        }
        await Future<void>.delayed(const Duration(seconds: 5));
        final poll = await _dio(receiveTimeout: requestTimeout).get<dynamic>(
          url,
          queryParameters: {'job_id': jobId},
          options: Options(
            headers: {'x-Ventura-Key': _apiKey, 'x-api-key': _apiKey},
          ),
        );
        map = _asMap(poll.data);
        clip = _parseClip(map);
      }
      if (clip.videoUrl.isEmpty) {
        throw const VenturaException(
          'A Ventura respondeu sem o link do vídeo do clipe.',
        );
      }
      return clip;
    } catch (e) {
      throw _toException(e);
    }
  }

  VenturaSocialClip _parseClip(Map<String, dynamic> m) {
    final video = _find(m, [
      'clip_url',
      'video_url',
      'videoUrl',
      'url',
      'video',
    ]);
    final caption = _find(m, ['caption', 'legenda', 'description', 'text']);
    return VenturaSocialClip(
      videoUrl: (video ?? '').toString(),
      caption: (caption ?? '').toString(),
      raw: m,
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'queued':
      case 'pending':
        return 'Na fila da Ventura...';
      case 'processing':
      case 'running':
      case 'in_progress':
        return 'Ventura processando...';
      default:
        return 'Ventura: $status';
    }
  }
}
