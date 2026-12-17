import 'weight_format.dart';

typedef SharedProductDraft = ({Uri link, String? title, double? weightGrams});
typedef TitleWithWeight = ({String title, double? weightGrams});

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
/// (with any unambiguous weight trimmed out into [weightGrams]) from a
/// marketplace or browser share message (e.g. Ozon, Wildberries, Chrome).
SharedProductDraft? extractSharedProduct(String text, {String? subject}) {
  final link = extractProductLink(text);
  if (link == null) return null;

  final titleFromSubject = _cleanSharedTitle(subject);
  if (titleFromSubject != null) {
    final parsed = extractWeightFromTitle(titleFromSubject);
    return (link: link, title: parsed.title, weightGrams: parsed.weightGrams);
  }

  final withoutUrls = text
      .replaceAll(_webAddress, ' ')
      .replaceAll(RegExp(r'\(\s*\)'), ' ');
  for (final rawLine in withoutUrls.split(RegExp(r'[\r\n]+'))) {
    final cleaned = _cleanSharedTitle(rawLine);
    if (cleaned != null) {
      final parsed = extractWeightFromTitle(cleaned);
      return (link: link, title: parsed.title, weightGrams: parsed.weightGrams);
    }
  }
  return (link: link, title: null, weightGrams: null);
}

final _titleWeightPattern = RegExp(
  r'(?<![\p{L}\p{N}./])(?:(?:вес|масса|weight)\s*[:=-]?\s*)?(\d+(?:[.,]\d+)?)\s*(килограмм(?:ов|а)?|кг|kilograms?|kg|грамм(?:ов|а)?|гр|grams?|gr|г|g|ounces?|oz|pounds?|lbs|lb)\.?(?![\p{L}\p{N}/²³])',
  caseSensitive: false,
  unicode: true,
);

final _ambiguousWeightPrefix = RegExp(
  r'(?:\d\s*[xх×*\-–—]|(?<![\p{L}\p{N}])по|/)\s*$',
  caseSensitive: false,
  unicode: true,
);

final _densitySuffix = RegExp(
  r'^\s*/\s*(?:м|m|л|l|шт|порц)',
  caseSensitive: false,
  unicode: true,
);

final _networkGenerationPattern = RegExp(r'^[2345]G$');

/// Finds an unambiguous weight embedded in a product title (such as
/// "Клубника сушеная натуральная 500 гр" -> "Клубника сушеная натуральная", 500 g),
/// converts it to grams, and trims it out of the title cleanly.
///
/// Leaves ambiguous titles untouched (multipacks like "5 х 40 г", ranges like
/// "300-500 г", multiple weight mentions, fabric density "200 г/м²", or years
/// like "2025 г.").
TitleWithWeight extractWeightFromTitle(String rawTitle) {
  final title = rawTitle.trim();
  if (title.isEmpty) return (title: title, weightGrams: null);

  final candidates = <(RegExpMatch, double)>[];
  var sawAmbiguous = false;

  for (final match in _titleWeightPattern.allMatches(title)) {
    final rawText = match[0]!;
    if (_networkGenerationPattern.hasMatch(rawText)) continue;

    final rawNum = match[1]!.replaceAll(',', '.');
    final value = double.tryParse(rawNum);
    final unit = match[2]!.toLowerCase();
    if (value == null || value <= 0) continue;

    // Ignore calendar years such as "модель 2025 г."
    if (unit == 'г' && value >= 1950 && value <= 2099 && value == value.roundToDouble()) {
      continue;
    }

    final before = title.substring(0, match.start);
    final after = title.substring(match.end);
    if (_ambiguousWeightPrefix.hasMatch(before) || _densitySuffix.hasMatch(after)) {
      sawAmbiguous = true;
      continue;
    }

    final massUnit = _titleMassUnit(unit);
    if (massUnit == null) continue;
    final grams = value * massUnit.grams;
    if (grams <= 0 || grams > 500000) continue;
    candidates.add((match, grams));
  }

  if (sawAmbiguous || candidates.length != 1) {
    return (title: title, weightGrams: null);
  }

  final (match, grams) = candidates.single;
  final stripped = _trimWeightSpan(title, match.start, match.end);
  return (title: stripped.length >= 2 ? stripped : title, weightGrams: grams);
}

MassUnit? _titleMassUnit(String unit) => switch (unit) {
      'г' || 'гр' || 'г.' || 'g' || 'gr' || 'gram' || 'grams' || 'грамм' || 'грамма' || 'граммов' => MassUnit.g,
      'кг' || 'kg' || 'kilogram' || 'kilograms' || 'килограмм' || 'килограмма' || 'килограммов' => MassUnit.kg,
      'oz' || 'ounce' || 'ounces' => MassUnit.oz,
      'lb' || 'lbs' || 'pound' || 'pounds' => MassUnit.lb,
      _ => null,
    };

String _trimWeightSpan(String title, int start, int end) {
  final before = title.substring(0, start);
  final after = title.substring(end);
  var combined = '$before $after';

  // Remove empty brackets left behind when weight was wrapped like "(500 гр)" or "[1.2 кг]".
  combined = combined.replaceAll(RegExp(r'\(\s*[,;:\-–—]*\s*\)'), ' ');
  combined = combined.replaceAll(RegExp(r'\[\s*[,;:\-–—]*\s*\]'), ' ');
  // Collapse orphaned separators left around a middle weight, e.g. "Клубника, , без сахара".
  combined = combined.replaceAll(RegExp(r'\s*,\s*(?:,\s*)+'), ', ');
  combined = combined.replaceAll(RegExp(r'\s+([,.;:!?])'), r'$1');
  combined = combined.replaceAll(RegExp(r'\s+'), ' ').trim();
  // Clean leading or trailing separators left after removing a prefix/suffix weight.
  combined = combined.replaceFirst(RegExp(r'^[\s—–|:;,.·/-]+'), '');
  combined = combined.replaceFirst(RegExp(r'[\s—–|:;,.·/-]+$'), '').trim();
  return combined;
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
