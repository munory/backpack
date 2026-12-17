import 'package:backpack/common/category_card.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/dashboard/dashboard_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  testWidgets('Dashboard sorts categories heaviest-first and filters them in Base mode', (tester) async {
    tester.view.physicalSize = const Size(384 * 3, 824 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    await tester.runAsync(() async {
      final cats = await db.select(db.categories).get();
      final sleep = cats.firstWhere((c) => c.name == 'Спальная система');
      final kitchen = cats.firstWhere((c) => c.name == 'Кухня');
      final food = cats.firstWhere((c) => c.packType == PackType.food);
      final water = cats.firstWhere((c) => c.packType == PackType.water);

      // Total weights: Кухня = 1480 г (горелка 80 + газ расходник 1400),
      // Вода = 1000 г, Спальная система = 900 г, Еда = 500 г.
      // Base weights: Спальная система = 900 г, Кухня = 80 г (Еда, Вода и газ скрыты).
      final stove = await db.addItem(name: 'Горелка', weightGrams: 80, categoryId: kitchen.id, condition: ItemCondition.newItem);
      final gas = await db.addItem(name: 'Газ', weightGrams: 700, categoryId: kitchen.id, condition: ItemCondition.newItem, quantity: 2, consumable: true);
      final bag = await db.addItem(name: 'Спальник', weightGrams: 900, categoryId: sleep.id, condition: ItemCondition.newItem);
      final flask = await db.addItem(name: 'Фляга', weightGrams: 1000, categoryId: water.id, condition: ItemCondition.newItem);
      final snacks = await db.addItem(name: 'Орехи', weightGrams: 500, categoryId: food.id, condition: ItemCondition.newItem);

      final trip = await db.createTrip(name: 'Карелия');
      await db.setActiveTrip(trip);
      await db.setItemsPacked([stove, gas, bag, flask, snacks], true);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    List<String> cardTitles() => [
          for (final card in tester.widgetList<CategoryCard>(find.byType(CategoryCard))) card.title,
        ];

    // Total mode: sorted heaviest-first (Кухня 1,5 кг → Вода 1,0 кг → Спальная система 900 г → Еда 500 г).
    expect(cardTitles(), ['Кухня', 'Вода', 'Спальная система', 'Еда']);

    // Switch to Base mode: Вода & Еда disappear, Кухня drops to 80 г and moves below Спальная система (900 г).
    await tester.tap(find.text('Базовый'));
    await tester.pumpAndSettle();
    expect(cardTitles(), ['Спальная система', 'Кухня']);

    // Expanding Кухня in Base mode shows only Горелка (not the consumable Газ).
    await tester.tap(find.text('Кухня'));
    await tester.pumpAndSettle();
    expect(find.text('Горелка'), findsOneWidget);
    expect(find.text('Газ'), findsNothing);
  });

  testWidgets('Dashboard shows a clear message in Base mode when only food, water, consumables, or worn items are packed', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    await tester.runAsync(() async {
      final cats = await db.select(db.categories).get();
      final water = cats.firstWhere((c) => c.packType == PackType.water);
      final flask = await db.addItem(name: 'Вода 1л', weightGrams: 1000, categoryId: water.id, condition: ItemCondition.newItem);
      final trip = await db.createTrip(name: 'Прогулка');
      await db.setActiveTrip(trip);
      await db.setItemPacked(flask, true);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(find.text('Базовый'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryCard), findsNothing);
    expect(find.textContaining('В базовом весе пока пусто'), findsOneWidget);
  });

  testWidgets('Dashboard keeps worn items in their categories and opens a worn-items sheet on tap', (tester) async {
    tester.view.physicalSize = const Size(384 * 3, 824 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    await tester.runAsync(() async {
      final cats = await db.select(db.categories).get();
      final sleep = cats.firstWhere((c) => c.name == 'Спальная система');
      final clothing = cats.firstWhere((c) => c.name == 'Одежда');

      final tent = await db.addItem(name: 'Палатка', weightGrams: 1200, categoryId: sleep.id, condition: ItemCondition.newItem);
      final jacket = await db.addItem(name: 'Пуховка', weightGrams: 350, categoryId: clothing.id, condition: ItemCondition.newItem);
      final boots = await db.addItem(name: 'Ботинки', weightGrams: 1100, categoryId: clothing.id, condition: ItemCondition.newItem, worn: true);
      final fleece = await db.addItem(name: 'Флиска', weightGrams: 400, categoryId: clothing.id, condition: ItemCondition.newItem, worn: true);

      final trip = await db.createTrip(name: 'Алтай');
      await db.setActiveTrip(trip);
      await db.setItemsPacked([tent, jacket, boots, fleece], true);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Hero pill is "В рюкзаке" and worn line is "На себе: 1,5 кг" (no synthetic category card below).
    expect(find.text('В рюкзаке'), findsOneWidget);
    expect(find.text('На себе: 1,5 кг'), findsOneWidget);

    final cards = tester.widgetList<CategoryCard>(find.byType(CategoryCard)).toList();
    expect([for (final c in cards) c.title], ['Одежда', 'Спальная система']);
    expect([for (final c in cards) c.weightGrams], [1850, 1200]);

    // Tapping "На себе: 1,5 кг" opens the worn-items sheet showing all worn items together.
    await tester.tap(find.text('На себе: 1,5 кг'));
    await tester.pumpAndSettle();
    expect(find.text('На себе'), findsOneWidget);
    expect(find.text('1,5 кг · 2 вещи'), findsOneWidget);
    expect(find.text('Ботинки'), findsOneWidget);
    expect(find.text('Флиска'), findsOneWidget);

    // Tapping an item in the worn sheet opens its details sheet.
    await tester.tap(find.text('Ботинки'));
    await tester.pumpAndSettle();
    expect(find.text('Редактировать'), findsOneWidget);
    await tester.tap(find.byTooltip('Отмена'));
    await tester.pumpAndSettle();

    // Switching to "Базовый" hides worn items and drops Одежда down to 350 g (Пуховка).
    await tester.tap(find.text('Базовый'));
    await tester.pumpAndSettle();
    final baseCards = tester.widgetList<CategoryCard>(find.byType(CategoryCard)).toList();
    expect([for (final c in baseCards) c.title], ['Спальная система', 'Одежда']);
    expect([for (final c in baseCards) c.weightGrams], [1200, 350]);
  });

  testWidgets('Dashboard worn-items sheet renders cleanly on a narrow screen in EN at 2x text scale', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(() {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.reset();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    await tester.runAsync(() async {
      final cats = await db.select(db.categories).get();
      final clothing = cats.firstWhere((c) => c.name == 'Одежда');
      final boots = await db.addItem(name: 'Trail boots', weightGrams: 950, categoryId: clothing.id, condition: ItemCondition.newItem, worn: true);
      final trip = await db.createTrip(name: 'Day hike');
      await db.setActiveTrip(trip);
      await db.setItemPacked(boots, true);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('In pack'), findsOneWidget);
    expect(find.text('Worn: 2.1 lb'), findsOneWidget);
    await tester.tap(find.text('Worn: 2.1 lb'));
    await tester.pumpAndSettle();
    expect(find.text('On body'), findsOneWidget);
    expect(find.text('Trail boots'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
