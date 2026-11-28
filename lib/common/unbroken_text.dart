import 'package:flutter/material.dart';

/// Text that may wrap between words but never inside one. When a single
/// word is wider than the space ("Неразобранное" on a narrow phone), the
/// text stays on one line and ends with "…" instead of Flutter splitting it
/// as "Неразобранно / е". It keeps its size either way: a title shrunk to
/// fit looked out of place next to its neighbours.
class UnbrokenText extends StatelessWidget {
  const UnbrokenText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(builder: (context, constraints) {
      final room = constraints.maxWidth;
      final fits = !room.isFinite || _widestWord(style, scaler, Directionality.of(context)) <= room;
      return fits
          ? Text(text, style: style)
          : Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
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
    return widest;
  }
}
