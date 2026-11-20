import 'package:backpack/common/unbroken_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<RenderParagraph> pump(WidgetTester tester, String text, double width) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: width,
          child: UnbrokenText(text, style: const TextStyle(fontFamily: 'Inter', fontSize: 14)),
        ),
      ),
    ));
    return tester.renderObject<RenderParagraph>(find.text(text));
  }

  testWidgets('a word wider than the space shrinks to one line instead of splitting', (tester) async {
    final paragraph = await pump(tester, 'Неразобранное', 60);
    expect(paragraph.text.style!.fontSize, lessThan(14));
    expect(paragraph.size.height, lessThan(14 * 1.5), reason: 'split over two lines');
  });

  testWidgets('words that fit keep their size and wrap between words', (tester) async {
    final paragraph = await pump(tester, 'Лагерь и ночёвка в палатке', 90);
    expect(paragraph.text.style!.fontSize, 14);
    expect(paragraph.size.height, greaterThan(14 * 1.5));
  });
}
