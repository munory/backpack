import 'package:backpack/common/l10n.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/add_item/add_item_screen.dart';
import 'package:backpack/features/gear_list/gear_list_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late int kitchen;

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

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    // Phone-shaped: tall enough for the list and the selection panel.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: screen),
      ),
    ));
    await settle(tester);
    await tester.tap(find.text('Кухня'));
    await tester.pumpAndSettle();
  }

  testWidgets('tapping an item opens it', (tester) async {
    await seedKitchen(tester);
    await pumpScreen(tester, const GearListScreen());

    await tester.tap(find.text('Горелка'));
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
    await pumpScreen(tester, const GearListScreen());

    await tester.longPress(find.text('Горелка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Котелок'));
    await tester.pump();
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
