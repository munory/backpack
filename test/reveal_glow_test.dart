import 'package:backpack/common/reveal_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool play, bool reduceMotion = false}) =>
      tester.pumpWidget(MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: RevealGlow(play: play, child: const Text('Газовый баллон')),
        ),
      ));

  /// The decorations the glow paints right now, outermost first.
  List<BoxDecoration> layers(WidgetTester tester) => [
        for (final box in tester.widgetList<DecoratedBox>(
          find.ancestor(of: find.text('Газовый баллон'), matching: find.byType(DecoratedBox)),
        ))
          box.decoration as BoxDecoration,
      ];

  testWidgets('a band of light crosses first, then only a tint is left, then nothing', (tester) async {
    await pump(tester, play: false);
    expect(layers(tester), isEmpty);

    await pump(tester, play: true);
    await tester.pump(const Duration(milliseconds: 400));
    expect(layers(tester).any((d) => d.gradient != null), isTrue, reason: 'the light is crossing');

    await tester.pump(const Duration(milliseconds: 1000));
    expect(layers(tester).any((d) => d.gradient != null), isFalse);
    expect(layers(tester).single.color!.a, greaterThan(0), reason: 'the warmth is melting');

    await tester.pump(revealGlowDuration);
    expect(layers(tester), isEmpty);
  });

  testWidgets('it plays once: staying on doesn\'t replay it', (tester) async {
    await pump(tester, play: true);
    await tester.pump(revealGlowDuration + const Duration(milliseconds: 100));
    await pump(tester, play: true);
    await tester.pump(const Duration(milliseconds: 400));
    expect(layers(tester), isEmpty);
  });

  testWidgets('with "reduce motion" there is no moving light, only the tint', (tester) async {
    await pump(tester, play: true, reduceMotion: true);
    await tester.pump(const Duration(milliseconds: 400));
    expect(layers(tester).single.gradient, isNull);
    expect(layers(tester).single.color!.a, greaterThan(0));
    await tester.pump(revealGlowDuration);
  });
}
