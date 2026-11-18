import 'package:backpack/common/app_checkbox.dart';
import 'package:backpack/common/category_card.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/gear_list/gear_list_screen.dart';
import 'package:backpack/features/packing/packing_screen.dart';
import 'package:backpack/features/profile/condition_items_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<T> run<T>(WidgetTester tester, Future<T> Function() f) async => (await tester.runAsync(f)) as T;

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  Future<int> addCategory(String name, {int? parent}) => db.into(db.categories).insert(
        CategoriesCompanion.insert(name: name, packType: PackType.gear, parentId: Value(parent)),
      );

  Future<int> addItem(String name, int? category, {ItemCondition condition = ItemCondition.newItem}) => db.addItem(
        name: name,
        weightGrams: 100,
        categoryId: category,
        condition: condition,
        packType: category == null ? PackType.gear : null,
      );

  /// "Лагерь" with one item of its own, "Свет" with one, "Пусто" with none.
  Future<void> seedCamp(WidgetTester tester) => run(tester, () async {
        final camp = await addCategory('Лагерь');
        final light = await addCategory('Свет', parent: camp);
        await addCategory('Пусто', parent: camp);
        await addItem('Палатка', camp);
        await addItem('Фонарь', light);
      });

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      ),
    ));
    await settle(tester);
  }

  test('sections go parent before child; empty ones only on request', () async {
    final root = await addCategory('A');
    final child = await addCategory('B', parent: root);
    final grandchild = await addCategory('C', parent: child);
    await addCategory('Empty', parent: root);
    await addItem('x', grandchild);
    final categories = await db.select(db.categories).get();
    final items = await db.select(db.items).get();
    final rootRow = categories.firstWhere((c) => c.id == root);

    expect([for (final s in categorySections(rootRow, categories, items)) s.category.name], ['C']);
    final all = categorySections(rootRow, categories, items, keepEmpty: true);
    expect([for (final s in all) (s.category.name, s.depth)], [('B', 0), ('C', 1), ('Empty', 0)]);
  });

  testWidgets('Инвентарь: a subcategory starts closed and opens to its gear', (tester) async {
    await seedCamp(tester);
    await pump(tester, const Scaffold(body: GearListScreen()));
    await tester.tap(find.text('Лагерь'));
    await tester.pumpAndSettle();

    expect(find.text('Свет'), findsOneWidget);
    expect(find.text('Пусто'), findsOneWidget);
    expect(find.text('Фонарь'), findsNothing);

    await tester.tap(find.text('Свет'));
    await tester.pumpAndSettle();
    expect(find.text('Фонарь'), findsOneWidget);

    await tester.tap(find.text('Свет'));
    await tester.pumpAndSettle();
    expect(find.text('Фонарь'), findsNothing);
  });

  testWidgets('a subcategory inside a closed one stays hidden', (tester) async {
    await run(tester, () async {
      final camp = await addCategory('Лагерь');
      final light = await addCategory('Свет', parent: camp);
      final lamps = await addCategory('Лампы', parent: light);
      await addItem('Фонарь', lamps);
    });
    await pump(tester, const Scaffold(body: GearListScreen()));
    await tester.tap(find.text('Лагерь'));
    await tester.pumpAndSettle();
    expect(find.text('Лампы'), findsNothing);

    await tester.tap(find.text('Свет'));
    await tester.pumpAndSettle();
    expect(find.text('Лампы'), findsOneWidget);
  });

  testWidgets('a subcategory has its own checkbox, for just its gear', (tester) async {
    await seedCamp(tester);
    await pump(tester, const Scaffold(body: GearListScreen()));
    await tester.tap(find.text('Лагерь'));
    await tester.pumpAndSettle();

    final row = find.ancestor(of: find.text('Свет'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: row, matching: find.byType(AppCheckbox)));
    await settle(tester);

    final packed = await run(tester, () async {
      final rows = await db.select(db.tripItems).get();
      final items = await db.select(db.items).get();
      return [for (final r in rows) items.firstWhere((i) => i.id == r.itemId).name];
    });
    expect(packed, ['Фонарь']);
  });

  testWidgets('the category checkbox packs its subcategories too', (tester) async {
    await seedCamp(tester);
    await pump(tester, const Scaffold(body: GearListScreen()));
    final card = find.ancestor(of: find.text('Лагерь'), matching: find.byType(CategoryCard));
    await tester.tap(find.descendant(of: card, matching: find.byType(AppCheckbox)).first);
    await settle(tester);

    expect(await run(tester, () => db.select(db.tripItems).get()), hasLength(2));
  });

  testWidgets('an empty subcategory can be deleted from its menu', (tester) async {
    await seedCamp(tester);
    await pump(tester, const Scaffold(body: GearListScreen()));
    await tester.tap(find.text('Лагерь'));
    await tester.pumpAndSettle();

    final heading = find.ancestor(of: find.text('Пусто'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: heading, matching: find.byTooltip('Ещё')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await settle(tester);

    final names = await run(tester, () async => [for (final c in await db.select(db.categories).get()) c.name]);
    expect(names, isNot(contains('Пусто')));
  });

  testWidgets('the packing checklist includes subcategory gear', (tester) async {
    await seedCamp(tester);
    await run(tester, () async {
      await db.createTrip(name: 'Карелия');
      await db.setItemsPacked([for (final i in await db.select(db.items).get()) i.id], true);
    });
    await pump(tester, const PackingScreen());

    expect(find.text('Фонарь'), findsOneWidget);
  });

  testWidgets('from Профиль: only that condition, and the arrow goes back', (tester) async {
    await run(tester, () async {
      await addItem('Рваный тент', null, condition: ItemCondition.wornOut);
      await addItem('Новый тент', null);
    });
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ConditionItemsScreen(condition: ItemCondition.wornOut),
              ),
            ),
            child: const Text('profile'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('profile'));
    await settle(tester);

    expect(find.text('Требует ремонта'), findsWidgets);
    expect(find.text('Рваный тент'), findsOneWidget);
    expect(find.text('Новый тент'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
  });
}
