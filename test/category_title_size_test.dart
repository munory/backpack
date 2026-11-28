import 'package:backpack/common/category_card.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/data/database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<(double, double)> titleSizes(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const Scaffold(
        body: CategoryCard(
          title: 'Кухня',
          packType: PackType.gear,
          weightGrams: 248,
          items: [
            Item(
              id: 1,
              uuid: 'stove',
              updatedAt: 0,
              name: 'Горелка',
              weightGrams: 248,
              condition: ItemCondition.newItem,
              quantity: 1,
              worn: false,
            ),
          ],
        ),
      ),
    ));
    await tester.tap(find.text('Кухня'));
    await tester.pumpAndSettle();
    double fontSize(String label) => tester.renderObject<RenderParagraph>(find.text(label)).text.style!.fontSize!;
    return (fontSize('Кухня'), fontSize('Горелка'));
  }

  testWidgets('category and item names both use 14 on her phone (384 dp)', (tester) async {
    expect(await titleSizes(tester, 384), (14, 14));
  });

  testWidgets('narrower phones keep both names at 14', (tester) async {
    expect(await titleSizes(tester, 320), (14, 14));
  });

  testWidgets('wider windows keep the category name at 15 and item name at 14', (tester) async {
    expect(await titleSizes(tester, 400), (15, 14));
  });
}
