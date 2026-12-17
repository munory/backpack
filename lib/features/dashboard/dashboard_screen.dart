import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/category_card.dart';
import '../../common/category_form_sheet.dart';
import '../../common/dialog_buttons.dart';
import '../../common/empty_state.dart';
import '../../common/input_decoration.dart';
import '../../common/item_details_sheet.dart';
import '../../common/item_name.dart';
import '../../common/l10n.dart';
import '../../common/navigation.dart';
import '../../common/text_format.dart';
import '../../common/selection_bar.dart';
import '../../common/theme.dart';
import '../../common/trip_switcher.dart';
import '../../common/weight_breakdown.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../add_item/add_item_screen.dart';
import '../packing/packing_screen.dart';

enum _WeightView { total, base }

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _WeightView _view = _WeightView.total;

  /// Items picked with a long press; empty = not selecting.
  final _selected = <int>{};

  void _toggleSelected(Item item) => setState(() {
        if (!_selected.remove(item.id)) _selected.add(item.id);
      });

  void _clearSelection() => setState(_selected.clear);

  Future<void> _removeSelectedFromTrip() async {
    await ref.read(databaseProvider).setItemsPacked(_selected.toList(), false);
    if (mounted) _clearSelection();
  }

  Future<void> _showSetTargetDialog(BuildContext context, WidgetRef ref, Trip trip) async {
    final unit = weightUnitOf(context);
    final perUnit = gramsPerBigUnit(unit);
    final l = context.l10n;
    final initialText = trip.targetWeightGrams == null
        ? ''
        : formatInputNumber(trip.targetWeightGrams! / perUnit, languageCode: l.localeName);
    final controller = TextEditingController(text: initialText);
    final result = await showDialog<double?>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.targetWeightTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(l.weightIn(bigUnitLabel(l, unit))),
            SizedBox(
              height: kFieldHeight,
              child: TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: appFieldDecoration(),
              ),
            ),
            if (trip.targetWeightGrams != null) ...[
              const SizedBox(height: 6),
              Text(
                l.clearTargetHint,
                style: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.6), fontSize: 12),
              ),
            ],
          ],
        ),
        actions: [
          DialogButtons(
            onCancel: () => Navigator.pop(context),
            confirmLabel: l.save,
            onConfirm: () {
              // Save always pops a real number — 0 stands for "cleared the
              // field" (there's no separate remove-target button). Cancel
              // pops null, so the two stay distinguishable.
              final parsed = parseInputNumber(controller.text);
              Navigator.pop(context, parsed ?? 0.0);
            },
          ),
        ],
      ),
    );

    // Saved untouched: keep the exact stored grams rather than the rounded
    // value shown (23 kg shown as 50.71 lb would come back as 23.002 kg).
    if (result == null || controller.text == initialText) return;
    final db = ref.read(databaseProvider);
    if (result <= 0) {
      await db.updateTripTarget(trip.id, null);
    } else {
      await db.updateTripTarget(trip.id, (result * perUnit).round());
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(activeTripProvider).value;
    final totalGrams = ref.watch(totalWeightProvider);
    final wornGrams = ref.watch(wornWeightProvider);
    final byType = ref.watch(weightByPackTypeProvider);
    // Categories are shared master data — unlike the Gear list (whole
    // closet), an empty category here just means nothing from it is packed
    // for this trip yet, so it shouldn't take up space on the dashboard.
    final rootTotals = ref.watch(rootCategoryTotalsProvider).where((e) => e.weightGrams > 0).toList();
    final itemsAsync = ref.watch(activeTripItemsProvider);
    // The trip's items carry the *trip's* quantity (see
    // activeTripItemsProvider); editing or copying must start from the
    // real closet row, or saving would overwrite how many you own.
    final closetById = {for (final i in ref.watch(allItemsProvider).value ?? const <Item>[]) i.id: i};
    final l = context.l10n;

    if (rootTotals.isEmpty) {
      final empty = EmptyStateView(
        icon: Icons.backpack_outlined,
        title: l.emptyPackTitle,
        subtitle: l.emptyPackSubtitle,
        ctaLabel: l.goToInventory,
        ctaIcon: Icons.arrow_forward,
        onCta: () => ref.read(currentTabProvider.notifier).state = 1,
      );
      if (trip == null) return empty;
      // Keep the trip switcher even on an empty trip — a freshly created
      // trip starts empty, and you may just want to switch back.
      return SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: _TripSwitcher(trip: trip),
            ),
            Expanded(child: empty),
          ],
        ),
      );
    }

    final targetGrams = trip!.targetWeightGrams;
    final isOverweight = targetGrams != null && totalGrams > targetGrams;
    // Everything except food/water — the number ultralight folks actually
    // compare trip to trip, since food and water get eaten/drunk and don't
    // reflect what your gear itself weighs.
    final baseWeightGrams = ref.watch(baseWeightProvider);
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final tripItems = itemsAsync.value ?? const <Item>[];
    final isBase = _view == _WeightView.base;
    // In "В рюкзаке" mode, worn items stay inside their natural categories
    // (marked with the shirt icon) and can also be inspected together via the
    // tappable "На себе" line on the hero card. In "Базовый" mode, hide food,
    // water, consumables and worn items and recompute category totals.
    final wornItems = [for (final item in tripItems) if (item.worn) item]
      ..sort((a, b) => itemTotalGrams(b).compareTo(itemTotalGrams(a)));
    final visibleItems = isBase ? baseWeightItems(tripItems, categories) : tripItems;
    final displayedTotals = rootCategoryTotals(categories, visibleItems)
        .where((e) => e.weightGrams > 0)
        .toList()
      ..sort((a, b) => b.weightGrams.compareTo(a.weightGrams));
    final categoryById = {for (final c in categories) c.id: c};
    final childrenByParent = groupCategoriesByParent(categories);
    final visibleByCategory = groupItemsByCategory(visibleItems);

    String? categoryLabelFor(Item item, Map<int, Category> byId) =>
        item.categoryId == null ? l.uncategorized : byId[item.categoryId]?.localizedName(l);

    void openItemDetails(Item item) {
      final closetItem = closetById[item.id] ?? item;
      showItemDetailsSheet(
        context,
        item: item,
        categoryName: categoryLabelFor(item, categoryById),
        onEdit: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => AddItemScreen(editing: closetItem)),
        ),
      );
    }

    Future<void> showWornItemsSheet() {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surfaceElevated,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) => _WornItemsSheet(
          items: wornItems,
          totalGrams: wornGrams,
          categoryNameOf: (item) => categoryLabelFor(item, categoryById),
          onTapItem: (item) {
            Navigator.pop(sheetContext);
            openItemDetails(item);
          },
        ),
      );
    }

    final ownedQuantities = {for (final e in closetById.entries) e.key: e.value.quantity};

    void updateTripQuantity(Item item, int quantity) {
      final owned = closetById[item.id]?.quantity;
      // Back at "all of them" → store null, so raising the closet
      // quantity later still means "take all" on this trip.
      ref.read(databaseProvider).setTripItemQuantity(trip.id, item.id, quantity == owned ? null : quantity);
    }

    final list = SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
        children: [
          _TripSwitcher(trip: trip),
          const SizedBox(height: 12),
          HeroWeightCard(
            child: Column(
              // Without this, WeightBar (and anything else with no intrinsic
              // width of its own) shrinks to a tiny natural size instead of
              // spanning the card — this is what was making the progress
              // bar render as a broken little pill.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: _WeightViewToggle(value: _view, onChanged: (v) => setState(() => _view = v)),
                ),
                const SizedBox(height: 8),
                if (_view == _WeightView.total) ...[
                  // The hero number stays on one line: with a large system
                  // font it shrinks to fit instead of breaking "3 кг" apart.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      targetGrams == null
                          ? formatWeight(context, totalGrams)
                          : switch (formatWeightPair(context, totalGrams, targetGrams)) {
                              (final weight, final target) => '$weight ⁄ $target',
                            },
                      maxLines: 1,
                      style: weightDisplayStyle(isOverweight: isOverweight),
                    ),
                  ),
                  if (wornGrams > 0)
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: showWornItemsSheet,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                WornShirtIcon(
                                  size: 13,
                                  color: AppColors.textSecondary.withValues(alpha: 0.6),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  l.wornOnYou(formatWeight(context, wornGrams)),
                                  style: TextStyle(
                                    color: AppColors.textSecondary.withValues(alpha: 0.72),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.chevron_right,
                                  size: 15,
                                  color: AppColors.textSecondary.withValues(alpha: 0.55),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Center(
                    child: InkWell(
                      onTap: () => _showSetTargetDialog(context, ref, trip),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                        child: Text(
                          targetGrams == null ? l.setTarget : l.changeTarget,
                          style: TextStyle(color: AppColors.accent, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatWeight(context, baseWeightGrams),
                      maxLines: 1,
                      style: weightDisplayStyle(isOverweight: false),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Center(
                    child: Text(
                      l.baseWeightHint,
                      style: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.65), fontSize: 12),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                WeightBar(byType: byType, totalGrams: totalGrams, targetGrams: targetGrams ?? totalGrams),
                const SizedBox(height: 14),
                WeightLegend(byType: byType),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _PackingButton(rows: ref.watch(activeTripRowsProvider).value ?? const {}),
          const SizedBox(height: 20),
          if (isBase && displayedTotals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text(
                l.emptyBaseWeight,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary.withValues(alpha: 0.65),
                  height: 1.4,
                ),
              ),
            )
          else
            for (final entry in displayedTotals)
              CategoryCard(
                key: ValueKey(entry.category?.id ?? -1),
                title: entry.category?.localizedName(l) ?? l.uncategorized,
                packType: entry.packType,
                category: entry.category,
                weightGrams: entry.weightGrams,
                items: visibleByCategory[entry.category?.id] ?? const <Item>[],
                sections: entry.category == null
                    ? const []
                    : categorySections(
                        entry.category!,
                        categories,
                        visibleItems,
                        childrenByParent: childrenByParent,
                        itemsByCategory: visibleByCategory,
                      ),
                onEditItem: openItemDetails,
                selectedItemIds: _selected,
                onToggleSelected: _toggleSelected,
                ownedQuantities: ownedQuantities,
                onTripQuantityChanged: updateTripQuantity,
                onEditCategory: (category) => showCategoryFormSheet(context, editing: category),
                // On Главная a category is taken off the trip, like an item —
                // deleting it for good is Инвентарь's job.
                deleteCategoryLabel: l.removeFromTrip,
                deleteCategoryDangerous: false,
                onDeleteCategory: (category) => ref.read(databaseProvider).removeCategoryFromTrip(trip.id, category.id),
                onRemoveUncategorized: () => ref.read(databaseProvider).removeCategoryFromTrip(trip.id, null),
              ),
        ],
      ),
    );

    return PopScope(
      // Back leaves selecting first, as in a gallery.
      canPop: _selected.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _clearSelection();
      },
      child: Column(
        children: [
          Expanded(child: list),
          if (_selected.isNotEmpty)
            SelectionBar(
              count: _selected.length,
              onCancel: _clearSelection,
              actions: [
                SelectionAction(
                  label: l.removeFromTrip,
                  icon: Icons.remove_circle_outline,
                  onTap: _removeSelectedFromTrip,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// iOS-style two-segment pill for switching the hero number between total
/// weight and base weight (everything except food/water) — only one big
/// number shown at a time, instead of stacking both permanently.
class _WeightViewToggle extends StatelessWidget {
  const _WeightViewToggle({required this.value, required this.onChanged});

  final _WeightView value;
  final ValueChanged<_WeightView> onChanged;

  Widget _segment(_WeightView segment, String label) {
    final selected = value == segment;
    return GestureDetector(
      onTap: () => onChanged(segment),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected ? Colors.white : AppColors.textSecondary.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Shrinks as a whole when a large system font makes it wider than the card.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.trackBackground, borderRadius: BorderRadius.circular(21)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _segment(_WeightView.total, context.l10n.totalWeight),
            _segment(_WeightView.base, context.l10n.baseWeight),
          ],
        ),
      ),
    );
  }
}

/// "Карелия на выходные ▾ · 12–14 окт" above the weight card — tap to jump
/// to another trip without leaving Главная. An anchored menu rather than a
/// sheet, same as every other picker in the app.
class _TripSwitcher extends ConsumerWidget {
  const _TripSwitcher({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps the trip list loaded for the switcher menu.
    ref.watch(tripsProvider);
    final l = context.l10n;
    final dates = formatTripDates(trip.startDate, trip.endDate, languageCode: l.localeName);
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => showTripSwitcherMenu(context, ref, trip),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      tripName(l, trip),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more, color: AppColors.textSecondary.withValues(alpha: 0.7)),
                ],
              ),
              if (dates != null)
                Text(dates, style: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.7), fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Чек-лист сборов · 12 из 30" — opens the packing checklist. The
/// subtitle is there because "packing" alone was easy to mistake for the
/// Инвентарь checkboxes (which plan the list, not tick off the bag).
class _PackingButton extends StatelessWidget {
  const _PackingButton({required this.rows});

  final Map<int, TripItem> rows;

  @override
  Widget build(BuildContext context) {
    final total = rows.length;
    final packed = rows.values.where((r) => r.inBag).length;
    final done = total > 0 && packed == total;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppColors.cardShadow,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PackingScreen())),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                done ? Icons.check_circle_outline : Icons.checklist,
                color: done ? AppColors.good : AppColors.accent,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      done ? context.l10n.packDone : context.l10n.packingChecklist,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      context.l10n.packingSubtitle,
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary.withValues(alpha: 0.65)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                context.l10n.nOfM(packed, total),
                style: TextStyle(
                  fontSize: 13,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: AppColors.textSecondary.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: AppColors.textSecondary.withValues(alpha: 0.6)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Calm bottom sheet opened from the hero card's "На себе: X ›" line, showing
/// all worn items of the active trip together without adding an artificial
/// category card to the main list.
class _WornItemsSheet extends StatelessWidget {
  const _WornItemsSheet({
    required this.items,
    required this.totalGrams,
    required this.categoryNameOf,
    required this.onTapItem,
  });

  final List<Item> items;
  final int totalGrams;
  final String? Function(Item) categoryNameOf;
  final ValueChanged<Item> onTapItem;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = AppColors.textSecondary.withValues(alpha: 0.6);
    final softTile = AppColors.textPrimary.withValues(alpha: AppColors.isDark ? 0.06 : 0.055);
    final dividerColor = AppColors.textPrimary.withValues(alpha: AppColors.isDark ? 0.07 : 0.06);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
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
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: softTile,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: WornShirtIcon(
                        size: 17,
                        color: AppColors.textSecondary.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.wornBadge,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatWeight(context, totalGrams)} · ${l.itemCount(items.length)}',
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
              Container(
                decoration: BoxDecoration(
                  color: softTile,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: dividerColor),
                      _WornSheetRow(
                        item: items[i],
                        categoryName: categoryNameOf(items[i]),
                        onTap: () => onTapItem(items[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WornSheetRow extends StatelessWidget {
  const _WornSheetRow({
    required this.item,
    required this.categoryName,
    required this.onTap,
  });

  final Item item;
  final String? categoryName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = AppColors.textSecondary.withValues(alpha: 0.6);
    final weight = formatWeight(context, itemTotalGrams(item));

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            ConditionDot(condition: item.condition),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      children: [
                        TextSpan(text: item.name),
                        if (item.quantity > 1)
                          TextSpan(
                            text: ' ${l.quantitySuffix(item.quantity)}',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.normal, color: muted),
                          ),
                      ],
                    ),
                  ),
                  if (categoryName != null && categoryName!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      categoryName!,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              weight,
              style: TextStyle(
                fontSize: 13,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: AppColors.textSecondary.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
