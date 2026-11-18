import 'package:flutter/material.dart';

import 'l10n.dart';
import 'theme.dart';

/// One thing that can be done with the selected items.
class SelectionAction {
  const SelectionAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.dangerous = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool dangerous;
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

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(l.selectedCount(count), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: l.cancel,
                onPressed: onCancel,
              ),
            ],
          ),
          Row(
            children: [
              for (final action in actions)
                Expanded(
                  child: TextButton.icon(
                    onPressed: action.onTap,
                    style: TextButton.styleFrom(
                      foregroundColor: action.dangerous ? AppColors.overWeight : AppColors.accent,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    icon: Icon(action.icon, size: 18),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(action.label)),
                  ),
                ),
            ],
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
