import 'package:flutter/material.dart';

import '../data/database.dart';
import 'item_name.dart';
import 'l10n.dart';
import 'open_product_link.dart';
import 'product_link.dart';
import 'theme.dart';
import 'weight_format.dart';

/// Shows a calm, structured preview sheet for [item] — condition, weight
/// calculation role, full description, direct product link and an Edit
/// button — so list rows stay uncluttered on a single line.
Future<void> showItemDetailsSheet(
  BuildContext context, {
  required Item item,
  required String? categoryName,
  required VoidCallback onEdit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _ItemDetailsSheet(
      item: item,
      categoryName: categoryName,
      onEdit: () {
        Navigator.pop(sheetContext);
        onEdit();
      },
    ),
  );
}

class _ItemDetailsSheet extends StatelessWidget {
  const _ItemDetailsSheet({
    required this.item,
    required this.categoryName,
    required this.onEdit,
  });

  final Item item;
  final String? categoryName;
  final VoidCallback onEdit;

  String _weightRoleText(AppLocalizations l) {
    final parts = <String>[
      if (item.worn) l.wornBadge,
      if (item.consumable == true) l.fieldConsumable,
    ];
    return parts.isEmpty ? l.inBackpack : parts.join(', ');
  }

  String _linkHostLabel(Uri uri, AppLocalizations l) {
    final host = uri.host.replaceFirst(RegExp(r'^www\.', caseSensitive: false), '');
    return host.isEmpty ? l.openProductLink : host;
  }

  Future<void> _openLink(BuildContext context, Uri link) => openExternalProductLink(context, link);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = AppColors.textSecondary.withValues(alpha: 0.6);
    final softTile = AppColors.textPrimary.withValues(alpha: AppColors.isDark ? 0.06 : 0.055);
    final description = item.description?.trim();
    final link = item.productLink == null ? null : parseProductLink(item.productLink!);
    final totalWeight = formatWeight(context, item.weightGrams * item.quantity);
    final subtitleParts = <String>[
      if (categoryName != null && categoryName!.isNotEmpty) categoryName!,
      totalWeight,
    ];
    final conditionColor = colorForCondition(item.condition);

    final conditionCard = _DetailTile(
      background: softTile,
      label: l.condition,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ConditionDot(condition: item.condition),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              conditionLabel(l, item.condition),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: conditionColor,
              ),
            ),
          ),
        ],
      ),
    );

    final weightRoleCard = _DetailTile(
      background: softTile,
      label: l.weightRoleLabel,
      child: Text(
        _weightRoleText(l),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
      ),
    );

    final editButton = FilledButton(
      onPressed: onEdit,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 14, fontWeight: FontWeight.w600),
      ),
      child: Text(l.edit),
    );

    final linkButton = link == null
        ? null
        : FilledButton.tonal(
            onPressed: () => _openLink(context, link),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent.withValues(alpha: AppColors.isDark ? 0.16 : 0.12),
              foregroundColor: AppColors.accent,
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontFamily: appFont, fontSize: 14, fontWeight: FontWeight.w600),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _linkHostLabel(link, l),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.north_east, size: 15),
              ],
            ),
          );

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                            children: [
                              TextSpan(text: item.name),
                              if (item.quantity > 1)
                                TextSpan(
                                  text: ' ${l.quantitySuffix(item.quantity)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.normal,
                                    color: muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitleParts.join(' · '),
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      tooltip: l.cancel,
                      style: IconButton.styleFrom(
                        backgroundColor: softTile,
                        foregroundColor: muted,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final stacked = constraints.maxWidth < 300 || scale >= 1.5;
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [conditionCard, const SizedBox(height: 8), weightRoleCard],
                    );
                  }
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: conditionCard),
                        const SizedBox(width: 10),
                        Expanded(child: weightRoleCard),
                      ],
                    ),
                  );
                },
              ),
              if (description != null && description.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppColors.textSecondary.withValues(alpha: 0.8),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              if (linkButton != null)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = MediaQuery.textScalerOf(context).scale(1);
                    final stacked = constraints.maxWidth < 310 || scale >= 1.5;
                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [linkButton, const SizedBox(height: 8), editButton],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: linkButton),
                        const SizedBox(width: 10),
                        Expanded(child: editButton),
                      ],
                    );
                  },
                )
              else
                editButton,
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.background,
    required this.label,
    required this.child,
  });

  final Color background;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary.withValues(alpha: 0.58),
            ),
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}
