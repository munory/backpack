import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/narrow_screen.dart';
import 'package:backpack/common/navigation.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/common/weight_format.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/intro/everyday_splash_screen.dart';
import 'package:backpack/features/intro/first_launch_intro_screen.dart';
import 'package:backpack/features/intro/start_setup_screen.dart';
import 'package:backpack/main.dart';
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

  Future<({AppDatabase db, ProviderContainer container})> makeEnv() async {
    final db = AppDatabase.forTesting(NativeDatabase.memory(), seedLanguage: 'ru');
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    return (db: db, container: container);
  }

  testWidgets(
    'fresh first launch: intro Skip -> StartSetupScreen trims unchecked starters, saves units, enters Inventory',
    (tester) async {
      final env = await makeEnv();
      final prevLang = appLanguage.value;
      final prevUnit = appWeightUnit.value;
      addTearDown(() {
        appLanguage.value = prevLang;
        appWeightUnit.value = prevUnit;
      });
      appLanguage.value = AppLanguage.ru;
      appWeightUnit.value = null;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: env.container,
          child: const BackpackApp(showLaunchFlow: true, initialHasSeenIntro: false),
        ),
      );
      // Advance past 0.55 s so the Skip pill appears.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(FirstLaunchIntroScreen), findsOneWidget);
      expect(find.text('Пропустить'), findsOneWidget);

      await tester.tap(find.text('Пропустить'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      // Fresh closet (0 items) lands on StartSetupScreen.
      expect(find.byType(StartSetupScreen), findsOneWidget);
      expect(find.text('Настроим инвентарь'), findsOneWidget);
      expect(find.text('Создать 6 категорий'), findsOneWidget);

      // Uncheck Еда and Вода, and switch weight units to oz, lb.
      await tester.tap(find.text('Еда'));
      await tester.tap(find.text('Вода'));
      await tester.ensureVisible(find.text('oz, lb'));
      await tester.pump();
      await tester.tap(find.text('oz, lb'));
      await tester.pump();

      expect(find.text('Создать 4 категории'), findsOneWidget);

      await tester.tap(find.text('Создать 4 категории'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(HomeShell), findsOneWidget);
      expect(env.container.read(currentTabProvider), 1);

      final settings = await tester.runAsync(() => env.db.select(env.db.appSettings).getSingle());
      final cats = await tester.runAsync(() => env.db.select(env.db.categories).get());
      expect(settings!.hasSeenIntro, isTrue);
      expect(settings.weightUnit, WeightUnit.imperial);
      expect(
        cats!.map((c) => c.starterKey).toSet(),
        {StarterCategory.packs, StarterCategory.sleep, StarterCategory.kitchen, StarterCategory.clothing},
      );
    },
  );

  testWidgets('StartSetupScreen Clear all -> Start with an empty list clears empty starters', (tester) async {
    final env = await makeEnv();
    final prevLang = appLanguage.value;
    final prevUnit = appWeightUnit.value;
    addTearDown(() {
      appLanguage.value = prevLang;
      appWeightUnit.value = prevUnit;
    });
    appLanguage.value = AppLanguage.ru;
    appWeightUnit.value = null;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: UncontrolledProviderScope(
          container: env.container,
          child: const BackpackApp(showLaunchFlow: true, initialHasSeenIntro: false),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Backpack'), findsOneWidget);
    expect(find.text('Пора в поход?'), findsOneWidget);
    expect(find.text('В путь'), findsOneWidget);

    await tester.tap(find.text('В путь'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump();

    expect(find.byType(StartSetupScreen), findsOneWidget);
    await tester.tap(find.text('Снять все'));
    await tester.pump();
    expect(find.text('Выбрать все'), findsOneWidget);
    expect(find.text('Начать с пустого списка'), findsOneWidget);

    await tester.tap(find.text('Начать с пустого списка'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump();

    expect(find.byType(HomeShell), findsOneWidget);
    final cats = await tester.runAsync(() => env.db.select(env.db.categories).get());
    final settings = await tester.runAsync(() => env.db.select(env.db.appSettings).getSingle());
    expect(cats, isEmpty);
    expect(settings!.hasSeenIntro, isTrue);
  });

  testWidgets('existing install with items skips StartSetupScreen and keeps categories untouched', (tester) async {
    final env = await makeEnv();
    final prevLang = appLanguage.value;
    addTearDown(() => appLanguage.value = prevLang);
    appLanguage.value = AppLanguage.ru;

    await tester.runAsync(
      () => env.db.addItem(
        name: 'Палатка',
        weightGrams: 1200,
        condition: ItemCondition.newItem,
        packType: PackType.gear,
      ),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: UncontrolledProviderScope(
          container: env.container,
          child: const BackpackApp(showLaunchFlow: true, initialHasSeenIntro: false),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('В путь'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump();

    expect(find.byType(StartSetupScreen), findsNothing);
    expect(find.byType(HomeShell), findsOneWidget);
    final settings = await tester.runAsync(() => env.db.select(env.db.appSettings).getSingle());
    final cats = await tester.runAsync(() => env.db.select(env.db.categories).get());
    expect(settings!.hasSeenIntro, isTrue);
    expect(cats!.length, 6);
  });

  testWidgets('returning launch plays EverydaySplashScreen then dismisses into HomeShell', (tester) async {
    final env = await makeEnv();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: env.container,
        child: const BackpackApp(showLaunchFlow: true, initialHasSeenIntro: true),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(EverydaySplashScreen), findsOneWidget);
    expect(find.byType(BackpackPatchIcon), findsOneWidget);
    expect(find.byType(BackpackTrailLoader), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.byType(BackpackTrailLoader), findsNothing);
  });

  testWidgets('Profile -> Watch intro replays V8.2 intro and returns straight to Profile', (tester) async {
    final env = await makeEnv();
    final prevLang = appLanguage.value;
    addTearDown(() => appLanguage.value = prevLang);
    appLanguage.value = AppLanguage.ru;
    env.container.read(currentTabProvider.notifier).state = 3;

    tester.view.physicalSize = const Size(1152, 2600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: UncontrolledProviderScope(
          container: env.container,
          child: const BackpackApp(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 300));

    final watchIntro = find.text('Показать заставку');
    await tester.scrollUntilVisible(watchIntro, 200);
    await tester.tap(watchIntro);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(FirstLaunchIntroScreen), findsOneWidget);
    expect(find.text('Пора в поход?'), findsOneWidget);

    await tester.tap(find.text('В путь'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(FirstLaunchIntroScreen), findsNothing);
    expect(find.byType(StartSetupScreen), findsNothing);
    expect(find.text('Профиль'), findsAtLeastNWidgets(1));
  });

  for (final lang in ['ru', 'en']) {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      for (final phone in [(width: 320.0, font: 1.0), (width: 384.0, font: 2.0)]) {
        testWidgets(
          'intro, start setup & splash fit cleanly: $lang · ${mode.name} · ${phone.width.toInt()}dp · ×${phone.font}',
          (tester) async {
            final env = await makeEnv();
            final prevMode = appThemeMode.value;
            addTearDown(() => appThemeMode.value = prevMode);
            appThemeMode.value = mode;

            tester.view.physicalSize = Size(phone.width * 3, 760 * 3);
            tester.view.devicePixelRatio = 3;
            addTearDown(tester.view.reset);

            final problems = <String>[];
            final prevOnError = FlutterError.onError;
            FlutterError.onError = (details) => problems.add(details.exceptionAsString());
            try {
              Widget wrap(Widget home, {bool disableAnimations = false}) => UncontrolledProviderScope(
                    container: env.container,
                    child: MaterialApp(
                      theme: buildAppTheme(),
                      locale: Locale(lang),
                      supportedLocales: const [Locale('en'), Locale('ru')],
                      localizationsDelegates: AppLocalizations.localizationsDelegates,
                      builder: (context, child) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(phone.font),
                          disableAnimations: disableAnimations,
                        ),
                        child: Builder(builder: (context) => fitTextToNarrowScreens(context, child)),
                      ),
                      home: home,
                    ),
                  );

              // Check V8.2 intro across unfolding map (0.35s), trail walk (2.4s), and finale (8.1s)
              for (final ts in [0.35, 2.4, 8.1]) {
                await tester.pumpWidget(
                  wrap(
                    FirstLaunchIntroScreen(
                      onComplete: () {},
                      finaleImage: null,
                      initialTimeSeconds: ts,
                      enableHaptics: false,
                      enableAudio: false,
                    ),
                  ),
                );
                await tester.pump(const Duration(milliseconds: 50));
              }

              // Check StartSetupScreen layout & status bar contrast
              await tester.pumpWidget(wrap(StartSetupScreen(onComplete: ({required bool launchImport}) {})));
              await tester.pump(const Duration(milliseconds: 50));
              final setupOverlay = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
                find.descendant(
                  of: find.byType(StartSetupScreen),
                  matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
                ),
              );
              expect(
                setupOverlay.value,
                mode == AppThemeMode.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
              );

              // Check EverydaySplashScreen layout
              await tester.pumpWidget(
                wrap(
                  const EverydaySplashScreen(
                    minDisplayDuration: Duration(milliseconds: 50),
                    child: SizedBox.shrink(),
                  ),
                  disableAnimations: true,
                ),
              );
              await tester.pump(const Duration(milliseconds: 20));
              await tester.pump(const Duration(milliseconds: 100));
            } finally {
              FlutterError.onError = prevOnError;
            }
            expect(problems, isEmpty);
          },
        );
      }
    }
  }

  for (final tablet in [
    (name: 'portrait 600x960', w: 600.0, h: 960.0, font: 1.0, maxBtn: 360.0),
    (name: 'landscape 960x600', w: 960.0, h: 600.0, font: 1.0, maxBtn: 300.0),
    (name: 'landscape 960x600 ×2', w: 960.0, h: 600.0, font: 2.0, maxBtn: 300.0),
  ]) {
    testWidgets('intro & start setup fit cleanly on tablet (${tablet.name})', (tester) async {
      final env = await makeEnv();
      tester.view.physicalSize = Size(tablet.w * 2, tablet.h * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final problems = <String>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) => problems.add(details.exceptionAsString());
      try {
        Widget wrap(Widget home) => UncontrolledProviderScope(
              container: env.container,
              child: MaterialApp(
                theme: buildAppTheme(),
                locale: const Locale('ru'),
                supportedLocales: const [Locale('en'), Locale('ru')],
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(tablet.font),
                    disableAnimations: true,
                  ),
                  child: Builder(builder: (context) => fitTextToNarrowScreens(context, child)),
                ),
                home: home,
              ),
            );

        await tester.pumpWidget(
          wrap(
            FirstLaunchIntroScreen(
              onComplete: () {},
              finaleImage: null,
              enableHaptics: false,
              enableAudio: false,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        final ctaRect = tester.getRect(find.byType(FilledButton));
        expect(ctaRect.width, lessThanOrEqualTo(tablet.maxBtn + 0.5));
        expect(find.byType(BackpackPatchIcon), findsNothing);
        expect(find.text('Backpack'), findsOneWidget);

        await tester.pumpWidget(wrap(StartSetupScreen(onComplete: ({required bool launchImport}) {})));
        await tester.pump(const Duration(milliseconds: 50));
      } finally {
        FlutterError.onError = prevOnError;
      }
      expect(problems, isEmpty);
    });
  }
}
