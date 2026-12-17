import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/data_transfer/trip_share.dart';
import 'package:backpack/features/profile/profile_screen.dart';
import 'package:backpack/features/profile/trip_share_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(() async {
    await loadRealFonts();
    PackageInfo.setMockInitialValues(
      appName: 'Backpack',
      packageName: 'com.munory.backpack',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  test('formatTripListText groups categories cleanly and separates worn items at the bottom', () async {
    final l = await AppLocalizations.delegate.load(const Locale('ru'));
    final trip = Trip(
      id: 1,
      uuid: 't1',
      updatedAt: 0,
      name: 'Карелия',
      startDate: DateTime(2026, 7, 12),
      endDate: DateTime(2026, 7, 14),
      isDraft: false,
      createdAt: DateTime(2026, 7, 1),
    );
    const kitchen = Category(id: 1, uuid: 'c1', updatedAt: 0, name: 'Кухня', packType: PackType.gear);
    const stoveCat = Category(id: 2, uuid: 'c2', updatedAt: 0, name: 'Горелки', packType: PackType.gear, parentId: 1);
    const clothes = Category(id: 3, uuid: 'c3', updatedAt: 0, name: 'Одежда', packType: PackType.gear);

    const items = [
      Item(id: 1, uuid: 'i1', updatedAt: 0, name: 'Кружка', weightGrams: 70, categoryId: 1, condition: ItemCondition.newItem, quantity: 1, worn: false),
      Item(id: 2, uuid: 'i2', updatedAt: 0, name: 'Газ 230 г', weightGrams: 380, categoryId: 2, condition: ItemCondition.newItem, quantity: 2, worn: false, consumable: true),
      Item(id: 3, uuid: 'i3', updatedAt: 0, name: 'Ветровка', weightGrams: 110, categoryId: 3, condition: ItemCondition.newItem, quantity: 1, worn: true),
      Item(id: 4, uuid: 'i4', updatedAt: 0, name: 'Компас', weightGrams: 40, categoryId: null, packType: PackType.gear, condition: ItemCondition.newItem, quantity: 1, worn: false),
    ];

    final text = formatTripListText(
      trip: trip,
      items: items,
      categories: const [kitchen, stoveCat, clothes],
      unit: WeightUnit.metric,
      l: l,
    );

    expect(text, contains('Карелия (12–14 июл)'));
    expect(text, contains('В рюкзаке: 870 г · Базовый: 110 г · На себе: 110 г'));
    expect(text, contains('Кухня — 70 г\n• Кружка — 70 г'));
    expect(text, contains('Кухня / Горелки — 760 г\n• Газ 230 г × 2 (расходник) — 760 г'));
    expect(text, contains('Неразобранное — 40 г\n• Компас — 40 г'));
    expect(text, endsWith('На себе — 110 г\n• Ветровка — 110 г'));
    // Clothes had only worn gear, so it must not appear as an empty pack category.
    expect(text, isNot(contains('Одежда —')));
  });

  testWidgets('Profile shares and copies trip lists and switches between non-empty trips', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    String? sharedText;
    String? sharedSubject;
    String? clipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      shareTextProvider.overrideWithValue((text, {subject}) async {
        sharedText = text;
        sharedSubject = subject;
      }),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    await tester.runAsync(() async {
      final kitchen = (await (db.select(db.categories)..where((c) => c.name.equals('Кухня'))).getSingle()).id;
      final stove = await db.addItem(name: 'Горелка', weightGrams: 83, categoryId: kitchen, condition: ItemCondition.newItem);
      final pot = await db.addItem(name: 'Котелок', weightGrams: 120, categoryId: kitchen, condition: ItemCondition.newItem);
      final tripA = await db.createTrip(name: 'Карелия');
      final tripB = await db.createTrip(name: 'Хибины');
      await db.setActiveTrip(tripA);
      await db.setItemPacked(stove, true);
      await db.setActiveTrip(tripB);
      await db.setItemPacked(pot, true);
      await db.setActiveTrip(tripA);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: fitTextToNarrowScreens,
        home: const Scaffold(body: ProfileScreen()),
      ),
    ));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.scrollUntilVisible(find.text('Поделиться списком похода'), 200);
    await tester.ensureVisible(find.text('Поделиться списком похода'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Поделиться списком похода'));
    await tester.pumpAndSettle();

    expect(find.text('Поделиться списком'), findsOneWidget);
    expect(find.textContaining('• Горелка — 83 г'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch trip inside the share sheet to Хибины.
    await tester.tap(find.text('Карелия'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Хибины').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('• Котелок — 120 г'), findsOneWidget);

    // Send calls the share provider with the formatted list.
    await tester.tap(find.text('Отправить…'));
    await tester.pumpAndSettle();
    expect(sharedSubject, 'Хибины');
    expect(sharedText, contains('• Котелок — 120 г'));

    // Copy puts the text into the clipboard and closes with confirmation.
    await tester.tap(find.text('Скопировать'));
    await tester.pumpAndSettle();
    expect(clipboardText, contains('• Котелок — 120 г'));
    expect(find.text('Список скопирован'), findsOneWidget);
  });
}
