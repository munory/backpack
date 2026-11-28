import 'package:backpack/common/narrow_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// How big 14-size text is drawn on a screen [width] dp wide.
  Future<double> drawnSize(WidgetTester tester, double width, {double systemFont = 1}) async {
    tester.view.physicalSize = Size(width * 3, 2400);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = systemFont;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    late double size;
    await tester.pumpWidget(MaterialApp(
      builder: fitTextToNarrowScreens,
      home: Builder(builder: (context) {
        size = MediaQuery.textScalerOf(context).scale(14);
        return const SizedBox();
      }),
    ));
    return size;
  }

  testWidgets('text keeps its size on her phone and wider', (tester) async {
    expect(await drawnSize(tester, 384), 14);
    expect(await drawnSize(tester, 360), 14);
  });

  testWidgets('on the smallest phones all text is 10% smaller', (tester) async {
    expect(await drawnSize(tester, 320), closeTo(12.6, 0.001));
  });

  testWidgets('a larger system font still counts, the shrink goes on top', (tester) async {
    expect(await drawnSize(tester, 320, systemFont: 1.3), closeTo(14 * 1.3 * 0.9, 0.001));
  });
}
