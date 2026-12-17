import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/dom.dart' show Document, Element;
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import '../../common/weight_format.dart';

typedef ProductPageSuggestion = ({
  String? name,
  String? description,
  double? weightGrams,
  bool isCampingStove,
});

typedef ProductPageResult = ({ProductPageSuggestion? suggestion, bool accessDenied});

final productPageLoaderProvider = Provider<Future<ProductPageResult> Function(Uri)>(
  (_) => loadProductPage,
);

Future<ProductPageResult> loadProductPage(Uri address, {http.Client? client}) async {
  final pageClient = client ?? http.Client();
  try {
    return await _readPage(pageClient, address).timeout(const Duration(seconds: 10));
  } on TimeoutException {
    return (suggestion: null, accessDenied: false);
  } on http.ClientException {
    return (suggestion: null, accessDenied: false);
  } finally {
    if (client == null) pageClient.close();
  }
}

Future<ProductPageResult> _readPage(http.Client client, Uri address) async {
  const maxBytes = 5 * 1024 * 1024;
  final request = http.Request('GET', address)
    ..headers['Accept'] = 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8'
    ..headers['Accept-Language'] = 'ru-RU,ru;q=0.9,en-US;q=0.8,en;q=0.7';
  final response = await client.send(request);
  if (response.statusCode == 401 || response.statusCode == 403 || response.statusCode == 429) {
    return (suggestion: null, accessDenied: true);
  }
  final contentType = response.headers['content-type'];
  final type = contentType?.split(';').first.trim().toLowerCase();
  if (response.statusCode != 200 ||
      (type != null && type != 'text/html' && type != 'application/xhtml+xml')) {
    return (suggestion: null, accessDenied: false);
  }
  final buffer = BytesBuilder(copy: false);
  await for (final chunk in response.stream) {
    if (buffer.length + chunk.length > maxBytes) return (suggestion: null, accessDenied: false);
    buffer.add(chunk);
  }
  final bytes = buffer.takeBytes();
  final charset = _charsetFromHeader(contentType);
  return _parseProductPageInIsolate(bytes, charset: charset);
}

/// Top-level so the isolate closure never captures the caller's [http.Client].
Future<ProductPageResult> _parseProductPageInIsolate(Uint8List bytes, {String? charset}) {
  return Isolate.run(() => _parseProductPageBytes(bytes, charset: charset));
}

ProductPageResult _parseProductPageBytes(Uint8List bytes, {String? charset}) {
  final page = html.parse(_decodeHtmlBytes(bytes, charset: charset));
  final suggestion = _readProductDocument(page);
  if (suggestion == null && _looksLikeBotChallengeDocument(page)) {
    return (suggestion: null, accessDenied: true);
  }
  return (suggestion: suggestion, accessDenied: false);
}

String? _charsetFromHeader(String? contentType) {
  if (contentType == null) return null;
  final match = RegExp(r'charset\s*=\s*"?([A-Za-z0-9._-]+)"?', caseSensitive: false).firstMatch(contentType);
  return match?[1]?.toLowerCase();
}

String _decodeHtmlBytes(List<int> bytes, {String? charset}) {
  final effectiveCharset = charset ?? _sniffMetaCharset(bytes);
  if (effectiveCharset == 'windows-1251' || effectiveCharset == 'cp1251') {
    return _decodeWindows1251(bytes);
  }
  return utf8.decode(bytes, allowMalformed: true);
}

String? _sniffMetaCharset(List<int> bytes) {
  final headLength = math.min(bytes.length, 4096);
  final head = latin1.decode(bytes.sublist(0, headLength));
  final match = RegExp(r'charset\s*=\s*["\x27]?([A-Za-z0-9._-]+)', caseSensitive: false).firstMatch(head);
  return match?[1]?.toLowerCase();
}

// Lookup table for bytes 0x80..0xFF in Windows-1251 (used by some Russian gear shops).
const _cp1251High =
    'ЂЃ‚ѓ„…†‡€‰Љ‹ЊЌЋЏ'
    'ђ‘’“”•–—\u0098™љ›њќћџ'
    '\u00A0ЎўЈ¤Ґ¦§Ё©Є«¬\u00AD®Ї'
    '°±Ііґµ¶·ё№є»јЅѕї'
    'АБВГДЕЖЗИЙКЛМНОП'
    'РСТУФХЦЧШЩЪЫЬЭЮЯ'
    'абвгдежзийклмноп'
    'рстуфхцчшщъыьэюя';

String _decodeWindows1251(List<int> bytes) {
  final out = StringBuffer();
  for (final b in bytes) {
    if (b < 0x80) {
      out.writeCharCode(b);
    } else if (b <= 0xFF) {
      out.write(_cp1251High[b - 0x80]);
    }
  }
  return out.toString();
}

final _challengePattern = RegExp(
  r'(access denied|just a moment|attention required|verify you are human|antibot|подтвердите,\s*что вы не робот|проверка браузера|доступ ограничен)',
  caseSensitive: false,
);

bool _looksLikeBotChallengeDocument(Document page) {
  final title = page.querySelector('title')?.text.trim() ?? '';
  if (_challengePattern.hasMatch(title)) return true;
  final body = page.body?.text.trim() ?? '';
  // Only treat short stub pages as bot challenges so normal product pages aren't misclassified.
  return body.length < 1200 && _challengePattern.hasMatch(body);
}

ProductPageSuggestion? readProductPage(List<int> bytes, {String? charset}) {
  final page = html.parse(_decodeHtmlBytes(bytes, charset: charset));
  return _readProductDocument(page);
}

ProductPageSuggestion? _readProductDocument(Document page) {
  final products = <Map<String, dynamic>>[];
  var containsVariants = false;

  void visit(Object? node) {
    if (node is List) {
      for (final entry in node) {
        visit(entry);
      }
    } else if (node is Map<String, dynamic>) {
      if (_isType(node['@type'], 'Product')) products.add(node);
      if (_isType(node['@type'], 'ProductGroup') ||
          node['hasVariant'] != null ||
          node['isVariantOf'] != null) {
        containsVariants = true;
      }
      visit(node['@graph']);
      visit(node['mainEntity']);
    }
  }

  for (final script in page.querySelectorAll('script[type="application/ld+json"]')) {
    try {
      visit(jsonDecode(script.text));
    } on FormatException {
      continue;
    }
  }
  String? metadata(String property) => page
      .querySelector('meta[property="$property"], meta[name="$property"]')
      ?.attributes['content'];

  final matchingProducts = _sameProductRecords(products);
  final microdataProduct = _findMicrodataProduct(page);

  final pageTitle = _plainText(metadata('og:title') ?? metadata('twitter:title'), 160);
  final productName = _firstText(matchingProducts, 'name', 160) ??
      _microdataText(microdataProduct, 'name', 160);
  final description = _firstText(matchingProducts, 'description', 500) ??
      _microdataText(microdataProduct, 'description', 500) ??
      _plainText(
        metadata('og:description') ?? metadata('twitter:description') ?? metadata('description'),
        500,
      );
  final stoveSuffix = RegExp(r'\s+stove$', caseSensitive: false);
  final stoveType = RegExp(r'\b(?:canister fuel|backpacking stove)\b', caseSensitive: false);
  final stoveName = productName != null && stoveSuffix.hasMatch(productName) && stoveType.hasMatch(pageTitle ?? '')
      ? productName.replaceFirst(stoveSuffix, '')
      : null;
  var name = stoveName ?? productName ?? pageTitle;
  if (stoveName != null) {
    final brand = matchingProducts.firstOrNull?['brand'];
    final brandName = _plainText(brand is Map ? brand['name'] : brand, 60);
    if (brandName != null && !stoveName.toLowerCase().startsWith('${brandName.toLowerCase()} ')) {
      name = '$brandName $stoveName';
    }
  }

  final weights = <double>{
    for (final product in matchingProducts) ..._weightsFromJsonProduct(product),
    if (matchingProducts.isEmpty && microdataProduct != null) ..._weightsFromMicrodata(microdataProduct),
  };
  final hasSingleProduct = matchingProducts.isNotEmpty || (products.isEmpty && microdataProduct != null);
  final weightGrams = containsVariants || !hasSingleProduct
      ? null
      : weights.isEmpty
          ? _specificationWeight(page, allowMinimum: stoveName != null)
          : weights.singleOrNull;
  return name == null && description == null && weightGrams == null
      ? null
      : (name: name, description: description, weightGrams: weightGrams, isCampingStove: stoveName != null);
}

Element? _findMicrodataProduct(Document page) {
  final nodes = page.querySelectorAll('[itemscope][itemtype*="schema.org/Product"]');
  return nodes.length == 1 ? nodes.single : null;
}

String? _microdataText(Element? root, String prop, int limit) {
  if (root == null) return null;
  final el = root.querySelector('[itemprop="$prop"]');
  if (el == null) return null;
  final raw = el.attributes['content'] ?? el.text;
  return _plainText(raw, limit);
}

Iterable<double> _weightsFromMicrodata(Element root) {
  final results = <double>{};
  for (final el in root.querySelectorAll('[itemprop="weight"]')) {
    final raw = el.attributes['content'] ?? el.text;
    final parsed = _weightFromSpecification(raw);
    if (parsed != null) results.add(parsed);
  }
  return results;
}

Iterable<double> _weightsFromJsonProduct(Map<String, dynamic> product) {
  final direct = _weightInGrams(product['weight']);
  if (direct != null) return [direct];

  final props = product['additionalProperty'];
  if (props is! List) return const [];
  final found = <int>{};
  for (final entry in props) {
    if (entry is! Map<String, dynamic>) continue;
    final label = _plainText(entry['name'], 100);
    if (label == null) continue;
    final parsedLabel = _classifyWeightLabel(label, allowMinimum: false);
    if (parsedLabel == null) continue;
    final fromValueMap = _weightInGrams(entry);
    final weight = fromValueMap ??
        _weightFromSpecification('${entry['value'] ?? ''}', defaultUnit: parsedLabel.impliedUnit);
    if (weight != null) found.add(weight.round());
  }
  return found.length == 1 ? [found.single.toDouble()] : const [];
}

List<Map<String, dynamic>> _sameProductRecords(List<Map<String, dynamic>> products) {
  if (products.length <= 1) return products;
  final sku = _plainText(products.first['sku'], 100);
  final name = _plainText(products.first['name'], 160);
  if (sku != null && name != null && products.every(
    (product) => _plainText(product['sku'], 100) == sku && _plainText(product['name'], 160) == name,
  )) {
    return products;
  }
  return const [];
}

String? _firstText(List<Map<String, dynamic>> products, String field, int limit) =>
    products.map((product) => _plainText(product[field], limit)).nonNulls.firstOrNull;

bool _isType(Object? value, String type) => switch (value) {
      String value => value == type || value == 'https://schema.org/$type' || value == 'http://schema.org/$type',
      List values => values.any((value) => _isType(value, type)),
      _ => false,
    };

String? _plainText(Object? value, int limit) {
  if (value is! String) return null;
  final text = html.parseFragment(value).text?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  if (text.isEmpty) return null;
  return text.runes.length > limit ? '${String.fromCharCodes(text.runes.take(limit)).trimRight()}…' : text;
}

double? _weightInGrams(Object? weight) {
  if (weight is String) return _weightFromSpecification(weight);
  if (weight is! Map<String, dynamic>) return null;
  final rawValue = weight['value'];
  final value = double.tryParse('$rawValue'.trim().replaceAll(',', '.'));
  final unit = _massUnit('${weight['unitCode'] ?? weight['unitText'] ?? ''}');
  if (value == null || unit == null) {
    return rawValue is String ? _weightFromSpecification(rawValue) : null;
  }
  final grams = value * unit.grams;
  return grams.isFinite && grams >= 0.5 ? grams : null;
}

MassUnit? _massUnit(String text) => switch (text.trim().toLowerCase().replaceFirst(RegExp(r'\.$'), '')) {
    'grm' || 'g' || 'gr' || 'gram' || 'grams' || 'г' || 'гр' || 'грамм' || 'граммов' => MassUnit.g,
    'kgm' || 'kg' || 'kilogram' || 'kilograms' || 'кг' => MassUnit.kg,
    'lbr' || 'lb' || 'lbs' || 'pound' || 'pounds' => MassUnit.lb,
    'onz' || 'oz' || 'ounce' || 'ounces' => MassUnit.oz,
    _ => null,
      };

typedef _WeightLabelMatch = ({bool isMinimum, MassUnit? impliedUnit});

final _trailingUnitInLabel = RegExp(
  r'(?:,\s*|\(\s*)(g|gr|kg|oz|lb|lbs|г|гр|кг)\.?\s*\)?$',
  caseSensitive: false,
);

_WeightLabelMatch? _classifyWeightLabel(String rawLabel, {required bool allowMinimum}) {
  var normalized = rawLabel.trim().toLowerCase().replaceFirst(RegExp(r':\s*$'), '').trim();
  MassUnit? impliedUnit;
  if (_trailingUnitInLabel.firstMatch(normalized) case final unitMatch?) {
    impliedUnit = _massUnit(unitMatch[1]!);
    normalized = normalized.substring(0, unitMatch.start).trim();
  }
  return switch (normalized) {
    'weight' || 'product weight' || 'item weight' || 'net weight' || 'average weight' || 'trail weight' ||
    'вес' || 'вес изделия' || 'вес нетто' || 'масса' || 'масса изделия' => (isMinimum: false, impliedUnit: impliedUnit),
    'minimum weight' || 'минимальный вес' when allowMinimum => (isMinimum: true, impliedUnit: impliedUnit),
    _ => null,
  };
}

double? _specificationWeight(Document page, {required bool allowMinimum}) {
  final productWeights = <int>{};
  final minimumWeights = <int>{};
  for (final row in page.querySelectorAll('tr, dt, li, .product-specs-two-grid .grid-item')) {
    final children = row.children;
    final label = row.localName == 'dt' ? row : children.firstOrNull;
    final value = row.localName == 'dt'
        ? row.nextElementSibling
        : children.length == 2 ? children.last : null;
    if (label == null || value == null || (row.localName == 'dt' && value.localName != 'dd')) continue;
    final match = _classifyWeightLabel(label.text, allowMinimum: allowMinimum);
    if (match == null) continue;
    final target = match.isMinimum ? minimumWeights : productWeights;
    if (_weightFromSpecification(value.text, defaultUnit: match.impliedUnit) case final weight?) {
      target.add(weight.round());
    }
  }
  final weights = productWeights.isNotEmpty ? productWeights : minimumWeights;
  return weights.singleOrNull?.toDouble();
}

final _specWeight = RegExp(
  r'^([0-9]+(?:[.,][0-9]+)?)\s*(g|gr|kg|oz|lb|lbs|г|гр|кг)\.?(?:\s*\(\s*([0-9]+(?:[.,][0-9]+)?)\s*(g|gr|kg|oz|lb|lbs|г|гр|кг)\.?\s*\))?$',
  caseSensitive: false,
);

final _bareNumber = RegExp(r'^([0-9]+(?:[.,][0-9]+)?)$');

double? _weightFromSpecification(String text, {MassUnit? defaultUnit}) {
  final trimmed = text.trim();
  final match = _specWeight.firstMatch(trimmed);
  if (match == null) {
    if (defaultUnit == null) return null;
    final bare = _bareNumber.firstMatch(trimmed);
    if (bare == null) return null;
    final grams = double.parse(bare[1]!.replaceAll(',', '.')) * defaultUnit.grams;
    return grams.isFinite && grams >= 0.5 ? grams : null;
  }
  final unit = _massUnit(match[2]!)!;
  final grams = double.parse(match[1]!.replaceAll(',', '.')) * unit.grams;
  if (!grams.isFinite || grams < 0.5) return null;
  if (match[3] case final equivalent?) {
    final secondaryUnit = _massUnit(match[4]!)!;
    final secondaryGrams = double.parse(equivalent.replaceAll(',', '.')) * secondaryUnit.grams;
    if (!secondaryGrams.isFinite || (grams - secondaryGrams).abs() > math.max(1.0, grams * 0.03)) return null;
    // The value printed in grams or kilograms is more precise than a converted ounce figure.
    if (secondaryUnit == MassUnit.g || secondaryUnit == MassUnit.kg) return secondaryGrams;
  }
  return grams;
}
