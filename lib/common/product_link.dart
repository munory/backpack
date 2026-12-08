typedef SharedProductDraft = ({Uri link, String? title});

Uri? parseProductLink(String text) {
  final value = text.trim();
  if (value.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

final _webAddress = RegExp(r'''\bhttps?://[^\s<>"'«»“”]+''', caseSensitive: false);
final _trailingPunctuation = RegExp(r'[.,;!?]+$');

/// Finds an unambiguous product link in copied text such as a shop's share message.
Uri? extractProductLink(String text) {
  final direct = parseProductLink(text);
  if (direct != null) return direct;

  final links = <Uri>{};
  for (final match in _webAddress.allMatches(text)) {
    var candidate = match[0]!.replaceFirst(_trailingPunctuation, '');
    // Drop a closing parenthesis from prose, while keeping parentheses
    // that are part of the address.
    while (candidate.endsWith(')') &&
        '('.allMatches(candidate).length < ')'.allMatches(candidate).length) {
      candidate = candidate.substring(0, candidate.length - 1);
    }
    if (parseProductLink(candidate) case final uri?) links.add(uri);
    if (links.length > 1) return null;
  }
  return links.singleOrNull;
}

/// Extracts an unambiguous product link and, when present, a clean product title
/// from a marketplace or browser share message (e.g. Ozon, Wildberries, Chrome).
SharedProductDraft? extractSharedProduct(String text, {String? subject}) {
  final link = extractProductLink(text);
  if (link == null) return null;

  final titleFromSubject = _cleanSharedTitle(subject);
  if (titleFromSubject != null) return (link: link, title: titleFromSubject);

  final withoutUrls = text
      .replaceAll(_webAddress, ' ')
      .replaceAll(RegExp(r'\(\s*\)'), ' ');
  for (final rawLine in withoutUrls.split(RegExp(r'[\r\n]+'))) {
    final cleaned = _cleanSharedTitle(rawLine);
    if (cleaned != null) return (link: link, title: cleaned);
  }
  return (link: link, title: null);
}

final _sharePrefix = RegExp(
  r'^(?:посмотри(?:те)?,\s*что я наш[её]л[аи]?\s+на\s+\S+|смотри(?:те)?\s+на\s+\S+|товар|поделиться)[:\s—–-]+',
  caseSensitive: false,
);

final _shareSuffix = RegExp(
  r'[\s—–|,-]+(?:купить\s+(?:на|в)\s+[^|—–]+|(?:интернет-магазин\s+)?(?:ozon|wildberries|wb|яндекс\s+маркет|спортмастер))$',
  caseSensitive: false,
);

final _genericShareLine = RegExp(
  r'^(?:поделиться|ссылка|купить|ozon|wildberries|яндекс\s+маркет|спортмастер|товар)$',
  caseSensitive: false,
);

String? _cleanSharedTitle(String? raw) {
  if (raw == null) return null;
  var text = raw.replaceAll(_webAddress, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty || parseProductLink(text) != null) return null;

  text = text.replaceFirst(_sharePrefix, '').trim();
  // Trim trailing marketplace promo suffix only when a real name stays before it.
  final withoutSuffix = text.replaceFirst(_shareSuffix, '').trim();
  if (withoutSuffix.length >= 3) text = withoutSuffix;

  text = text.replaceFirst(RegExp(r'^[\s—–|:;,.·«»"„“()\[\]-]+'), '');
  text = text.replaceFirst(RegExp(r'[\s—–|:;,.·«»"„“()\[\]-]+$'), '').trim();
  if (text.length < 2 || _genericShareLine.hasMatch(text)) return null;

  return text.runes.length > 160 ? '${String.fromCharCodes(text.runes.take(160)).trimRight()}…' : text;
}
