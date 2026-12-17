import 'package:flutter/material.dart';

import '../data/database.dart';
import 'l10n.dart';
import 'theme.dart';

/// An item's name, with a muted "(N шт.)" suffix when there's more than
/// one — a separate color/weight from the name itself, so the count reads
/// as metadata rather than part of the name (unlike the earlier plain
/// "Name ×2", which read as one run of text in the same style).
///
/// Always a single line, truncated with an ellipsis — a long name is
/// expected to sit in a row that bottom-aligns a checkbox against the
/// name's own line box, and a wrapped second line broke that alignment
/// (the checkbox rode down to the wrapped line, next to "шт.)" instead of
/// the name itself).
/// [showQuantity] false drops the suffix where something else (the trip
/// quantity picker) already shows the count.
Widget itemNameText(Item item, {required TextStyle style, bool showQuantity = true}) {
  if (item.quantity <= 1 || !showQuantity) {
    return Text(item.name, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
  }
  // A Builder only to reach the current language — keeps this a plain
  // function rather than making every caller pass a context in.
  return Builder(
    builder: (context) => Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: item.name),
          TextSpan(
            text: ' ${context.l10n.quantitySuffix(item.quantity)}',
            style: TextStyle(
              fontWeight: FontWeight.normal,
              color: AppColors.textSecondary.withValues(alpha: 0.55),
              fontSize: (style.fontSize ?? 14) - 1,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

/// A small round dot marking an item's condition — ready (calm green),
/// needs repair (amber), or needs replacement (red) — keeping the list
/// clean on a single line.
class ConditionDot extends StatelessWidget {
  const ConditionDot({super.key, required this.condition, this.size = 6.5});

  final ItemCondition condition;
  final double size;

  Color get _color {
    final base = colorForCondition(condition);
    // Keep "ready" calm so attention naturally goes to repair/replace items.
    return condition == ItemCondition.newItem ? base.withValues(alpha: 0.72) : base;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: conditionLabel(context.l10n, condition),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Subtle matching outline icons placed next to an item's weight when it
/// affects pack-weight math (worn on body, consumable). Description and
/// product link live in the item details sheet instead of crowding the row.
class ItemWeightIndicators extends StatelessWidget {
  const ItemWeightIndicators({super.key, required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final worn = item.worn;
    final consumable = item.consumable == true;
    if (!worn && !consumable) return const SizedBox.shrink();

    final l = context.l10n;
    final color = AppColors.textSecondary.withValues(alpha: 0.54);
    return TooltipTheme(
      data: TooltipThemeData(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        margin: const EdgeInsets.symmetric(horizontal: 12),
        verticalOffset: 12,
        preferBelow: false,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.textPrimary.withValues(alpha: 0.18)),
        ),
        textStyle: TextStyle(
          fontFamily: appFont,
          color: AppColors.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (worn)
            Tooltip(
              message: l.wornLabel,
              child: _WeightModifierIcon(shape: _WeightModifierShape.shirt, color: color),
            ),
          if (consumable)
            Tooltip(
              message: l.fieldConsumable,
              child: _WeightModifierIcon(shape: _WeightModifierShape.flame, color: color),
            ),
        ],
      ),
    );
  }
}

/// Optional quiet context label below an item row (e.g. its category in
/// search results or its section in Unsorted). Ordinary category rows stay
/// on a single clean line.
class ItemStatusLine extends StatelessWidget {
  const ItemStatusLine({
    super.key,
    required this.item,
    this.detail,
  });

  final Item item;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final label = detail;
    if (label == null || label.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary.withValues(alpha: 0.55),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

enum _WeightModifierShape { shirt, flame }

/// Outlined shirt glyph used to identify worn items (both inline on rows and
/// as the badge icon of the Dashboard's "На себе" card).
class WornShirtIcon extends StatelessWidget {
  const WornShirtIcon({super.key, this.size = 16, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _WeightModifierPainter(_WeightModifierShape.shirt, color: color),
    );
  }
}

class _WeightModifierIcon extends StatelessWidget {
  const _WeightModifierIcon({required this.shape, required this.color});

  final _WeightModifierShape shape;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size.square(13),
      painter: _WeightModifierPainter(shape, color: color),
    );
  }
}

class _WeightModifierPainter extends CustomPainter {
  const _WeightModifierPainter(this.shape, {required this.color});

  final _WeightModifierShape shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shape == _WeightModifierShape.shirt ? _shirtPath() : _flamePath(), paint);
    canvas.restore();
  }

  Path _shirtPath() => Path()
    ..moveTo(8.5, 3.5)
    ..quadraticBezierTo(12, 6.8, 15.5, 3.5)
    ..lineTo(20.5, 5.8)
    ..lineTo(19, 10.5)
    ..lineTo(16.5, 9.6)
    ..lineTo(16.5, 20.5)
    ..lineTo(7.5, 20.5)
    ..lineTo(7.5, 9.6)
    ..lineTo(5, 10.5)
    ..lineTo(3.5, 5.8)
    ..close();

  Path _flamePath() => Path()
    ..moveTo(12, 21)
    ..cubicTo(16.2, 21, 19, 17.8, 19, 13.8)
    ..cubicTo(19, 9.8, 16, 6.8, 13.5, 3)
    ..cubicTo(12.6, 5.8, 10.8, 7.2, 10.5, 7.4)
    ..cubicTo(10.2, 6.2, 9.6, 5.2, 9.2, 4.5)
    ..cubicTo(6.6, 7.3, 5, 10.4, 5, 13.8)
    ..cubicTo(5, 17.8, 7.8, 21, 12, 21)
    ..close();

  @override
  bool shouldRepaint(_WeightModifierPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.color != color;
}
