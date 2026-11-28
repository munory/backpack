import 'package:backpack/common/category_card.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/selection_bar.dart';
import 'package:backpack/common/weight_format.dart';
import 'package:backpack/data/database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  testWidgets('a selected row\'s tint has even margins left of the circle and right of the weight', (tester) async {
    tester.view.physicalSize = const Size(384 * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final item = Item(
      id: 1,
      uuid: 'u1',
      name: 'Вкладыш шёлковый',
      weightGrams: 150,
      categoryId: null,
      condition: ItemCondition.newItem,
      packType: PackType.gear,
      quantity: 1,
      worn: false,
      updatedAt: 0,
    );
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: CategoryCard(
          title: 'Спальная система',
          packType: PackType.gear,
          weightGrams: 150,
          items: [item],
          selectedItemIds: const {1},
          onToggleSelected: (_) {},
        ),
      ),
    ));
    await tester.tap(find.text('Спальная система'));
    await tester.pumpAndSettle();

    final tint = tester.getRect(
      find.ancestor(of: find.text('Вкладыш шёлковый'), matching: find.byType(DecoratedBox)).first,
    );
    final circle = tester.getRect(
      find.descendant(of: find.byType(SelectionMark), matching: find.byType(Container)).last,
    );
    final weight = tester.getRect(find.text('150 г').last); // the row's, not the card header's

    expect(circle.left - tint.left, closeTo(tint.right - weight.right, 1));
  });

  for (final language in ['en', 'ru']) {
    testWidgets('the worn badge sits under the weight only on narrow screens ($language)', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 533 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final item = Item(
        id: 1,
        uuid: 'u1',
        name: 'Waterproof jacket with a hood',
        weightGrams: 380,
        categoryId: null,
        condition: ItemCondition.needsReplacement,
        packType: PackType.gear,
        quantity: 1,
        worn: true,
        updatedAt: 0,
      );
      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: Scaffold(
          body: CategoryCard(
            title: 'Rain gear',
            packType: PackType.gear,
            weightGrams: 380,
            items: [item],
            selectedItemIds: const {1},
            onToggleSelected: (_) {},
          ),
        ),
      ));
      await tester.tap(find.text('Rain gear'));
      await tester.pumpAndSettle();

      final context = tester.element(find.text(item.name));
      final l = context.l10n;
      final badge = find.text(l.wornBadge);
      final weight = find.text(formatWeight(context, item.weightGrams)).last;
      final status = '${conditionLabel(l, item.condition)} · ${packTypeLabel(l, PackType.gear)}';
      final inlineTag = find.text('$status · ${l.wornTag}', findRichText: true);

      expect(badge, findsOneWidget);
      expect(tester.getTopLeft(badge).dy, greaterThanOrEqualTo(tester.getBottomLeft(weight).dy));
      expect(inlineTag, findsNothing);

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(badge, findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(360 * 3, 533 * 3);
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      await tester.pumpAndSettle();
      expect(badge, findsNothing);
      expect(inlineTag, findsOneWidget);
    });
  }
}
