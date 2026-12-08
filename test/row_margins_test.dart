import 'package:backpack/common/category_card.dart';
import 'package:backpack/common/item_name.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/selection_bar.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/common/weight_format.dart';
import 'package:backpack/data/database.dart';
import 'package:drift/drift.dart' show Value;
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
    testWidgets('condition dot and weight indicators keep the row on one line ($language)', (tester) async {
      tester.view.physicalSize = const Size(384 * 3, 533 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      const item = Item(
        id: 1,
        uuid: 'u1',
        name: 'Waterproof jacket with a hood',
        weightGrams: 380,
        categoryId: null,
        condition: ItemCondition.needsReplacement,
        packType: PackType.gear,
        quantity: 1,
        worn: true,
        consumable: true,
        description: 'Bring the hood and the spare liner.',
        productLink: 'https://example.com/jacket',
        updatedAt: 0,
      );
      Future<void> pumpCard({
        ItemCondition condition = ItemCondition.needsReplacement,
        bool plain = false,
      }) =>
          tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: Scaffold(
          body: CategoryCard(
            title: 'Rain gear',
            packType: PackType.gear,
            weightGrams: 380,
            category: const Category(id: 1, uuid: 'gear', updatedAt: 0, name: 'Rain gear', packType: PackType.gear),
            items: [
              if (plain)
                item.copyWith(
                  condition: condition,
                  worn: false,
                  description: const Value(null),
                  productLink: const Value(null),
                  consumable: const Value(false),
                )
              else
                item.copyWith(condition: condition),
            ],
            selectedItemIds: const {1},
            onToggleSelected: (_) {},
          ),
        ),
      ));
      await pumpCard();
      await tester.tap(find.text('Rain gear'));
      await tester.pumpAndSettle();

      final context = tester.element(find.text(item.name));
      final l = context.l10n;
      final dot = find.byType(ConditionDot);
      final shirtIcon = find.byTooltip(l.wornLabel);
      final consumableIcon = find.byTooltip(l.fieldConsumable);
      final weight = find.text(formatWeight(context, item.weightGrams)).last;
      expect(dot, findsOneWidget);
      expect(shirtIcon, findsOneWidget);
      expect(consumableIcon, findsOneWidget);
      // Description, link and condition text live in the details sheet, not on the row.
      expect(find.text(conditionLabel(l, item.condition)), findsNothing);
      expect(find.byTooltip(l.fieldDescription), findsNothing);
      expect(find.byTooltip(l.productLink), findsNothing);
      expect(find.byType(ItemStatusLine), findsNothing);
      expect(tester.getCenter(dot).dy, closeTo(tester.getCenter(find.text(item.name)).dy, 2));
      expect(tester.getTopRight(dot).dx, lessThan(tester.getTopLeft(find.text(item.name)).dx));
      expect(tester.getTopRight(shirtIcon).dx, lessThan(tester.getTopLeft(consumableIcon).dx));
      expect(tester.getTopRight(consumableIcon).dx, lessThan(tester.getTopLeft(weight).dx));

      tester.view.physicalSize = const Size(320 * 3, 533 * 3);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await pumpCard(condition: ItemCondition.newItem, plain: true);
      await tester.pumpAndSettle();
      expect(dot, findsOneWidget);
      expect(shirtIcon, findsNothing);
      expect(consumableIcon, findsNothing);
      expect(tester.widget<ConditionDot>(dot).condition, ItemCondition.newItem);

      await pumpCard(condition: ItemCondition.wornOut);
      await tester.pumpAndSettle();
      expect(tester.widget<ConditionDot>(dot).condition, ItemCondition.wornOut);
    });
  }
}
