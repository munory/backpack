import 'package:backpack/common/category_form_sheet.dart';
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/navigation.dart';
import 'package:backpack/common/primary_button.dart';
import 'package:backpack/common/text_format.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/add_item/add_item_screen.dart';
import 'package:backpack/features/trips/create_trip_screen.dart';
import 'package:backpack/main.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    // Seeds the starter categories, "Кухня" among them.
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pumpAndSettle();
    }
  }

  Future<void> pump(WidgetTester tester, Widget home, {Locale locale = const Locale('ru')}) async {
    if (tester.view.physicalSize.height < 2400) tester.view.physicalSize = const Size(1152, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      ),
    ));
    await settle(tester);
  }

  Future<void> openCategorySheet(WidgetTester tester) async {
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) =>
              TextButton(onPressed: () => showCategoryFormSheet(context), child: const Text('open')),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  FilledButton saveButton(WidgetTester tester) =>
      tester.widget<FilledButton>(find.descendant(of: find.byType(BottomSheet), matching: find.byType(FilledButton)));

  test('names match regardless of case, extra spaces and ё', () {
    expect(nameKey('  Ёлочная   игрушка '), nameKey('елочная игрушка'));
    expect(nameKey('Кухня'), isNot(nameKey('Кухня 2')));
  });

  testWidgets('a category can\'t take the name of another on the same level', (tester) async {
    await openCategorySheet(tester);

    await tester.enterText(find.byType(TextField).first, 'кухня ');
    await tester.pump();
    expect(find.text('Категория «Кухня» уже есть'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Kitchen');
    await tester.pump();
    expect(find.text('Категория «Кухня» уже есть'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Кухня походная');
    await tester.pump();
    expect(find.textContaining('уже есть'), findsNothing);
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('the same name under a different parent is fine', (tester) async {
    await tester.runAsync(() async {
      final camp = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Лагерь', packType: PackType.gear),
          );
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Свет', packType: PackType.gear, parentId: Value(camp)),
          );
    });
    await openCategorySheet(tester);

    // A top-level "Свет" doesn't clash with the one inside "Лагерь".
    await tester.enterText(find.byType(TextField).first, 'Свет');
    await tester.pump();
    expect(find.textContaining('уже есть'), findsNothing);
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('saving the displayed starter name keeps its translation, renaming makes it custom', (tester) async {
    Future<Category> kitchen() =>
        (db.select(db.categories)..where((c) => c.name.equals('Кухня'))).getSingle();
    final category = (await tester.runAsync(kitchen))!;
    final byId = db.select(db.categories)..where((c) => c.id.equals(category.id));
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCategoryFormSheet(context, editing: category),
            child: const Text('open'),
          ),
        ),
      ),
      locale: const Locale('en'),
    );
    await tester.tap(find.text('open'));
    await settle(tester);

    final field = find.byType(TextField).first;
    final save = find.descendant(of: find.byType(BottomSheet), matching: find.byType(FilledButton));
    expect(tester.widget<TextField>(field).controller!.text, 'Kitchen');
    expect(saveButton(tester).onPressed, isNotNull);
    await tester.ensureVisible(save);
    await tester.tap(save);
    await settle(tester);
    expect((await tester.runAsync(byId.getSingle))!.starterKey, StarterCategory.kitchen);

    await tester.tap(find.text('open'));
    await settle(tester);
    await tester.enterText(field, 'Camp kitchen');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await settle(tester);
    final renamed = (await tester.runAsync(byId.getSingle))!;
    expect(renamed.starterKey, isNull);
    expect(renamed.localizedName(lookupAppLocalizations(const Locale('ru'))), 'Camp kitchen');
  });

  testWidgets('changing the app language renames starters live alongside custom names', (tester) async {
    await tester.runAsync(() async {
      final kitchen = (await db.select(db.categories).get()).singleWhere((c) => c.name == 'Кухня');
      await db.addItem(name: 'Stove', weightGrams: 90, categoryId: kitchen.id, condition: ItemCondition.newItem);
      await db.into(db.categories).insert(CategoriesCompanion.insert(name: 'My gear', packType: PackType.gear));
    });
    final previousLanguage = appLanguage.value;
    addTearDown(() => appLanguage.value = previousLanguage);
    appLanguage.value = AppLanguage.en;
    container.read(currentTabProvider.notifier).state = 1;
    tester.view.physicalSize = const Size(1152, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const BackpackApp()));
    await settle(tester);

    expect(find.text('Kitchen'), findsOneWidget);
    expect(find.text('Кухня'), findsNothing);

    appLanguage.value = AppLanguage.ru;
    await settle(tester);
    expect(find.text('Кухня'), findsOneWidget);
    expect(find.text('Kitchen'), findsNothing);
    expect(find.text('My gear'), findsOneWidget);
    await tester.tap(find.text('Кухня'));
    await settle(tester);
    expect(find.text('Stove'), findsOneWidget);
  });

  testWidgets('an item with a name already in use gets a heads-up, and still saves', (tester) async {
    await tester.runAsync(() async {
      final kitchen = await (db.select(db.categories)..where((c) => c.name.equals('Кухня'))).getSingle();
      await db.addItem(name: 'Горелка', weightGrams: 90, categoryId: kitchen.id, condition: ItemCondition.newItem);
    });
    tester.view.physicalSize = const Size(1152, 4800); // tall enough to show the button without scrolling
    await pump(tester, const AddItemScreen());

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'горелка');
    await tester.enterText(fields.at(1), '90');
    await tester.pump();
    expect(find.text('Уже есть в категории «Кухня»'), findsOneWidget);

    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);
    final count = await tester.runAsync(() async => (await db.select(db.items).get()).length);
    expect(count, 2);
  });

  testWidgets('a trip with a name already in use gets a heads-up', (tester) async {
    await tester.runAsync(() => db.createTrip(name: 'Карелия'));
    await pump(tester, const TripFormScreen());

    await tester.enterText(find.byType(TextField).first, 'карелия');
    await tester.pump();
    expect(find.text('Поход с таким названием уже есть'), findsOneWidget);
  });
}
