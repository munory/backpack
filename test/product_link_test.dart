import 'package:backpack/common/product_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extracts an address from a share message without changing its query or fragment', () {
    const url = 'https://example.com/горелка(v2)?size=m%2Cl&color=red#specs';
    expect(extractProductLink('Горелка v2\n($url).\n90 г'), Uri.parse(url));
  });

  test('leaves a standalone address and its punctuation intact', () {
    const url = 'https://example.com/catalog/gear!';
    expect(extractProductLink(url), Uri.parse(url));
  });

  test('repeated copies of the same address are unambiguous', () {
    const url = 'https://example.com/stove';
    expect(extractProductLink('Товар $url\nПоделиться: $url'), Uri.parse(url));
  });

  test('does not choose between different addresses', () {
    expect(extractProductLink('https://example.com/a или https://example.com/b'), isNull);
  });

  test('extracts a clean product name and link from Ozon and Wildberries share text', () {
    final ozon = extractSharedProduct(
      'Спальник Naturehike ULG 400 — купить на OZON https://ozon.ru/t/3aBcDeF',
    );
    expect(ozon, (
      link: Uri.parse('https://ozon.ru/t/3aBcDeF'),
      title: 'Спальник Naturehike ULG 400',
      weightGrams: null,
    ));

    final wb = extractSharedProduct(
      'Посмотри, что я нашёл на Wildberries: Палатка Cloud Up 2\nhttps://www.wildberries.ru/catalog/12345/detail.aspx',
    );
    expect(wb, (
      link: Uri.parse('https://www.wildberries.ru/catalog/12345/detail.aspx'),
      title: 'Палатка Cloud Up 2',
      weightGrams: null,
    ));
  });

  test('uses Android share subject when the text contains only the link', () {
    final shared = extractSharedProduct(
      'https://www.msrgear.com/stoves/pocketrocket',
      subject: 'MSR PocketRocket Deluxe',
    );
    expect(shared, (
      link: Uri.parse('https://www.msrgear.com/stoves/pocketrocket'),
      title: 'MSR PocketRocket Deluxe',
      weightGrams: null,
    ));
  });

  test('returns a null title when a bare link is shared without text', () {
    final shared = extractSharedProduct('https://example.com/item');
    expect(shared, (link: Uri.parse('https://example.com/item'), title: null, weightGrams: null));
  });

  test('trims unambiguous weight from product titles and converts to grams', () {
    expect(
      extractSharedProduct('Клубника сушеная натуральная 500 гр https://ozon.ru/t/BX8b8RI'),
      (
        link: Uri.parse('https://ozon.ru/t/BX8b8RI'),
        title: 'Клубника сушеная натуральная',
        weightGrams: 500.0,
      ),
    );
    expect(
      extractWeightFromTitle('Гречка пропаренная, 0,8 кг'),
      (title: 'Гречка пропаренная', weightGrams: 800.0),
    );
    expect(
      extractWeightFromTitle('Палатка Cloud Up 2 (1.45 кг)'),
      (title: 'Палатка Cloud Up 2', weightGrams: 1450.0),
    );
    expect(
      extractWeightFromTitle('Кружка титановая 450 мл, 65 г.'),
      (title: 'Кружка титановая 450 мл', weightGrams: 65.0),
    );
    expect(
      extractWeightFromTitle('Клубника сушеная — 250 грамм'),
      (title: 'Клубника сушеная', weightGrams: 250.0),
    );
    expect(
      extractWeightFromTitle('Спальник пуховый, вес 650 г'),
      (title: 'Спальник пуховый', weightGrams: 650.0),
    );
    expect(
      extractWeightFromTitle('Сублимат 120 гр без сахара'),
      (title: 'Сублимат без сахара', weightGrams: 120.0),
    );
    final oz = extractWeightFromTitle('Trail mix 8 oz');
    expect(oz.title, 'Trail mix');
    expect(oz.weightGrams, closeTo(226.796, 0.01));
  });

  test('ignores ambiguous weights, multipacks, ranges, fabric density, years, and 5G', () {
    for (final title in [
      'Батончики 5 х 40 г',
      'Кофе 3x100г',
      'Палатка 300-500 г',
      'Ткань флис 200 г/м²',
      'Снек 350 ккал/100 г',
      'Спальник 600 г (пух 300 г)',
      'Куртка модель 2025 г.',
      'Смартфон 5G',
      'Кружка титановая 450 мл',
    ]) {
      expect(extractWeightFromTitle(title), (title: title, weightGrams: null), reason: title);
    }
  });
}
