import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/common/weight_format.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/data_transfer/gear_import.dart';
import 'package:backpack/features/data_transfer/import_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<void> showImport(
    WidgetTester tester,
    String csv, {
    required Size size,
    Future<void> Function(AppDatabase)? prepare,
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = size * 2;
    tester.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    await tester.runAsync(() async {
      await db.select(db.appSettings).getSingle();
      await prepare?.call(db);
    });

    final table = parseCsv(csv);
    final mapping = guessMapping(table.headers, defaultUnit: MassUnit.g);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('ru'),
        theme: buildAppTheme(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: ImportScreen(
          table: table,
          fileName: 'test.csv',
          initialMapping: mapping,
          startOnPreview: isConfidentGuess(table.headers, mapping),
        ),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }

  testWidgets('LighterPack goes to grouped preview and shows why each row was skipped', (tester) async {
    await showImport(tester, 'Item Name,Category,desc,qty,weight,unit,url,price,worn,consumable\n'
        'Plate,Kitchen,,1,100,gram,,,,Consumable\n'
        'Knife,Kitchen,Sharp,1,100,gram,,,Worn,\n'
        'Zigger,Kitchen,,1,20,gram,,,,\n'
        'Pillow,Sleeping,,2,300,gram,,,,\n'
        'Sleep bag,Sleeping,,1,2,kilogram,,,,\n'
        'Backpack light,Backpack,,1,2,kilogram,,,,\n'
        ',,,1,0,gram,,,,\n'
        ',,,1,0,gram,,,,\n', size: const Size(384, 824));

    expect(find.text('Импорт в Инвентарь'), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Sleeping'), findsOneWidget);
    expect(find.text('2 × 300 г'), findsOneWidget);
    expect(find.text('Импортировать 6 вещей'), findsOneWidget);

    await tester.tap(find.text('2 вещи без названия'));
    await tester.pumpAndSettle();
    expect(find.text('Строка 8'), findsOneWidget);
    expect(find.text('Строка 9'), findsOneWidget);
    expect(find.text('Без названия · 0 г'), findsNWidgets(2));

    await tester.tap(find.text('Настроить колонки'));
    await tester.pumpAndSettle();
    expect(find.text('Item Name · Из файла: Plate · Knife · Zigger'), findsOneWidget);
    expect(find.text('Родительская категория'), findsNothing);

    await tester.tap(find.text('Название вещи'));
    await tester.pumpAndSettle();
    final menu = find.byType(PopupMenuItem<int>);
    expect(find.descendant(of: menu, matching: find.text('Название вещи')), findsOneWidget);
    expect(find.descendant(of: menu, matching: find.text('Вес за штуку')), findsOneWidget);
    expect(find.descendant(of: menu, matching: find.textContaining('Plate')), findsNothing);
    expect(find.text('Item Name'), findsOneWidget);
    await tester.tap(find.descendant(of: menu, matching: find.text('Категория')));
    await tester.pumpAndSettle();
    expect(find.text('Category · Из файла: Kitchen · Sleeping · Backpack'), findsOneWidget);
  });

  testWidgets('a plain gear table asks for a unit and keeps the preview button above Android navigation', (tester) async {
    await showImport(tester, 'Вещь,Вес\nКотелок,141\nФонарь,89\n', size: const Size(320, 533));

    expect(find.text('Колонки файла'), findsOneWidget);
    expect(find.text('Из файла: Котелок · Фонарь'), findsOneWidget);
    expect(find.text('Если единица не указана'), findsOneWidget);
    final preview = find.widgetWithText(FilledButton, 'К предпросмотру');
    expect(tester.getBottomLeft(preview).dy, lessThanOrEqualTo(509));
    await tester.tap(preview);
    await tester.pumpAndSettle();

    expect(find.text('Неразобранное'), findsOneWidget);
    expect(find.text('Импортировать 2 вещи'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview shows the suggested category and allows changing the destination', (tester) async {
    await showImport(tester, 'Item Name,Category,weight,unit\nCup,Kitchen,100,g\n', size: const Size(320, 533));
    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('В существующую: Кухня'), findsOneWidget);
    expect(find.textContaining('новая категория'), findsNothing);

    await tester.tap(find.text('В существующую: Кухня'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('В существующую: Рюкзаки'));
    await tester.pumpAndSettle();

    expect(find.text('В существующую: Рюкзаки'), findsOneWidget);
    expect(find.text('Импортировать 1 вещь'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('preview displays numbered names when adding copies of existing items', (tester) async {
    await showImport(
      tester,
      'Item Name,Category,weight,unit\nCup,Kitchen,100,g\nCup,Kitchen,200,g\n',
      size: const Size(384, 824),
      prepare: (db) async {
        final categories = await db.select(db.categories).get();
        final kitchen = categories.singleWhere((c) => c.starterKey == StarterCategory.kitchen);
        await db.addItem(
          name: 'Cup',
          weightGrams: 100,
          categoryId: kitchen.id,
          condition: ItemCondition.newItem,
        );
      },
    );
    expect(find.text('уже есть'), findsNWidgets(2));
    await tester.tap(find.text('Пропустить их'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить копии'));
    await tester.pumpAndSettle();

    expect(find.text('Cup (копия)'), findsOneWidget);
    expect(find.text('Cup (копия 2)'), findsOneWidget);
    expect(find.text('Импортировать 2 вещи'), findsOneWidget);
  });

  testWidgets('preview suggests destinations for uncategorized items and recalculates duplicates', (tester) async {
    await showImport(
      tester,
      'Вещь,Вес,Шт\nКотелок,172,2\nПустая фляга,35,1\n',
      size: const Size(320, 700),
      prepare: (db) async {
        final categories = await db.select(db.categories).get();
        final kitchen = categories.singleWhere((c) => c.starterKey == StarterCategory.kitchen);
        await db.addItem(name: 'Котелок', weightGrams: 172, categoryId: kitchen.id, condition: ItemCondition.newItem);
      },
    );
    await tester.tap(find.text('К предпросмотру'));
    await tester.pumpAndSettle();
    expect(find.text('Импортировать 2 вещи'), findsOneWidget);

    await tester.tap(find.text('Подобрать категории'));
    await tester.pumpAndSettle();
    expect(find.text('Без категории в файле'), findsOneWidget);
    expect(find.text('Кухня'), findsOneWidget);
    expect(find.text('Неразобранное'), findsOneWidget);
    expect(find.text('уже есть'), findsOneWidget);
    expect(find.text('Импортировать 1 вещь'), findsOneWidget);

    await tester.tap(find.text('Кухня'));
    await tester.pumpAndSettle();
    final noCategory = find.descendant(of: find.byType(PopupMenuItem<int>), matching: find.text('Неразобранное'));
    await tester.tap(noCategory);
    await tester.pumpAndSettle();
    expect(find.text('Импортировать 2 вещи'), findsOneWidget);
    expect(find.text('уже есть'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
