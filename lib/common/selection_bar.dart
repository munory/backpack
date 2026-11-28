import 'package:flutter/material.dart';

import 'l10n.dart';
import 'theme.dart';

/// One thing that can be done with the selected items.
class SelectionAction {
  const SelectionAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// The panel above the tab bar while items are selected: how many, a way
/// out, and what can be done with them.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.onCancel,
    required this.actions,
  });

  final int count;
  final VoidCallback onCancel;
  final List<SelectionAction> actions;

  Widget _stackedAction(SelectionAction action) {
    return TextButton(
      onPressed: action.onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(action.icon, size: 18),
          const SizedBox(height: 4),
          Text(action.label, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final countLabel = Text(l.selectedCount(count), style: const TextStyle(fontWeight: FontWeight.w600));
    final closeButton = IconButton(
      icon: const Icon(Icons.close, size: 20),
      tooltip: l.cancel,
      onPressed: onCancel,
    );
    final singleAction = actions.length == 1 ? actions.single : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: singleAction != null
          ? Row(
              children: [
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      countLabel,
                      TextButton.icon(
                        onPressed: singleAction.onTap,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        icon: Icon(singleAction.icon, size: 18),
                        label: Text(singleAction.label, textAlign: TextAlign.center),
                      ),
                    ],
                  ),
                ),
                closeButton,
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [const SizedBox(width: 12), Expanded(child: countLabel), closeButton]),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final action in actions) Expanded(child: _stackedAction(action)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// The round mark in front of a row while selecting. Deliberately unlike the
/// "packed" checkbox: a filled circle with a tick, so choosing rows never
/// reads as packing them.
class SelectionMark extends StatelessWidget {
  const SelectionMark({super.key, required this.selected, this.width = 32, this.height = 30});

  final bool selected;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 2.5),
          child: Container(
            width: 17,
            height: 17,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? AppColors.accent : Colors.transparent,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.textPrimary.withValues(alpha: 0.35),
                width: 1.3,
              ),
            ),
            child: selected ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
          ),
        ),
      ),
    );
  }
}
