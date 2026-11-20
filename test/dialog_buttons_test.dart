import 'package:backpack/common/dialog_buttons.dart';
import 'package:backpack/common/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpDialog(WidgetTester tester, {required double width, double textScale = 1}) async {
    tester.view.physicalSize = Size(width * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: AlertDialog(
          title: const Text('Целевой вес рюкзака'),
          actions: [DialogButtons(onCancel: () {}, confirmLabel: 'Сохранить', onConfirm: () {})],
        ),
      ),
    ));
  }

  for (final (width, textScale) in [(411.0, 1.0), (384.0, 1.0), (320.0, 1.0), (384.0, 2.0)]) {
    testWidgets('the label stays on one line inside its button: ${width}dp, font x$textScale', (tester) async {
      await pumpDialog(tester, width: width, textScale: textScale);

      final label = find.text('Сохранить');
      final button = tester.getRect(find.byType(FilledButton));
      final text = Rect.fromPoints(tester.getTopLeft(label), tester.getBottomRight(label));

      expect(text.left, greaterThanOrEqualTo(button.left));
      expect(text.right, lessThanOrEqualTo(button.right));
      expect(text.height, lessThan(14 * textScale * 1.5), reason: 'more than one line');
    });
  }

  testWidgets('the buttons are equally wide and both respond', (tester) async {
    var cancelled = false;
    var confirmed = false;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ru'),
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: AlertDialog(
          actions: [
            DialogButtons(
              onCancel: () => cancelled = true,
              confirmLabel: 'Удалить',
              onConfirm: () => confirmed = true,
              dangerous: true,
            ),
          ],
        ),
      ),
    ));

    expect(tester.getSize(find.byType(TextButton)).width, tester.getSize(find.byType(FilledButton)).width);
    await tester.tap(find.text('Отмена'));
    await tester.tap(find.text('Удалить'));
    expect(cancelled, isTrue);
    expect(confirmed, isTrue);
  });
}
