/// Filtro de ética interna do Nossa Música.
///
/// Bloqueia pedidos de letras, áudios e vídeos com palavras de baixo calão,
/// termos promíscuos ou conteúdo pornográfico.
class ContentEthicsFilter {
  ContentEthicsFilter._();

  static const String blockedMessage =
      'Por uma diretriz de ética interna do Nossa Música, não geramos letras, '
      'áudios ou vídeos com palavrões, termos promíscuos ou conteúdo '
      'pornográfico. Ajuste o texto e tente novamente.';

  // Termos normalizados (sem acento, minúsculos). Verificados por palavra
  // inteira para evitar falsos positivos (ex.: "Cássia", "assunto").
  static const List<String> _blockedWords = [
    'porra',
    'caralho',
    'caralhos',
    'merda',
    'foder',
    'fodase',
    'foda-se',
    'fodido',
    'fodida',
    'puta',
    'putaria',
    'puto',
    'putinha',
    'punheta',
    'buceta',
    'bucetas',
    'xoxota',
    'xereca',
    'piroca',
    'cuzao',
    'viado',
    'arrombado',
    'arrombada',
    'vagabunda',
    'vagabundo',
    'safada',
    'safado',
    'gozar',
    'gozada',
    'transar',
    'sexo',
    'sexual',
    'orgia',
    'pornografia',
    'pornografico',
    'pornografica',
    'porno',
    'porn',
    'pornhub',
    'nudes',
    'nude',
    'pelada',
    'pelado',
    'erotico',
    'erotica',
    'prostituta',
    'prostituicao',
    'promiscuo',
    'promiscua',
    'promiscuidade',
    'fuck',
    'fucking',
    'shit',
    'bitch',
    'dick',
    'pussy',
    'cock',
    'slut',
    'whore',
  ];

  static String _normalize(String input) {
    const from = 'àáâãäåèéêëìíîïòóôõöùúûüçñ';
    const to = 'aaaaaaeeeeiiiiooooouuuucn';
    final lower = input.toLowerCase();
    final buf = StringBuffer();
    for (final ch in lower.split('')) {
      final i = from.indexOf(ch);
      buf.write(i >= 0 ? to[i] : ch);
    }
    return buf.toString();
  }

  /// Retorna o primeiro termo proibido encontrado, ou null quando o texto
  /// está liberado.
  static String? findViolation(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final normalized = _normalize(text);
    final words = normalized
        .split(RegExp(r'[^a-z0-9\-]+'))
        .where((w) => w.isNotEmpty)
        .toSet();
    for (final bad in _blockedWords) {
      if (words.contains(bad)) return bad;
    }
    return null;
  }

  /// true quando QUALQUER um dos textos viola a diretriz.
  static bool isBlocked(Iterable<String?> texts) {
    for (final t in texts) {
      if (findViolation(t) != null) return true;
    }
    return false;
  }
}
