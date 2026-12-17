import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';
import 'app_checkbox.dart';
import 'category_style.dart';
import 'item_name.dart';
import 'l10n.dart';
import 'reveal_glow.dart';
import 'selection_bar.dart';
import 'theme.dart';
import 'unbroken_text.dart';
import 'weight_format.dart';

/// A subcategory inside a card: its place in the tree and its own items.
class CategorySection {
  const CategorySection({required this.category, required this.depth, required this.items});

  final Category category;
  final int depth;
  final List<Item> items;
}

Map<int?, List<Category>> groupCategoriesByParent(List<Category> categories) {
  final map = <int?, List<Category>>{};
  for (final c in categories) {
    map.putIfAbsent(c.parentId, () => []).add(c);
  }
  return map;
}

Map<int?, List<Item>> groupItemsByCategory(List<Item> items) {
  final map = <int?, List<Item>>{};
  for (final i in items) {
    map.putIfAbsent(i.categoryId, () => []).add(i);
  }
  return map;
}

/// The subcategories under [root], parents before children. Empty ones are
/// left out unless [keepEmpty]: Инвентарь needs them, so they can be edited
/// or deleted; a trip only shows what's packed.
List<CategorySection> categorySections(
  Category root,
  List<Category> categories,
  List<Item> items, {
  bool keepEmpty = false,
  Map<int?, List<Category>>? childrenByParent,
  Map<int?, List<Item>>? itemsByCategory,
}) {
  final childrenOf = childrenByParent ?? groupCategoriesByParent(categories);
  final groupedItems = itemsByCategory ?? groupItemsByCategory(items);
  final sections = <CategorySection>[];
  void visit(int parentId, int depth) {
    for (final c in childrenOf[parentId] ?? const <Category>[]) {
      final own = groupedItems[c.id] ?? const <Item>[];
      if (keepEmpty || own.isNotEmpty) {
        sections.add(CategorySection(category: c, depth: depth, items: own));
      }
      visit(c.id, depth + 1);
    }
  }

  visit(root.id, 0);
  return sections;
}

/// An expandable category row: icon badge, name, weight, and its items when
/// expanded. Used by both the trip dashboard and the whole-closet gear list.
///
/// [category] is null for the synthetic "uncategorized" bucket (grouped by
/// pack type instead of a real category) — in that case [onEditCategory]/
/// [onDeleteCategory] are simply never offered, since there's no category to
/// act on.
///
/// When [packedItemIds] and [onTogglePacked] are provided, each item gets a
/// checkbox for including/excluding it from the active trip's pack — used
/// by the Gear list screen. Omit both to hide the checkboxes (Dashboard).
///
/// Tapping an item opens it ([onEditItem]). A long press starts selecting
/// ([onToggleSelected]), as in a phone's gallery: from then on, while
/// [selectedItemIds] isn't empty, tapping a row adds or removes it, and the
/// screen shows what can be done with the selection.
///
/// The header's "⋯" (or a long press on it) opens the category's menu.
class CategoryCard extends StatefulWidget {
  const CategoryCard({
    super.key,
    required this.title,
    required this.packType,
    required this.weightGrams,
    required this.items,
    this.sections = const [],
    this.category,
    this.packedItemIds,
    this.onTogglePacked,
    this.onToggleAllPacked,
    this.onEditItem,
    this.selectedItemIds = const {},
    this.onToggleSelected,
    this.onEditCategory,
    this.onDeleteCategory,
    this.deleteCategoryLabel,
    this.deleteCategoryDangerous = true,
    this.onRemoveUncategorized,
    this.onAddItem,
    this.ownedQuantities,
    this.onTripQuantityChanged,
    this.revealItemId,
  });

  final String title;
  final PackType packType;
  final int weightGrams;
  final List<Item> items;

  /// Subcategories, each a small collapsible row after [items].
  final List<CategorySection> sections;
  final Category? category;
  final Set<int>? packedItemIds;
  final void Function(Item item, bool packed, int? quantity)? onTogglePacked;

  /// With [packedItemIds]: a checkbox on the card itself packs or unpacks
  /// every item shown in it at once (Инвентарь).
  final void Function(List<Item> items, bool packed)? onToggleAllPacked;
  final void Function(Item item)? onEditItem;
  final Set<int> selectedItemIds;
  final void Function(Item item)? onToggleSelected;
  final void Function(Category category)? onEditCategory;
  final void Function(Category category)? onDeleteCategory;

  /// What [onDeleteCategory] is called in the menu — "Удалить" by default;
  /// on Главная it's "Убрать из похода", which isn't dangerous (red) at all.
  final String? deleteCategoryLabel;
  final bool deleteCategoryDangerous;

  /// The "Неразобранное" card's one action, under [deleteCategoryLabel] —
  /// on Главная, taking all its gear off the trip. It isn't a real category,
  /// so there's nothing to edit or delete.
  final VoidCallback? onRemoveUncategorized;

  /// Offered when the category is expanded but has nothing in it yet —
  /// opens adding an item straight into this category, instead of an
  /// expand arrow that just reveals emptiness.
  final VoidCallback? onAddItem;

  /// Item id → how many the closet owns. With [onTripQuantityChanged], items
  /// owned more than once get a "2 из 5 ▾" picker (Dashboard).
  final Map<int, int>? ownedQuantities;
  final void Function(Item item, int quantity)? onTripQuantityChanged;

  /// A just-added item: if it's in this card, the card opens (and the
  /// subcategories down to it), scrolls it into view and lights it up.
  final int? revealItemId;

  @override
  State<CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<CategoryCard> {
  bool _expanded = false;

  /// Subcategories opened in this card; they all start closed.
  final _openSections = <int>{};

  /// The item glowing right now, and the last one revealed — so the same
  /// item isn't revealed again on every rebuild while the signal is set.
  int? _highlightedId;
  int? _revealedId;
  final _highlightedRow = GlobalKey();
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _maybeReveal();
  }

  @override
  void didUpdateWidget(CategoryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeReveal();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  void _maybeReveal() {
    final id = widget.revealItemId;
    if (id == null || id == _revealedId || !_allItems.any((i) => i.id == id)) return;
    _revealedId = id;
    _expanded = true;
    _highlightedId = id;
    // Open the subcategory holding the item and every one above it.
    final byId = {for (final s in widget.sections) s.category.id: s.category};
    var section = widget.sections.where((s) => s.items.any((i) => i.id == id)).firstOrNull?.category;
    while (section != null) {
      _openSections.add(section.id);
      section = byId[section.parentId];
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _highlightedRow.currentContext;
      if (row != null && row.mounted) {
        Scrollable.ensureVisible(row, alignment: 0.4, duration: const Duration(milliseconds: 300));
      }
    });
    _highlightTimer?.cancel();
    _highlightTimer = Timer(revealGlowDuration, () {
      if (mounted) setState(() => _highlightedId = null);
    });
  }

  bool get _canEdit => widget.category != null && widget.onEditCategory != null;
  bool get _canDelete =>
      widget.category != null ? widget.onDeleteCategory != null : widget.onRemoveUncategorized != null;
  bool get _selecting => widget.selectedItemIds.isNotEmpty;

  /// Everything shown in the card, subcategories included.
  List<Item> get _allItems => [...widget.items, for (final s in widget.sections) ...s.items];

  /// The menu for this card's category, or for [subcategory] inside it.
  Future<void> _showCategoryMenu(BuildContext context, [Category? subcategory]) async {
    final category = subcategory ?? widget.category;
    final canEdit = subcategory != null ? widget.onEditCategory != null : _canEdit;
    final canDelete = subcategory != null ? widget.onDeleteCategory != null : _canDelete;
    if (!canEdit && !canDelete) return;

    final box = context.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        if (canEdit) PopupMenuItem(value: 'edit', child: Text(context.l10n.edit)),
        if (canDelete)
          PopupMenuItem(
            value: 'delete',
            child: Text(
              widget.deleteCategoryLabel ?? context.l10n.delete,
              style: TextStyle(
                color: widget.deleteCategoryDangerous ? AppColors.overWeight : AppColors.textPrimary,
              ),
            ),
          ),
      ],
    );
    if (selected == 'edit') widget.onEditCategory?.call(category!);
    if (selected == 'delete') {
      if (category != null) {
        widget.onDeleteCategory?.call(category);
      } else {
        widget.onRemoveUncategorized?.call();
      }
    }
  }

  /// The subcategory rows to draw now, each with everything under it:
  /// one below a closed subcategory stays hidden. [widget.sections] lists
  /// parents first, each followed by its own descendants.
  List<({CategorySection section, List<Item> allItems})> get _visibleSections {
    final sections = widget.sections;
    final shown = <int>{};
    final result = <({CategorySection section, List<Item> allItems})>[];
    for (var i = 0; i < sections.length; i++) {
      final section = sections[i];
      final parentId = section.category.parentId;
      if (section.depth > 0 && !(shown.contains(parentId) && _openSections.contains(parentId))) continue;
      shown.add(section.category.id);
      final allItems = [...section.items];
      for (var j = i + 1; j < sections.length && sections[j].depth > section.depth; j++) {
        allItems.addAll(sections[j].items);
      }
      result.add((section: section, allItems: allItems));
    }
    return result;
  }

  /// The card's own checkbox: empty — nothing of it packed, a dash — some,
  /// a dot — all. Tapping packs everything (or, when all is packed,
  /// nothing).
  Widget? get _wholeCategoryToggle {
    final packed = widget.packedItemIds;
    final toggle = widget.onToggleAllPacked;
    final items = _allItems;
    if (packed == null || toggle == null || items.isEmpty || _selecting) return null;
    final count = items.where((i) => packed.contains(i.id)).length;
    final all = count == items.length;
    return AppCheckbox(
      value: all,
      partial: count > 0 && !all,
      width: 32,
      onChanged: (v) => toggle(items, v),
    );
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    // No category at all (the "Неразобранное" catch-all) gets a neutral,
    // uncolored badge on purpose — a colorful icon here would make it look
    // like just another hand-set-up category instead of a "still needs
    // sorting" pile you can't add to or rename.
    final badgeColor = category != null
        ? lightColorForCategoryValue(category)
        : AppColors.textSecondary.withValues(alpha: 0.12);
    final iconColor =
        category != null ? colorForCategoryValue(category) : AppColors.textSecondary.withValues(alpha: 0.6);
    final icon = category != null ? iconForCategory(category) : Icons.inbox_outlined;
    final hasContent = widget.items.isNotEmpty || widget.sections.isNotEmpty;

    // A just-added item gets a glint of light across it (RevealGlow).
    Widget itemRow(Item item) {
      return RevealGlow(
        // Keyed by the revealed item, not by whether it's glowing: a key that
        // comes and goes would rebuild the row from scratch mid-effect.
        key: item.id == _revealedId ? _highlightedRow : null,
        play: item.id == _highlightedId,
        child: _ItemRow(
          item: item,
          packed: widget.packedItemIds?.contains(item.id),
          onTogglePacked: widget.onTogglePacked,
          onEdit: widget.onEditItem,
          selecting: _selecting,
          selected: widget.selectedItemIds.contains(item.id),
          onToggleSelected: widget.onToggleSelected,
          // Only meaningful in the "Неразобранное" catch-all — a real
          // category already says what section it's in via its own title.
          packTypeLabel: category == null ? packTypeLabel(context.l10n, item.packType ?? PackType.gear) : null,
          ownedQuantity: widget.ownedQuantities?[item.id],
          onTripQuantityChanged: widget.onTripQuantityChanged,
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            onLongPress: () => _showCategoryMenu(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  if (_wholeCategoryToggle case final toggle?) ...[toggle, const SizedBox(width: 4)],
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 16, color: iconColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: UnbrokenText(
                      widget.title,
                      style: TextStyle(fontSize: categoryTitleSize(context), fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(formatWeight(context, widget.weightGrams)),
                  const SizedBox(width: 4),
                  if ((_canEdit || _canDelete) && !_selecting)
                    Builder(
                      builder: (buttonContext) => SizedBox(
                        width: 32,
                        height: 32,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          tooltip: context.l10n.moreActions,
                          icon: Icon(Icons.more_horiz, color: AppColors.textSecondary),
                          onPressed: () => _showCategoryMenu(buttonContext),
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more, size: 20),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                children: [
                  if (!hasContent && widget.onAddItem == null)
                    Padding(
                      padding: const EdgeInsets.only(left: 42, right: 14, top: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.l10n.categoryEmpty,
                          style: TextStyle(
                            color: AppColors.textSecondary.withValues(alpha: 0.6),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    if (hasContent)
                      Padding(
                        // Rows with a mark or checkbox start a little further
                        // left: its tap area is wider than the ring it holds.
                        padding: EdgeInsets.only(
                          left: widget.packedItemIds != null || _selecting ? 37 : 42,
                          right: 14,
                        ),
                        child: Column(
                          children: [
                            for (final item in widget.items) itemRow(item),
                            for (final (:section, :allItems) in _visibleSections) ...[
                              _SubcategoryRow(
                                section: section,
                                allItems: allItems,
                                open: _openSections.contains(section.category.id),
                                onTap: () => setState(() {
                                  final id = section.category.id;
                                  if (!_openSections.remove(id)) _openSections.add(id);
                                }),
                                showsCheckbox: widget.packedItemIds != null && widget.onToggleAllPacked != null,
                                checkboxEnabled: !_selecting,
                                packedItemIds: widget.packedItemIds,
                                onToggleAllPacked: widget.onToggleAllPacked,
                                onMenu: !_selecting && (widget.onEditCategory != null || widget.onDeleteCategory != null)
                                    ? (menuContext) => _showCategoryMenu(menuContext, section.category)
                                    : null,
                              ),
                              if (_openSections.contains(section.category.id))
                                for (final item in section.items)
                                  Padding(
                                    padding: EdgeInsets.only(left: 20.0 + section.depth * 16),
                                    child: itemRow(item),
                                  ),
                            ],
                          ],
                        ),
                      ),
                    // Always offered, not just when the category is empty —
                    // otherwise adding a second item means leaving the
                    // category and finding your way back in through the
                    // "+" screen instead of just tapping again right here.
                    // Aligned under the category icon rather than the item
                    // rows' own (further-indented) checkbox column, with
                    // some breathing room above it — so it reads as a
                    // category-level action, not one more line stacked
                    // onto the last item.
                    if (widget.onAddItem != null)
                      Padding(
                        padding: EdgeInsets.only(
                          left: 14,
                          right: 14,
                          top: hasContent ? 8 : 0,
                        ),
                        child: _AddItemRow(onAddItem: widget.onAddItem!),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A subcategory, drawn as a small copy of the category card's header:
/// checkbox, colored icon, name, weight, "⋯" and an arrow. Its weight and
/// checkbox cover everything under it.
class _SubcategoryRow extends StatelessWidget {
  const _SubcategoryRow({
    required this.section,
    required this.allItems,
    required this.open,
    required this.onTap,
    required this.showsCheckbox,
    required this.checkboxEnabled,
    required this.packedItemIds,
    required this.onToggleAllPacked,
    required this.onMenu,
  });

  final CategorySection section;
  final List<Item> allItems;
  final bool open;
  final VoidCallback onTap;
  final bool showsCheckbox;
  final bool checkboxEnabled;
  final Set<int>? packedItemIds;
  final void Function(List<Item> items, bool packed)? onToggleAllPacked;
  final void Function(BuildContext context)? onMenu;

  @override
  Widget build(BuildContext context) {
    final category = section.category;
    final grams = allItems.fold<int>(0, (sum, i) => sum + i.weightGrams * i.quantity);
    final packed = packedItemIds;
    final packedCount = packed == null ? 0 : allItems.where((i) => packed.contains(i.id)).length;
    final allPacked = allItems.isNotEmpty && packedCount == allItems.length;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      onLongPress: onMenu == null ? null : () => onMenu!(context),
      child: Padding(
        padding: EdgeInsets.only(left: 4.0 + section.depth * 16, right: 0, top: 4, bottom: 4),
        child: Row(
          children: [
            // The space stays when there's nothing to tick, so the icons
            // of neighbouring rows line up.
            if (showsCheckbox)
              if (checkboxEnabled && allItems.isNotEmpty)
                AppCheckbox(
                  value: allPacked,
                  partial: packedCount > 0 && !allPacked,
                  width: 32,
                  onChanged: (v) => onToggleAllPacked!(allItems, v),
                )
              else
                const SizedBox(width: 32),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: lightColorForCategoryValue(category),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(iconForCategory(category), size: 13, color: colorForCategoryValue(category)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                category.localizedName(context.l10n),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Text(formatWeight(context, grams), style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 2),
            if (onMenu != null)
              Builder(
                builder: (buttonContext) => SizedBox(
                  width: 28,
                  height: 28,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    iconSize: 16,
                    tooltip: context.l10n.moreActions,
                    icon: Icon(Icons.more_horiz, color: AppColors.textSecondary),
                    onPressed: () => onMenu!(buttonContext),
                  ),
                ),
              ),
            Icon(open ? Icons.expand_less : Icons.expand_more, size: 18),
          ],
        ),
      ),
    );
  }
}

/// A trailing "+ Добавить вещь" affordance under a category's item list —
/// shown whether the category is empty or already has items in it.
class _AddItemRow extends StatelessWidget {
  const _AddItemRow({required this.onAddItem});

  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onAddItem,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(Icons.add, size: 16, color: AppColors.accent),
            const SizedBox(width: 6),
            Text(context.l10n.addItem, style: TextStyle(color: AppColors.accent, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.packed,
    required this.onTogglePacked,
    required this.onEdit,
    required this.selecting,
    required this.selected,
    required this.onToggleSelected,
    this.packTypeLabel,
    this.ownedQuantity,
    this.onTripQuantityChanged,
  });

  final Item item;
  final bool? packed;
  final String? packTypeLabel;

  /// How many the closet owns — with [onTripQuantityChanged], shows the
  /// "2 из 5 ▾" picker (Dashboard only, where [item]'s own quantity is
  /// already the trip's).
  final int? ownedQuantity;
  final void Function(Item item, int quantity)? onTripQuantityChanged;
  final void Function(Item item, bool packed, int? quantity)? onTogglePacked;
  final void Function(Item item)? onEdit;
  final bool selecting;
  final bool selected;
  final void Function(Item item)? onToggleSelected;

  /// Ticking something owned more than once asks how many go — 2 of the 5
  /// chocolate bars — right next to the checkbox. Tapping away packs none.
  Future<void> _togglePacked(BuildContext checkboxContext, bool packed) async {
    final toggle = onTogglePacked;
    if (toggle == null) return;
    if (!packed || item.quantity <= 1) return toggle(item, packed, null);

    final box = checkboxContext.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(checkboxContext).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset(0, box.size.height), ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    final l = checkboxContext.l10n;
    final selected = await showMenu<int>(
      context: checkboxContext,
      position: RelativeRect.fromRect(Rect.fromPoints(topLeft, bottomRight), Offset.zero & overlay.size),
      items: [
        PopupMenuItem<int>(
          enabled: false,
          height: 36,
          child: Text(l.howManyToTake, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        ),
        for (var n = 1; n <= item.quantity; n++)
          PopupMenuItem(value: n, child: Text(n == item.quantity ? l.takeAll(n) : l.takeN(n))),
      ],
    );
    // All of them is stored as "all", so raising the closet count later
    // carries through to the trip.
    if (selected != null) toggle(item, true, selected == item.quantity ? null : selected);
  }

  @override
  Widget build(BuildContext context) {
    // The checkbox and item name are literal siblings in one Row, and the
    // condition line is a second row indented to match — that way Flutter
    // centers checkbox-against-name on its own (same row, same height),
    // instead of us guessing an offset to line it up against a taller
    // two-line block.
    // Wider and taller than the ring inside it, so a slightly missed tap
    // still ticks the checkbox instead of opening the item.
    const leadWidth = 32.0;
    const leadHeight = 30.0;
    // No checkbox at all on Dashboard (packed stays null there, always
    // set on Gear list) — don't reserve its space, or the name sits a
    // checkbox-width further from the edge than it needs to.
    final hasCheckbox = packed != null;
    final hasLead = hasCheckbox || selecting;
    // Room between the circle and the name: without it the name sat right
    // up against the ring.
    const leadGap = 6.0;
    final indent = hasLead ? leadWidth + leadGap : 0.0;
    final hasTripPicker =
        onTripQuantityChanged != null && ownedQuantity != null && ownedQuantity! > 1;
    final titleText = itemNameText(
      item,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      showQuantity: !hasTripPicker,
    );
    final title = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ConditionDot(condition: item.condition),
        const SizedBox(width: 7),
        Flexible(child: titleText),
      ],
    );
    final quantityPicker = hasTripPicker
        ? _TripQuantityPicker(
            value: item.quantity,
            max: ownedQuantity!,
            onChanged: (q) => onTripQuantityChanged!(item, q),
          )
        : null;
    final weightColor = item.worn ? AppColors.textSecondary.withValues(alpha: 0.6) : null;
    final hasWeightIndicators = item.worn || item.consumable == true;

    final row = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: selecting
          ? () => onToggleSelected?.call(item)
          : onEdit == null
              ? null
              : () => onEdit!(item),
      onLongPress: onToggleSelected == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onToggleSelected!(item);
            },
      child: Padding(
        // The lead's extra height takes the place of the top padding, so
        // rows are the same height with or without it. The circle sits in
        // the middle of its wider tap area, so on the right the row leaves
        // as much room as shows left of the circle: a selected or just-added
        // row's tint then has even margins on both sides.
        padding: EdgeInsets.fromLTRB(4, hasLead ? 2 : 6, hasLead ? 4 + (leadWidth - _circleSize) / 2 : 4, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              // Bottom-align the checkbox with the name text specifically
              // (not centered against the whole row) — Text's own line box
              // includes extra leading above/below the glyphs, so centering
              // a plain small box against it doesn't read as "aligned".
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (selecting)
                  SelectionMark(selected: selected, width: leadWidth, height: leadHeight)
                else if (hasCheckbox)
                  Builder(
                    builder: (checkboxContext) => AppCheckbox(
                      value: packed!,
                      width: leadWidth,
                      height: leadHeight,
                      onChanged: (v) => _togglePacked(checkboxContext, v),
                    ),
                  ),
                if (hasLead) const SizedBox(width: leadGap),
                Expanded(
                  child: quantityPicker == null
                      ? title
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final picker = IgnorePointer(ignoring: selecting, child: quantityPicker);
                            final minTitleWidth = MediaQuery.textScalerOf(context).scale(42);
                            if (constraints.maxWidth < minTitleWidth + 6 + quantityPicker.width(context)) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  title,
                                  Padding(padding: const EdgeInsets.only(left: 13.5), child: picker),
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [Flexible(child: title), const SizedBox(width: 6), picker],
                            );
                          },
                        ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (hasWeightIndicators) ...[
                      ItemWeightIndicators(item: item),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      formatWeight(context, item.weightGrams * item.quantity),
                      style: TextStyle(fontWeight: FontWeight.w500, color: weightColor),
                    ),
                  ],
                ),
              ],
            ),
            if (packTypeLabel != null)
              Padding(
                padding: EdgeInsets.only(left: indent + 13.5),
                child: ItemStatusLine(
                  item: item,
                  detail: packTypeLabel,
                ),
              ),
          ],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? AppColors.accent.withValues(alpha: 0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: row,
    );
  }
}

/// "2 из 5 ▾" right after an item's name — how many of an owned item go on
/// this trip. Sits where "(2 шт.)" would, so it clearly belongs to the
/// item, and keeps the row the same height as every other. Tap → "Беру N".
/// Bottoms out at 1: taking none is unticking it, or selecting and removing it.
class _TripQuantityPicker extends StatelessWidget {
  const _TripQuantityPicker({required this.value, required this.max, required this.onChanged});

  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  static const _horizontalPadding = 2.0;
  static const _arrowSize = 16.0;

  TextStyle get _labelStyle => TextStyle(
        fontSize: 14,
        color: AppColors.accent,
        fontWeight: FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  double width(BuildContext context) => TextPainter.computeWidth(
        text: TextSpan(
          text: context.l10n.nOfM(value, max),
          style: DefaultTextStyle.of(context).style.merge(_labelStyle),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      ) + 2 * _horizontalPadding + _arrowSize;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay = Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final topLeft = box.localToGlobal(Offset(0, box.size.height), ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    final selected = await showMenu<int>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      items: [
        for (var n = 1; n <= max; n++)
          PopupMenuItem(
            value: n,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.takeN(n),
                    style: TextStyle(
                      color: n == value ? AppColors.accent : AppColors.textPrimary,
                      fontWeight: n == value ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ),
                if (n == value) Icon(Icons.check, size: 18, color: AppColors.accent),
              ],
            ),
          ),
      ],
    );
    if (selected != null && selected != value) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding, vertical: 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                context.l10n.nOfM(value, max),
                style: _labelStyle,
              ),
            ),
            Icon(Icons.expand_more, size: _arrowSize, color: AppColors.accent),
          ],
        ),
      ),
    );
  }
}

/// Leave room for the checkbox, icon, weight and buttons on phone screens.
double categoryTitleSize(BuildContext context) => MediaQuery.sizeOf(context).width < 400 ? 14 : 15;

/// About how wide the circle in an item row's lead is (the selection mark;
/// the packed ring is a hair smaller).
const _circleSize = 17.0;
