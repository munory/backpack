import 'package:backpack/common/item_details_sheet.dart';
import 'package:backpack/common/item_name.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/data/database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final language in ['ru', 'en']) {
    testWidgets('details sheet displays all attributes cleanly even on 320dp ×2 font ($language)', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      var edited = false;
      const item = Item(
        id: 1,
        uuid: 'u1',
        name: 'Рюкзак Osprey Exos 58',
        weightGrams: 1200,
        categoryId: 1,
        condition: ItemCondition.wornOut,
        packType: PackType.gear,
        quantity: 2,
        worn: true,
        consumable: true,
        description: 'Проверить фастекс на поясе и зашить боковой карман',
        productLink: 'https://www.osprey.com/exos-58',
        updatedAt: 0,
      );

      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showItemDetailsSheet(
                context,
                item: item,
                categoryName: 'Рюкзаки',
                onEdit: () => edited = true,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final l = tester.element(find.text('Open')).l10n;
      expect(find.byType(ConditionDot), findsOneWidget);
      expect(find.text(conditionLabel(l, ItemCondition.wornOut)), findsOneWidget);
      expect(find.text(l.weightRoleLabel), findsOneWidget);
      expect(find.text('${l.wornBadge}, ${l.fieldConsumable}'), findsOneWidget);
      expect(find.text(item.description!), findsOneWidget);
      expect(find.text('osprey.com'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text(l.edit));
      await tester.tap(find.text(l.edit));
      await tester.pumpAndSettle();
      expect(edited, isTrue);
    });
  }

  testWidgets('plain item shows in-backpack weight role and no link button', (tester) async {
    const item = Item(
      id: 2,
      uuid: 'u2',
      name: 'Кружка',
      weightGrams: 60,
      categoryId: 1,
      condition: ItemCondition.newItem,
      packType: PackType.gear,
      quantity: 1,
      worn: false,
      consumable: false,
      updatedAt: 0,
    );

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showItemDetailsSheet(
              context,
              item: item,
              categoryName: 'Кухня',
              onEdit: () {},
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Готово к походу'), findsOneWidget);
    expect(find.text('В рюкзаке'), findsOneWidget);
    expect(find.byIcon(Icons.north_east), findsNothing);
    expect(find.text('Редактировать'), findsOneWidget);
  });
}
