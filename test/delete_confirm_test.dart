import 'package:backpack/common/category_actions.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/data/database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  /// A screen with one button that runs [action], in Russian.
  Future<void> pumpButton(WidgetTester tester, Future<void> Function(BuildContext) action) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(onPressed: () => action(context), child: const Text('go')),
        ),
      ),
    ));
  }

  Future<T> run<T>(WidgetTester tester, Future<T> Function() f) async => (await tester.runAsync(f)) as T;

  Future<Item> addStove() async {
    final id = await db.addItem(
      name: 'Горелка',
      weightGrams: 90,
      condition: ItemCondition.newItem,
      packType: PackType.gear,
    );
    return (db.select(db.items)..where((i) => i.id.equals(id))).getSingle();
  }

  Future<({Category category, int itemId, int tripId})> categoryWithItem({String name = 'Кухня'}) async {
    final category = await (db.select(db.categories)..where((c) => c.name.equals(name))).getSingle();
    final itemId = await db.addItem(
      name: 'Тестовая вещь',
      weightGrams: 90,
      categoryId: category.id,
      condition: ItemCondition.newItem,
    );
    final tripId = await db.createTrip(name: 'Карелия');
    await db.into(db.tripItems).insert(TripItemsCompanion.insert(tripId: tripId, itemId: itemId));
    return (category: category, itemId: itemId, tripId: tripId);
  }

  testWidgets('deleting an item asks first; Отмена keeps it', (tester) async {
    final stove = await run(tester, addStove);
    await pumpButton(tester, (context) => deleteItemWithConfirmation(context, db, stove));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить «Горелка»?'), findsOneWidget);

    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(await run(tester, () => db.select(db.items).get()), hasLength(1));
  });

  testWidgets('"Больше не спрашивать" deletes now and skips the question next time', (tester) async {
    final stove = await run(tester, addStove);
    await pumpButton(tester, (context) => deleteItemWithConfirmation(context, db, stove));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Больше не спрашивать'));
    await tester.pump();
    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));

    expect(await run(tester, () => db.select(db.items).get()), isEmpty);
    final settings = await run(tester, () => db.select(db.appSettings).getSingle());
    expect(settings.confirmItemDelete, isFalse);

    // The next one goes without a question.
    final pot = await run(tester, addStove);
    await pumpButton(tester, (context) => deleteItemWithConfirmation(context, db, pot));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(find.byType(AlertDialog), findsNothing);
    expect(await run(tester, () => db.select(db.items).get()), isEmpty);
  });

  testWidgets('a category is always asked about, even with item questions off', (tester) async {
    final kitchen = await run(tester, () async {
      await db.updateConfirmItemDelete(false);
      return (db.select(db.categories)..where((c) => c.name.equals('Кухня'))).getSingle();
    });
    await pumpButton(tester, (context) => deleteCategoryWithConfirmation(context, db, kitchen));

    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить «Кухня»?'), findsOneWidget);
    expect(find.text('Категорию и вещи'), findsNothing);
    expect(find.text('Больше не спрашивать'), findsNothing);

    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    final names = await run(tester, () async => [for (final c in await db.select(db.categories).get()) c.name]);
    expect(names, isNot(contains('Кухня')));
  });

  testWidgets('the default moves items to Unsorted and keeps the trip links', (tester) async {
    final fixture = await run(tester, () => categoryWithItem(name: 'Еда'));
    await pumpButton(tester, (context) => deleteCategoryWithConfirmation(context, db, fixture.category));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    expect(find.text('В категории 1 вещь.'), findsOneWidget);
    expect(find.text('Удалить категорию'), findsOneWidget);
    expect(find.text('Вещи перейдут в «Неразобранное».'), findsOneWidget);

    await tester.tap(find.text('Удалить категорию'));
    await tester.pumpAndSettle();
    final item = await run(tester, () => db.select(db.items).getSingle());
    expect(item.categoryId, isNull);
    expect(item.packType, PackType.food);
    expect((await run(tester, () => db.select(db.tripItems).getSingle())).itemId, fixture.itemId);
    expect(await run(tester, () => (db.select(db.categories)..where((c) => c.id.equals(fixture.category.id))).get()),
        isEmpty);
  });

  testWidgets('deleting with items asks explicitly and removes their links from every trip', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final fixture = await run(tester, categoryWithItem);
    final unaffected = await run(tester, () async {
      final item = await addStove();
      final trip = await db.createTrip(name: 'Алтай');
      await db.into(db.tripItems).insert(TripItemsCompanion.insert(tripId: trip, itemId: fixture.itemId));
      await db.into(db.tripItems).insert(TripItemsCompanion.insert(tripId: trip, itemId: item.id));
      return item;
    });
    await pumpButton(tester, (context) => deleteCategoryWithConfirmation(context, db, fixture.category));

    Future<void> chooseDeleteWithItems() async {
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      final option = find.text('Категорию и вещи');
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(find.text('Удалить с вещами'), findsOneWidget);
    }

    await chooseDeleteWithItems();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(await run(tester, () => db.countCategoryItems(fixture.category.id)), 1);

    await chooseDeleteWithItems();
    await tester.tap(find.text('Удалить с вещами'));
    await tester.pumpAndSettle();
    expect((await run(tester, () => db.select(db.items).getSingle())).id, unaffected.id);
    expect((await run(tester, () => db.select(db.tripItems).getSingle())).itemId, unaffected.id);
    expect(await run(tester, () => (db.select(db.categories)..where((c) => c.id.equals(fixture.category.id))).get()),
        isEmpty);
    expect(tester.takeException(), isNull);
  });

  test('deleting with items keeps a category tree intact', () async {
    final fixture = await categoryWithItem();
    await db.into(db.categories).insert(
      CategoriesCompanion.insert(name: 'Посуда', packType: PackType.gear, parentId: Value(fixture.category.id)),
    );

    expect(await db.deleteCategory(fixture.category.id, withItems: true), isFalse);
    expect((await db.select(db.items).getSingle()).categoryId, fixture.category.id);
    expect((await db.select(db.tripItems).getSingle()).tripId, fixture.tripId);
  });
}
