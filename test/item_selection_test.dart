import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/add_item/add_item_screen.dart';
import 'package:backpack/features/dashboard/dashboard_screen.dart';
import 'package:backpack/features/gear_list/gear_list_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late int kitchen;

  setUpAll(loadRealFonts);

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<T> run<T>(WidgetTester tester, Future<T> Function() f) async => (await tester.runAsync(f)) as T;

  /// Lets database writes started by a tap finish, then redraws.
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  Future<int> addToKitchen(String name) => db.addItem(
        name: name,
        weightGrams: 100,
        categoryId: kitchen,
        condition: ItemCondition.newItem,
      );

  Future<void> seedKitchen(WidgetTester tester) => run(tester, () async {
        kitchen = (await (db.select(db.categories)..where((c) => c.name.equals('Кухня'))).getSingle()).id;
        await addToKitchen('Горелка');
        await addToKitchen('Котелок');
        await addToKitchen('Кружка');
      });

  Future<List<String>> itemNames(WidgetTester tester) =>
      run(tester, () async => [for (final i in await db.select(db.items).get()) i.name]..sort());

  Future<void> pumpScreen(WidgetTester tester, Widget screen, {ThemeData? theme, String expandTitle = 'Кухня'}) async {
    // Phone-shaped: tall enough for the list and the selection panel.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: theme,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: screen),
      ),
    ));
    await settle(tester);
    await tester.tap(find.text(expandTitle));
    await tester.pumpAndSettle();
  }

  testWidgets('tapping an item opens its details sheet and edit goes to the form', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());

    await tester.tap(find.text('Горелка'));
    await tester.pumpAndSettle();
    expect(find.text('Готово к походу'), findsOneWidget);
    expect(find.text('В рюкзаке'), findsOneWidget);
    expect(find.byType(AddItemScreen), findsNothing);

    await tester.tap(find.text('Редактировать'));
    await tester.pumpAndSettle();
    expect(find.byType(AddItemScreen), findsOneWidget);
  });

  testWidgets('a long press starts selecting; taps then add and remove rows', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());

    await tester.longPress(find.text('Горелка'));
    await tester.pumpAndSettle();
    expect(find.text('Выбрано: 1'), findsOneWidget);

    await tester.tap(find.text('Котелок'));
    await tester.pump();
    expect(find.text('Выбрано: 2'), findsOneWidget);
    expect(find.byType(AddItemScreen), findsNothing, reason: 'selecting, not opening');

    await tester.tap(find.text('Котелок'));
    await tester.tap(find.text('Горелка'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Выбрано'), findsNothing, reason: 'nothing left selected');
  });

  testWidgets('Инвентарь: deleting the selected items asks first', (tester) async {
    await seedKitchen(tester);
    await run(tester, () => db.updateConfirmItemDelete(false));
    await pumpScreen(tester, const GearListScreen(), theme: buildAppTheme());

    await tester.longPress(find.text('Горелка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Котелок'));
    await tester.pump();

    tester.view.physicalSize = const Size(800, 1332.5); // 320 × 533 dp.
    await tester.pumpAndSettle();
    final buttonSizes = <Size>{};
    for (final label in ['В поход', 'Переместить', 'Удалить']) {
      final text = find.text(label);
      final button = find.ancestor(of: text, matching: find.byType(TextButton));
      final icon = find.descendant(of: button, matching: find.byType(Icon));
      buttonSizes.add(tester.getSize(button));
      expect(tester.getBottomLeft(icon).dy, lessThan(tester.getTopLeft(text).dy));
      final style = DefaultTextStyle.of(tester.element(text)).style;
      expect(style.fontSize, 12);
      expect(style.color, AppColors.textPrimary);
    }
    expect(buttonSizes, hasLength(1));
    expect(buttonSizes.single.height, greaterThanOrEqualTo(48));

    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить 2 вещи?'), findsOneWidget, reason: 'even with item questions off');

    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await settle(tester);
    expect(await itemNames(tester), ['Кружка']);
    expect(find.textContaining('Выбрано'), findsNothing);
  });

  testWidgets('Инвентарь: the selected items go on the trip together', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());

    await tester.longPress(find.text('Горелка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Кружка'));
    await tester.pump();
    await tester.tap(find.text('В поход'));
    await settle(tester);

    final rows = await run(tester, () => db.select(db.tripItems).get());
    expect(rows, hasLength(2));
  });

  testWidgets('Главная: weight indicators fit alongside the trip quantity on a narrow phone', (tester) async {
    await run(tester, () async {
      kitchen = (await (db.select(db.categories)..where((c) => c.name.equals('Кухня'))).getSingle()).id;
      final item = await db.addItem(
        name: 'Запасной газовый баллон с переходником',
        weightGrams: 230,
        categoryId: kitchen,
        condition: ItemCondition.newItem,
        quantity: 3,
        worn: true,
        consumable: true,
        description: 'Взять переходник',
        productLink: 'https://example.com/stove',
      );
      final trip = await db.createTrip(name: 'Карелия');
      await db.setActiveTrip(trip);
      await db.setItemPacked(item, true, quantity: 2);
    });
    await pumpScreen(tester, const DashboardScreen(), theme: buildAppTheme());
    tester.view.physicalSize = const Size(800, 2400);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('2 из 3'), 200);
    await tester.pumpAndSettle();

    final shirt = find.byTooltip('Надето на мне');
    final consumable = find.byTooltip('Расходник');
    final quantity = find.text('2 из 3');
    expect(shirt, findsOneWidget);
    expect(consumable, findsOneWidget);
    expect(quantity, findsOneWidget);
    expect(find.byTooltip('Описание'), findsNothing);
    expect(find.byIcon(Icons.link), findsNothing);
    expect(tester.getCenter(consumable).dy, tester.getCenter(shirt).dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Главная: the selection action fits on one line and wraps with large text', (tester) async {
    await seedKitchen(tester);
    await run(tester, () async {
      final trip = await db.createTrip(name: 'Карелия');
      await db.setActiveTrip(trip);
      await db.setItemsPacked([for (final item in await db.select(db.items).get()) item.id], true);
    });
    await pumpScreen(tester, const DashboardScreen(), theme: buildAppTheme());
    tester.view.physicalSize = const Size(960, 2060); // 384 × 824 dp.
    await tester.pumpAndSettle();

    await tester.longPress(find.text('Горелка'));
    await tester.pumpAndSettle();
    final count = find.text('Выбрано: 1');
    final action = find.text('Убрать из похода');
    final close = find.byTooltip('Отмена');
    expect(tester.getCenter(action).dy, closeTo(tester.getCenter(count).dy, 1));
    expect(tester.getCenter(close).dx, greaterThan(tester.getCenter(action).dx));

    tester.view.physicalSize = const Size(800, 2060); // 320 dp wide.
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(action).dy, greaterThanOrEqualTo(tester.getBottomLeft(count).dy));
    expect(tester.takeException(), isNull);

    await tester.tap(action);
    await settle(tester);
    expect(count, findsNothing);
    expect(await itemNames(tester), contains('Горелка'));
    expect(await run(tester, () => db.select(db.tripItems).get()), hasLength(2));
  });

  testWidgets('Инвентарь: the selected items move to the chosen category', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());

    await tester.longPress(find.text('Горелка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Переместить'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(ListTile), matching: find.text('Одежда')));
    await settle(tester);

    final moved = await run(tester, () async {
      final clothes = await (db.select(db.categories)..where((c) => c.name.equals('Одежда'))).getSingle();
      final stove = await (db.select(db.items)..where((i) => i.name.equals('Горелка'))).getSingle();
      return stove.categoryId == clothes.id;
    });
    expect(moved, isTrue);
  });

  testWidgets('a category has a visible "⋯" menu', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());

    await tester.tap(find.byTooltip('Ещё').first);
    await tester.pumpAndSettle();
    expect(find.text('Редактировать'), findsOneWidget);
    expect(find.text('Удалить'), findsOneWidget);
  });

  testWidgets('the item screen\'s "⋯" deletes it', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());
    await tester.tap(find.text('Горелка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Редактировать'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ещё'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await settle(tester);

    expect(await itemNames(tester), ['Котелок', 'Кружка']);
    expect(find.byType(AddItemScreen), findsNothing);
  });

  test('moving to no category keeps the item in its section', () async {
    final food = await db.into(db.categories).insert(
          CategoriesCompanion.insert(name: 'Перекусы', packType: PackType.food),
        );
    final nuts = await db.addItem(
      name: 'Орехи',
      weightGrams: 100,
      categoryId: food,
      condition: ItemCondition.newItem,
    );

    await db.moveItemsToCategory([nuts], null);
    final item = await (db.select(db.items)..where((i) => i.id.equals(nuts))).getSingle();
    expect(item.categoryId, isNull);
    expect(item.packType, PackType.food);
  });
}
