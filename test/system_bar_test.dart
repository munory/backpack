// Since Android 15 the app draws under the phone's own "back / home" bar:
// a screen's last button must still scroll out from under it.
import 'package:backpack/common/l10n.dart';
import 'package:backpack/common/primary_button.dart';
import 'package:backpack/common/theme.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/data/providers.dart';
import 'package:backpack/features/add_item/add_item_screen.dart';
import 'package:backpack/features/trips/create_trip_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  const systemBar = 48.0; // three-button navigation, in dp

  for (final (name, screen) in [
    ('Добавить вещь', () => const AddItemScreen()),
    ('Новый поход', () => const TripFormScreen()),
  ]) {
    testWidgets('$name: the main button scrolls clear of the system bar', (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      // A short screen, so the button starts below the fold.
      tester.view.physicalSize = const Size(384 * 3, 600 * 3);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(bottom: systemBar * 3);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(),
          locale: const Locale('ru'),
          supportedLocales: const [Locale('en'), Locale('ru')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: screen(),
        ),
      ));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 300));
      }

      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();

      final button = tester.getRect(find.byType(PrimaryButton));
      expect(button.bottom, lessThanOrEqualTo(600 - systemBar));
    });
  }
}
