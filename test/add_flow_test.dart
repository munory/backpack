import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/navigation.dart';
import 'package:backpack/common/primary_button.dart';
import 'package:backpack/common/reveal_glow.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/add_item/product_page.dart';
import 'package:backpack/main.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    const note = 'Взять чехол вместе с запасной прокладкой для горелки и переходником для баллона';
    await pumpApp(tester, tab: 0);

    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Горелка');
    await tester.enterText(fields.at(1), '90');
    await tester.pump();
    final description = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.minLines == 2,
    );
    final form = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Расходник'), 200, scrollable: form);
    await tester.tap(find.text('Расходник'));
    await tester.pump();
    await tester.scrollUntilVisible(description, 250, scrollable: form);
    await tester.enterText(description, note);
    await tester.ensureVisible(find.text('Добавить по ссылке'));
    await tester.tap(find.text('Добавить по ссылке'));
    await tester.pump();
    final link = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.keyboardType == TextInputType.url,
    );
    await tester.scrollUntilVisible(link, 180, scrollable: form);
    await tester.enterText(link, 'магазин');
    await tester.scrollUntilVisible(find.byType(PrimaryButton), 300, scrollable: form);
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump();
    expect(find.textContaining('Вставьте адрес страницы'), findsOneWidget);

    const productLink = 'https://example.com/stove?model=small';
    await tester.ensureVisible(link);
    await tester.enterText(link, 'Горелка · 90 г\n($productLink).\nСравнить с моей моделью');
    expect(tester.widget<TextField>(link).controller?.text, productLink);
    await tester.scrollUntilVisible(find.byType(PrimaryButton), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);

    expect(container.read(currentTabProvider), 1);
    final item = await tester.runAsync(() => db.select(db.items).getSingle());
    expect((item?.name, item?.description, item?.consumable), ('Горелка', note, true));
    expect(item?.productLink, productLink);
    // Its card ("Неразобранное") opened by itself, so the item is right there.
    expect(find.text('Горелка'), findsOneWidget);
    expect(find.text(note), findsNothing);
    expect(find.byTooltip('Расходник'), findsOneWidget);
    expect(find.text('Расходник'), findsNothing);
    await tester.pump(const Duration(seconds: 3)); // let the highlight fade
    await tester.tap(find.text('Горелка'));
    await settle(tester);
    // Details sheet shows full note, weight role, product link host and Edit action.
    expect(find.text(note), findsOneWidget);
    expect(find.text('Расходник'), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    await tester.tap(find.text('Редактировать'));
    await settle(tester);
    expect(tester.widget<TextField>(description).controller?.text, note);
    expect(tester.widget<TextField>(link).controller?.text, productLink);
    expect(find.text('Открыть страницу товара'), findsOneWidget);
  });

  testWidgets('a product link at the top fills empty fields for review', (tester) async {
    container.dispose();
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      productPageLoaderProvider.overrideWithValue(
        (_) async => (
          suggestion: (name: 'MSR PocketRocket Deluxe', description: 'Под резьбовые баллоны', weightGrams: 83.0, isCampingStove: true),
          accessDenied: false,
        ),
      ),
    ]);
    await pumpApp(tester, tab: 0);
    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);

    final addLink = find.text('Добавить по ссылке');
    final nameLabel = find.text('Название вещи');
    expect(tester.getTopLeft(addLink).dy, lessThan(tester.getTopLeft(nameLabel).dy));
    await tester.enterText(find.byType(TextField).first, 'Моё название');
    await tester.tap(addLink);
    await tester.pump();
    final link = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.keyboardType == TextInputType.url,
    );
    await tester.enterText(link, 'https://example.com/stove');
    await tester.pump();
    await tester.tap(find.text('Заполнить по ссылке'));
    await settle(tester);
    expect(find.text('Моё название'), findsOneWidget);
    expect(find.text('Под резьбовые баллоны'), findsOneWidget);
    expect(find.text('83'), findsOneWidget);
    expect(find.text('Проверьте предложенные данные перед сохранением'), findsOneWidget);
    expect(await tester.runAsync(() => db.select(db.items).get()), isEmpty);

    final name = find.byType(TextField).at(1);
    await tester.enterText(name, '');
    await tester.tap(find.text('Заполнить по ссылке'));
    await settle(tester);
    expect(tester.widget<TextField>(name).controller?.text, 'Горелка MSR PocketRocket Deluxe');
  });

  testWidgets('a denied product page offers to open the saved link', (tester) async {
    container.dispose();
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      productPageLoaderProvider.overrideWithValue(
        (_) async => (suggestion: null, accessDenied: true),
      ),
    ]);
    await pumpApp(tester, tab: 0);
    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);
    await tester.tap(find.text('Добавить по ссылке'));
    await tester.pump();
    const address = 'https://example.com/product/1';
    await tester.enterText(
      find.byWidgetPredicate((widget) => widget is TextField && widget.keyboardType == TextInputType.url),
      address,
    );
    await tester.pump();
    await tester.tap(find.text('Заполнить по ссылке'));
    await settle(tester);
    expect(find.textContaining('Сайт ограничивает автозаполнение'), findsOneWidget);
    expect(find.text('Открыть страницу товара'), findsOneWidget);
    expect(find.text(address), findsOneWidget);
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

  testWidgets('pasting a marketplace share text fills both the link and an empty name', (tester) async {
    await pumpApp(tester, tab: 0);
    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);

    await tester.tap(find.text('Добавить по ссылке'));
    await tester.pump();
    final linkField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.keyboardType == TextInputType.url,
    );
    await tester.enterText(
      linkField,
      'Спальник Naturehike ULG 400 — купить на OZON https://ozon.ru/t/3aBcDeF',
    );
    await tester.pump();

    expect(tester.widget<TextField>(linkField).controller?.text, 'https://ozon.ru/t/3aBcDeF');
    expect(find.text('Спальник Naturehike ULG 400'), findsOneWidget);
  });

  testWidgets('sharing a marketplace product into Backpack opens AddItemScreen prefilled', (tester) async {
    const channel = MethodChannel('com.munory.backpack/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'consumeInitialShare') {
        return {
          'text': 'Палатка Cloud Up 2 — купить на OZON https://ozon.ru/t/tent123',
          'subject': null,
        };
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    container.dispose();
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      productPageLoaderProvider.overrideWithValue((_) async => (suggestion: null, accessDenied: true)),
    ]);

    await pumpApp(tester, tab: 0);

    expect(find.text('Палатка Cloud Up 2'), findsOneWidget);
    expect(find.text('https://ozon.ru/t/tent123'), findsOneWidget);
    expect(find.text('Открыть страницу товара'), findsOneWidget);

    final weightField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.keyboardType == const TextInputType.numberWithOptions(decimal: true),
    );
    await tester.enterText(weightField, '1450');
    await tester.pump();
    final form = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byType(PrimaryButton), 300, scrollable: form);
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);

    expect(container.read(currentTabProvider), 1);
    final saved = await tester.runAsync(() => db.select(db.items).getSingle());
    expect((saved?.name, saved?.weightGrams, saved?.productLink), ('Палатка Cloud Up 2', 1450, 'https://ozon.ru/t/tent123'));
  });

  testWidgets('sharing a marketplace title with weight trims the name and pre-fills weight', (tester) async {
    const channel = MethodChannel('com.munory.backpack/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'consumeInitialShare') {
        return {
          'text': 'Клубника сушеная натуральная 500 гр https://ozon.ru/t/BX8b8RI',
          'subject': null,
        };
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    container.dispose();
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      productPageLoaderProvider.overrideWithValue((_) async => (suggestion: null, accessDenied: true)),
    ]);

    await pumpApp(tester, tab: 0);

    expect(find.text('Клубника сушеная натуральная'), findsOneWidget);
    expect(find.text('500'), findsOneWidget);
    expect(find.text('https://ozon.ru/t/BX8b8RI'), findsOneWidget);

    final form = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.byType(PrimaryButton), 300, scrollable: form);
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);

    final saved = await tester.runAsync(() => db.select(db.items).getSingle());
    expect(
      (saved?.name, saved?.weightGrams, saved?.productLink),
      ('Клубника сушеная натуральная', 500, 'https://ozon.ru/t/BX8b8RI'),
    );
  });
}
