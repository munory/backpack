import 'dart:convert';

import 'package:backpack/features/add_item/product_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('reports an access denial when a store returns a verification page', () async {
    final client = MockClient((_) async => http.Response('<title>Verification</title>', 401));
    addTearDown(client.close);
    final result = await loadProductPage(Uri.parse('https://example.com/product/1'), client: client);
    expect(result, (suggestion: null, accessDenied: true));
  });

  test('reads one product and converts its explicit weight to grams', () {
    final result = readProductPage(utf8.encode('''
      <meta property="og:title" content="Store title">
      <script type="application/ld+json">
      {"@graph":[{"@type":"Product","name":"Stove &amp; pouch","description":"<b>Titanium</b> stove",
        "weight":{"@type":"QuantitativeValue","value":"0,083","unitCode":"KGM"}}]}
      </script>
    '''));
    expect(result, (name: 'Stove & pouch', description: 'Titanium stove', weightGrams: 83.0, isCampingStove: false));
  });

  test('uses the model and brand when two metadata blocks describe the same camping stove', () {
    final result = readProductPage(utf8.encode('''
      <meta property="og:title" content="PocketRocket Deluxe Canister Fuel Backpacking Stove | MSR">
      <script type="application/ld+json">
      {"@type":"Product","name":"PocketRocket Deluxe Stove","sku":"10955",
        "brand":{"@type":"Brand","name":"MSR"},"description":"Small cooking stove"}
      </script>
      <script type="application/ld+json">
      {"@type":"Product","name":"PocketRocket Deluxe Stove","sku":"10955",
        "weight":{"value":83,"unitCode":"GRM"}}
      </script>
    '''));
    expect(result, (name: 'MSR PocketRocket Deluxe', description: 'Small cooking stove', weightGrams: 83.0, isCampingStove: true));
  });

  test('does not classify a stove accessory as the stove', () {
    final result = readProductPage(utf8.encode('''
      <meta property="og:title" content="Backpacking Stove Cover">
      <script type="application/ld+json">
      {"@type":"Product","name":"PocketRocket Deluxe Stove Cover","sku":"cover"}
      </script>
    '''));
    expect(result?.isCampingStove, isFalse);
    expect(result?.name, 'PocketRocket Deluxe Stove Cover');
  });

  test('reads the stove weight in grams from the specifications', () {
    final result = readProductPage(utf8.encode('''
      <meta property="og:title" content="PocketRocket Deluxe Canister Fuel Backpacking Stove">
      <script type="application/ld+json">
      {"@type":"Product","name":"PocketRocket Deluxe Stove","sku":"10955"}
      </script>
      <div class="product-specs-two-grid">
        <div class="grid-item"><div>Minimum Weight:</div><div>2.9 oz (83 g)</div></div>
        <div class="grid-item"><div>Packaged Weight:</div><div>3.4 oz (97 g)</div></div>
        <div class="grid-item"><div>Burn time per 227-g canister:</div><div>60 minutes</div></div>
      </div>
    '''));
    expect(result?.weightGrams, 83);
  });

  test('conflicting visible product weights remain ambiguous', () {
    final result = readProductPage(utf8.encode('''
      <script type="application/ld+json">{"@type":"Product","name":"Tent"}</script>
      <dl><dt>Вес изделия:</dt><dd>1,3 кг</dd></dl>
      <table><tr><th>Product Weight</th><td>1450 g</td></tr></table>
    '''));
    expect(result?.weightGrams, isNull);
  });

  test('ignores weight when a page describes multiple variants', () {
    final result = readProductPage(utf8.encode('''
      <meta property="og:title" content="Trail pack">
      <script type="application/ld+json">
      [{"@type":"ProductGroup","variesBy":"size"},
       {"@type":"Product","name":"Trail pack","weight":{"value":900,"unitText":"g"}}]
      </script>
    '''));
    expect(result, (name: 'Trail pack', description: null, weightGrams: null, isCampingStove: false));
  });

  test('uses Open Graph text and leaves a weight found only in prose blank', () {
    final result = readProductPage(utf8.encode('''
      <meta property="og:title" content="Бутылка 32 oz">
      <meta property="og:description" content="С крышкой, масса 136 г">
      <script type="application/ld+json">broken json</script>
    '''));
    expect(result, (
      name: 'Бутылка 32 oz',
      description: 'С крышкой, масса 136 г',
      weightGrams: null,
      isCampingStove: false,
    ));
  });

  test('does not use a generic page title when product metadata is unavailable', () {
    expect(readProductPage(utf8.encode('<title>Sign in</title>')), isNull);
  });

  test('reads weight from JSON-LD additionalProperty and Russian unit labels', () {
    final result = readProductPage(utf8.encode('''
      <script type="application/ld+json">
      {"@type":"Product","name":"Коврик надувной","description":"Лёгкий коврик",
       "additionalProperty":[{"@type":"PropertyValue","name":"Вес, г","value":"420"}]}
      </script>
    '''));
    expect(result, (name: 'Коврик надувной', description: 'Лёгкий коврик', weightGrams: 420.0, isCampingStove: false));
  });

  test('reads weight from list specs with unit in label or Russian "гр" abbreviation', () {
    final result = readProductPage(utf8.encode('''
      <script type="application/ld+json">{"@type":"Product","name":"Кружка титановая"}</script>
      <ul>
        <li><span>Объём</span><span>450 мл</span></li>
        <li><span>Вес</span><span>68 гр.</span></li>
      </ul>
    '''));
    expect(result?.weightGrams, 68.0);
  });

  test('reads schema.org Product microdata when JSON-LD is absent', () {
    final result = readProductPage(utf8.encode('''
      <div itemscope itemtype="https://schema.org/Product">
        <span itemprop="name">Фонарь налобный</span>
        <meta itemprop="description" content="400 люмен, защита IPX6">
        <span itemprop="weight">85 г</span>
      </div>
    '''));
    expect(result, (name: 'Фонарь налобный', description: '400 люмен, защита IPX6', weightGrams: 85.0, isCampingStove: false));
  });

  test('decodes windows-1251 HTML pages', () async {
    // "Тент" in Windows-1251: D2 E5 ED F2
    final cp1251Html = <int>[
      ...ascii.encode('<meta property="og:title" content="'),
      0xD2, 0xE5, 0xED, 0xF2,
      ...ascii.encode('">'),
    ];
    final client = MockClient(
      (_) async => http.Response.bytes(
        cp1251Html,
        200,
        headers: {'content-type': 'text/html; charset=windows-1251'},
      ),
    );
    addTearDown(client.close);
    final result = await loadProductPage(Uri.parse('https://example.com/tent'), client: client);
    expect(result.accessDenied, isFalse);
    expect(result.suggestion?.name, 'Тент');
  });

  test('treats HTTP 429 and bot-check stub pages as access denied', () async {
    final rateLimited = MockClient((_) async => http.Response('Too Many Requests', 429));
    addTearDown(rateLimited.close);
    expect(
      await loadProductPage(Uri.parse('https://example.com/p'), client: rateLimited),
      (suggestion: null, accessDenied: true),
    );

    final challenge = MockClient(
      (_) async => http.Response(
        '<html><head><title>Подтвердите, что вы не робот</title></head><body>Проверка браузера</body></html>',
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      ),
    );
    addTearDown(challenge.close);
    expect(
      await loadProductPage(Uri.parse('https://example.com/p'), client: challenge),
      (suggestion: null, accessDenied: true),
    );
  });
}
