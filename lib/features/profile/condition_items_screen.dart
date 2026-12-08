import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/insets.dart';
import '../../common/item_details_sheet.dart';
import '../../common/l10n.dart';
import '../../common/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../add_item/add_item_screen.dart';
import '../gear_list/gear_list_screen.dart';

/// The gear in one condition ("Требует ремонта", "Под замену"), opened from
/// Профиль. A screen of its own, on top of Профиль, so the back arrow
/// returns there. The list stays live: fix an item and it leaves.
class ConditionItemsScreen extends ConsumerWidget {
  const ConditionItemsScreen({super.key, required this.condition});

  final ItemCondition condition;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final items = (ref.watch(allItemsProvider).value ?? const <Item>[])
        .where((i) => i.condition == condition)
        .toList();
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final categoryById = {for (final c in categories) c.id: c};

    return Scaffold(
      appBar: AppBar(title: Text(conditionLabel(l, condition))),
      body: items.isEmpty
          ? Center(child: Text(l.nothingFound, style: TextStyle(color: AppColors.textSecondary)))
          : ListView(
              padding: clearOfSystemBar(context, const EdgeInsets.fromLTRB(20, 8, 20, 20)),
              children: [
                for (final item in items)
                  FilteredItemRow(
                    item: item,
                    showIndicators: true,
                    categoryName: item.categoryId == null ? l.noCategory : categoryById[item.categoryId]?.localizedName(l),
                    onTap: () => showItemDetailsSheet(
                      context,
                      item: item,
                      categoryName:
                          item.categoryId == null ? l.noCategory : categoryById[item.categoryId]?.localizedName(l),
                      onEdit: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => AddItemScreen(editing: item)),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
