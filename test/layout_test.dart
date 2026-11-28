// Every screen on a narrow phone and with a large system font, in both
// languages: nothing may overflow its space (Flutter reports that as an
// error — the yellow-black stripes).
//
// To look at the screens yourself:
//   flutter test test/layout_test.dart --update-goldens --dart-define=SHOTS=true
// writes PNGs to test/shots/ (ignored by git).
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/navigation.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/add_item/add_item_screen.dart';
import 'package:backpack/features/packing/packing_screen.dart';
import 'package:backpack/features/profile/condition_items_screen.dart';
import 'package:backpack/features/trips/create_trip_screen.dart';
import 'package:backpack/main.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'helpers/real_fonts.dart';

const _shots = bool.fromEnvironment('SHOTS');

/// Width in dp and the system font size.
const _phones = [
  (width: 320.0, font: 1.0), // the narrowest Android phones still around
  (width: 360.0, font: 1.3), // a common phone with "large" text
  (width: 384.0, font: 1.0), // her S23 Ultra
  (width: 384.0, font: 2.0), // the largest font Android offers
];

const _navigationWidths = [
  (width: 599.0, font: 1.0),
  (width: 600.0, font: 1.3),
  (width: 960.0, font: 1.0),
];

/// A screen, opened the way the app opens it.
typedef _Screen = ({String name, Widget Function() build, int? tab});

final _screens = <_Screen>[
  (name: 'home', build: HomeShell.new, tab: 0),
  (name: 'gear', build: HomeShell.new, tab: 1),
  (name: 'trips', build: HomeShell.new, tab: 2),
  (name: 'profile', build: HomeShell.new, tab: 3),
  (name: 'packing', build: () => const PackingScreen(), tab: null),
  (name: 'add_item', build: () => const AddItemScreen(), tab: null),
  (name: 'new_trip', build: () => const TripFormScreen(), tab: null),
  (name: 'worn_out', build: () => const ConditionItemsScreen(condition: ItemCondition.wornOut), tab: null),
];

void main() {
  setUpAll(() async {
    await loadRealFonts();
    PackageInfo.setMockInitialValues(
      appName: 'Backpack',
      packageName: 'app.backpack',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  for (final lang in ['ru', 'en']) {
    for (final screen in _screens) {
      for (final phone in [..._phones, if (screen.tab == 0) ..._navigationWidths]) {
        final label = '${screen.name} · $lang · ${phone.width.toInt()}dp · font ×${phone.font}';
        testWidgets(label, (tester) async {
          final db = AppDatabase.forTesting(NativeDatabase.memory(), seedLanguage: lang);
          final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
          addTearDown(() async {
            container.dispose();
            await db.close();
          });
          await tester.runAsync(() => _seed(db, lang));
          if (screen.tab != null) container.read(currentTabProvider.notifier).state = screen.tab!;

          tester.view.physicalSize = Size(phone.width * 3, 800 * 3);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);

          final problems = <String>[];
          final reportError = FlutterError.onError;
          FlutterError.onError = (details) => problems.add(_describe(details));
          try {
            await tester.pumpWidget(UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildAppTheme(),
                locale: Locale(lang),
                supportedLocales: const [Locale('en'), Locale('ru')],
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(phone.font)),
                  // As in the app: the smallest phones get slightly smaller text.
                  child: Builder(builder: (context) => fitTextToNarrowScreens(context, child)),
                ),
                home: screen.build(),
              ),
            ));
            // Drift streams deliver on real timers.
            for (var i = 0; i < 3; i++) {
              await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
              await tester.pump(const Duration(milliseconds: 300));
            }
            if (_shots) {
              await expectLater(
                find.byType(MaterialApp),
                matchesGoldenFile('shots/${screen.name}_${lang}_${phone.width.toInt()}_x${phone.font}.png'),
              );
            }
          } finally {
            FlutterError.onError = reportError;
          }
          expect(problems.toSet().toList(), isEmpty);
          if (screen.tab == 0) {
            final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
            final navigation = find.byWidget(scaffold.bottomNavigationBar!);
            final wide = phone.width >= 600;
            expect(tester.getSize(navigation).height, wide ? 72 : 64);
            expect(tester.getSize(navigation).width, phone.width);

            final row = find.descendant(of: navigation, matching: find.byType(Row));
            expect(tester.getSize(row).width, wide ? 480 : phone.width);
            expect(tester.getCenter(row).dx, tester.getCenter(navigation).dx);

            final homeIcon = find.descendant(of: navigation, matching: find.byIcon(Icons.dashboard_outlined));
            expect(tester.widget<Icon>(homeIcon).size, wide ? 28 : 24);

            final l = tester.element(homeIcon).l10n;
            final homeLabel = find.descendant(of: navigation, matching: find.text(l.navHome));
            final labelSize = wide ? 14 : phone.width < 360 ? 10 : 11;
            expect(tester.widget<Text>(homeLabel).style!.fontSize, labelSize);

            final packingSubtitle = find.text(l.packingSubtitle);
            final packingCount = find.text(l.nOfM(1, 6));
            expect(
              tester.getTopLeft(packingCount).dx - tester.getTopRight(packingSubtitle).dx,
              greaterThanOrEqualTo(10),
            );
          }
        });
      }
    }
  }
}

/// The error's first line plus where in our code the widget was made.
String _describe(FlutterErrorDetails details) {
  final text = details.toString();
  final where = RegExp(r'package:backpack/[^\s)]+').firstMatch(text)?.group(0) ??
      RegExp(r'file:///[^\s)]*backpack/lib/[^\s)]+').firstMatch(text)?.group(0) ??
      '?';
  return '${details.exceptionAsString().split('\n').first} — $where';
}

/// A believable closet with long names, where narrow layouts break first.
Future<void> _seed(AppDatabase db, String lang) async {
  final ru = lang == 'ru';
  final cats = {for (final c in await db.select(db.categories).get()) c.packType: c};
  final camp = await db.into(db.categories).insert(CategoriesCompanion.insert(
        name: ru ? 'Лагерь и ночёвка в палатке' : 'Camp and sleeping gear',
        packType: PackType.gear,
        icon: const Value('sleep'),
        color: const Value('plum'),
      ));
  final light = await db.into(db.categories).insert(CategoriesCompanion.insert(
        name: ru ? 'Освещение и электроника' : 'Lighting and electronics',
        packType: PackType.gear,
        parentId: Value(camp),
      ));
  final ids = <int>[
    await db.addItem(
      name: ru ? 'Палатка двухместная ультралёгкая с тамбуром' : 'Ultralight two-person tent with vestibule',
      weightGrams: 1350,
      categoryId: camp,
      condition: ItemCondition.newItem,
    ),
    await db.addItem(
      name: ru ? 'Налобный фонарь' : 'Headlamp',
      weightGrams: 86,
      categoryId: light,
      condition: ItemCondition.wornOut,
    ),
    await db.addItem(
      name: ru ? 'Пауэрбанк на 20000 мАч' : 'Power bank 20000 mAh',
      weightGrams: 412,
      categoryId: light,
      condition: ItemCondition.needsReplacement,
    ),
    await db.addItem(
      name: ru ? 'Шоколад' : 'Chocolate',
      weightGrams: 100,
      categoryId: cats[PackType.food]!.id,
      condition: ItemCondition.newItem,
      quantity: 5,
    ),
    await db.addItem(
      name: ru ? 'Вода' : 'Water',
      weightGrams: 1500,
      categoryId: cats[PackType.water]!.id,
      condition: ItemCondition.newItem,
    ),
    await db.addItem(
      name: ru ? 'Мембранная куртка' : 'Rain jacket',
      weightGrams: 380,
      condition: ItemCondition.newItem,
      packType: PackType.gear,
      worn: true,
    ),
  ];
  final trip = await db.createTrip(
    name: ru ? 'Кольцевой маршрут по Хибинам через перевалы' : 'Khibiny loop over the high passes',
    targetWeightGrams: 3000,
    startDate: DateTime(2026, 7, 12),
    endDate: DateTime(2026, 7, 19),
  );
  await db.createTrip(name: ru ? 'Карелия' : 'Karelia');
  await db.setActiveTrip(trip);
  for (final id in ids) {
    await db.setItemPacked(id, true);
  }
  await db.setInBag(trip, ids.first, true);
}
