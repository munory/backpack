import 'package:flutter/material.dart';

import '../data/database.dart';
import 'app_checkbox.dart';
import 'dialog_buttons.dart';
import 'l10n.dart';
import 'theme.dart';

/// Deletes an item for good — after asking, unless "Больше не спрашивать"
/// was ticked once (Профиль turns the question back on). True if deleted.
Future<bool> deleteItemWithConfirmation(BuildContext context, AppDatabase db, Item item) async {
  final settings = await db.select(db.appSettings).getSingle();
  if (settings.confirmItemDelete) {
    if (!context.mounted) return false;
    final l = context.l10n;
    var dontAsk = false;
    final ok = await _confirm(
      context,
      title: l.deleteItemTitle(item.name),
      body: l.cantBeUndone,
      extra: StatefulBuilder(
        builder: (context, setState) => InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => setState(() => dontAsk = !dontAsk),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                AppCheckbox(value: dontAsk, onChanged: (v) => setState(() => dontAsk = v)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(l.dontAskAgain, style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!ok) return false;
    if (dontAsk) await db.updateConfirmItemDelete(false);
  }
  await db.deleteItem(item.id);
  return true;
}

/// Deletes several selected items — always asking, whatever the setting for
/// single items: a slip here costs much more. True if deleted.
Future<bool> deleteItemsWithConfirmation(BuildContext context, AppDatabase db, List<int> ids) async {
  final l = context.l10n;
  final ok = await _confirm(context, title: l.deleteItemsTitle(l.itemCount(ids.length)), body: l.cantBeUndone);
  if (ok) await db.deleteItems(ids);
  return ok;
}

/// Always asks before deleting a category. Categories with subcategories
/// require moving or deleting their children first.
Future<void> deleteCategoryWithConfirmation(
  BuildContext context,
  AppDatabase db,
  Category category,
) async {
  final hasChildren =
      await (db.select(db.categories)..where((c) => c.parentId.equals(category.id))).get();
  if (!context.mounted) return;
  final l = context.l10n;
  if (hasChildren.isNotEmpty) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(
          l.categoryHasChildren,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l.gotIt)),
        ],
      ),
    );
    return;
  }
  final itemCount = await db.countCategoryItems(category.id);
  if (!context.mounted) return;
  final choice = await showDialog<_CategoryDeletion>(
    context: context,
    builder: (_) => _CategoryDeleteDialog(name: category.localizedName(l), itemCount: itemCount),
  );
  if (choice != null) {
    await db.deleteCategory(category.id, withItems: choice == _CategoryDeletion.deleteItems);
  }
}

enum _CategoryDeletion { keepItems, deleteItems }

class _CategoryDeleteDialog extends StatefulWidget {
  const _CategoryDeleteDialog({required this.name, required this.itemCount});

  final String name;
  final int itemCount;

  @override
  State<_CategoryDeleteDialog> createState() => _CategoryDeleteDialogState();
}

class _CategoryDeleteDialogState extends State<_CategoryDeleteDialog> {
  var _choice = _CategoryDeletion.keepItems;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final hasItems = widget.itemCount > 0;
    final deleteItems = _choice == _CategoryDeletion.deleteItems;
    final theme = Theme.of(context);
    final confirmLabel = switch ((hasItems, deleteItems)) {
      (false, _) => l.delete,
      (true, false) => l.deleteCategoryAction,
      (true, true) => l.deleteCategoryWithItemsAction,
    };

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      titleTextStyle: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      title: Text(l.deleteCategoryTitle(widget.name)),
      contentPadding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      content: hasItems
          ? RadioGroup<_CategoryDeletion>(
              groupValue: _choice,
              onChanged: (choice) {
                if (choice != null) setState(() => _choice = choice);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6, right: 6, bottom: 4),
                    child: Text(l.deleteCategoryItemCount(l.itemCount(widget.itemCount))),
                  ),
                  RadioListTile(
                    value: _CategoryDeletion.keepItems,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.deleteCategoryOnly),
                    subtitle: Text(l.deleteCategoryBody),
                  ),
                  RadioListTile(
                    value: _CategoryDeletion.deleteItems,
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.deleteCategoryAndItems),
                    subtitle: Text(l.deleteCategoryAndItemsBody),
                  ),
                ],
              ),
            )
          : null,
      actionsPadding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      actions: [
        DialogButtons(
          onCancel: () => Navigator.pop(context),
          confirmLabel: confirmLabel,
          onConfirm: () => Navigator.pop(context, _choice),
          dangerous: deleteItems || !hasItems,
        ),
      ],
    );
  }
}

/// "Delete X?" with Отмена and a red Удалить — true if confirmed.
Future<bool> _confirm(BuildContext context, {required String title, required String body, Widget? extra}) async {
  final l = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(body, style: TextStyle(color: AppColors.textPrimary, fontSize: 14)),
          if (extra != null) ...[const SizedBox(height: 12), extra],
        ],
      ),
      actions: [
        DialogButtons(
          onCancel: () => Navigator.pop(context, false),
          confirmLabel: l.delete,
          onConfirm: () => Navigator.pop(context, true),
          dangerous: true,
        ),
      ],
    ),
  );
  return ok ?? false;
}
