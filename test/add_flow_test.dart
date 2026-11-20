import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/navigation.dart';
import 'package:backpack/common/primary_button.dart';
import 'package:backpack/common/reveal_glow.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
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
      // Short steps, not pumpAndSettle: that would run the glow to its end.
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> pumpApp(WidgetTester tester, {required int tab}) async {
    tester.view.physicalSize = const Size(1152, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container.read(currentTabProvider.notifier).state = tab;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const HomeShell(),
      ),
    ));
    await settle(tester);
  }

  testWidgets('an item added with the middle "+" shows Инвентарь afterwards', (tester) async {
    await pumpApp(tester, tab: 0);

    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Горелка');
    await tester.enterText(fields.at(1), '90');
    await tester.pump();
    await tester.scrollUntilVisible(find.byType(PrimaryButton), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);

    expect(container.read(currentTabProvider), 1);
    final names = await tester.runAsync(() async => [for (final i in await db.select(db.items).get()) i.name]);
    expect(names, ['Горелка']);
    // Its card ("Неразобранное") opened by itself, so the item is right there.
    expect(find.text('Горелка'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // let the highlight fade
  });

  testWidgets('a new item in a subcategory: both open, it lights up once, then fades', (tester) async {
    late int lamp;
    await tester.runAsync(() async {
      final camp = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Лагерь', packType: PackType.gear),
          );
      final light = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Свет', packType: PackType.gear, parentId: Value(camp)),
          );
      await db.addItem(name: 'Палатка', weightGrams: 1300, categoryId: camp, condition: ItemCondition.newItem);
      lamp = await db.addItem(name: 'Фонарь', weightGrams: 80, categoryId: light, condition: ItemCondition.newItem);
    });
    container.read(revealItemProvider.notifier).state = lamp;
    await pumpApp(tester, tab: 1);

    expect(find.text('Фонарь'), findsOneWidget);
    expect(find.text('Палатка'), findsOneWidget, reason: 'its category is open');
    bool glowing() => tester
        .widget<RevealGlow>(find.ancestor(of: find.text('Фонарь'), matching: find.byType(RevealGlow)))
        .play;
    expect(glowing(), isTrue);
    expect(container.read(revealItemProvider), isNull, reason: 'the signal is used up');

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(glowing(), isFalse);

    // Leaving Инвентарь and coming back opens nothing by itself.
    container.read(currentTabProvider.notifier).state = 0;
    await settle(tester);
    container.read(currentTabProvider.notifier).state = 1;
    await settle(tester);
    expect(find.text('Фонарь'), findsNothing);
  });

  testWidgets('without a new item Инвентарь opens with categories closed', (tester) async {
    await tester.runAsync(() async {
      final camp = await db.into(db.categories).insert(
            CategoriesCompanion.insert(name: 'Лагерь', packType: PackType.gear),
          );
      await db.addItem(name: 'Палатка', weightGrams: 1300, categoryId: camp, condition: ItemCondition.newItem);
    });
    await pumpApp(tester, tab: 1);
    expect(find.text('Палатка'), findsNothing);
  });

  testWidgets('leaving the add screen without saving keeps the tab', (tester) async {
    await pumpApp(tester, tab: 0);

    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester);

    expect(container.read(currentTabProvider), 0);
  });
}
