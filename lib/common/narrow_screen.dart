import 'package:flutter/widgets.dart';

/// Below this width (dp) every text in the app is drawn a little smaller.
const narrowScreenWidth = 360.0;
const _narrowTextShrink = 0.9;

/// For MaterialApp.builder: on the smallest phones (under 360 dp) all text
/// is 10% smaller, so screens don't run into their edges. It applies on top
/// of the phone's own font size setting, never instead of it. 10% is the
/// most it takes: the smallest labels (11) land near 10, about the floor
/// for readable text.
Widget fitTextToNarrowScreens(BuildContext context, Widget? child) {
  final media = MediaQuery.of(context);
  if (media.size.width >= narrowScreenWidth) return child!;
  return MediaQuery(
    data: media.copyWith(textScaler: _ShrunkTextScaler(media.textScaler, _narrowTextShrink)),
    child: child!,
  );
}

/// The phone's own text scaling, then [factor] on top.
class _ShrunkTextScaler extends TextScaler {
  const _ShrunkTextScaler(this.base, this.factor);

  final TextScaler base;
  final double factor;

  @override
  double scale(double fontSize) => base.scale(fontSize) * factor;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * factor;

  @override
  bool operator ==(Object other) => other is _ShrunkTextScaler && other.base == base && other.factor == factor;

  @override
  int get hashCode => Object.hash(base, factor);
}
