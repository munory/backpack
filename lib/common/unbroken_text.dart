import 'package:flutter/material.dart';

/// Text that may wrap between words but never inside one. When its longest
/// word is wider than the space ("Неразобранное" on a narrow phone with a
/// large font), the whole text gets just small enough for that word to fit,
/// instead of Flutter splitting it as "Неразобранно / е".
class UnbrokenText extends StatelessWidget {
  const UnbrokenText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final widest = _widestWord(style, scaler, Directionality.of(context));
      final room = constraints.maxWidth;
      final shrink = room.isFinite && widest > room ? room / widest : 1.0;
      return Text(text, style: style.copyWith(fontSize: style.fontSize! * shrink));
    });
  }

  double _widestWord(TextStyle style, TextScaler scaler, TextDirection direction) {
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    // A hair of slack against rounding, so the fitted word doesn't wrap anyway.
    return widest + 1;
  }
}
