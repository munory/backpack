import 'package:flutter/material.dart';

import 'l10n.dart';
import 'theme.dart';

/// Отмена and the main action, side by side and equally wide, for the bottom
/// of a dialog. Null callbacks disable a button (while busy).
class DialogButtons extends StatelessWidget {
  const DialogButtons({
    super.key,
    required this.onCancel,
    required this.confirmLabel,
    required this.onConfirm,
    this.dangerous = false,
  });

  final VoidCallback? onCancel;
  final String confirmLabel;
  final VoidCallback? onConfirm;
  final bool dangerous;

  // The default side padding of 24 leaves too little room for "Сохранить"
  // on a phone of ordinary width.
  static const _padding = EdgeInsets.symmetric(horizontal: 8);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: onCancel,
            style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary, padding: _padding),
            child: _Label(context.l10n.cancel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            // Pinned: M3 would otherwise tint it toward the seed's palette.
            style: FilledButton.styleFrom(
              backgroundColor: dangerous ? AppColors.overWeight : AppColors.accent,
              padding: _padding,
            ),
            onPressed: onConfirm,
            child: _Label(confirmLabel),
          ),
        ),
      ],
    );
  }
}

/// Always one line: on a narrow screen or with a large system font the text
/// gets a little smaller instead of breaking mid-word.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
  }
}
