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
    ));

    final wb = extractSharedProduct(
      'Посмотри, что я нашёл на Wildberries: Палатка Cloud Up 2\nhttps://www.wildberries.ru/catalog/12345/detail.aspx',
    );
    expect(wb, (
      link: Uri.parse('https://www.wildberries.ru/catalog/12345/detail.aspx'),
      title: 'Палатка Cloud Up 2',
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
    ));
  });

  test('returns a null title when a bare link is shared without text', () {
    final shared = extractSharedProduct('https://example.com/item');
    expect(shared, (link: Uri.parse('https://example.com/item'), title: null));
  });
}
