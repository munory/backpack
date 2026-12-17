import '../../common/l10n.dart';
import '../../common/text_format.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

/// Builds a clean, plain-text gear list for [trip] ready to paste into a
/// messenger or share via Android's Share Sheet. Worn items live in their own
/// section at the bottom so category totals above always add up to the pack weight.
String formatTripListText({
  required Trip trip,
  required List<Item> items,
  required List<Category> categories,
  required WeightUnit unit,
  required AppLocalizations l,
}) {
  String w(int grams) => formatWeightIn(grams, unit: unit, l: l);

  final categoryById = {for (final c in categories) c.id: c};
  final packItems = [for (final item in items) if (!item.worn) item];
  final wornItems = [for (final item in items) if (item.worn) item];

  final packGrams = packItems.fold<int>(0, (sum, i) => sum + itemTotalGrams(i));
  final wornGrams = wornItems.fold<int>(0, (sum, i) => sum + itemTotalGrams(i));
  final baseGrams = packItems
      .where((i) => i.consumable != true && effectivePackType(i, categoryById) == PackType.gear)
      .fold<int>(0, (sum, i) => sum + itemTotalGrams(i));

  final title = tripName(l, trip);
  final dates = formatTripDates(trip.startDate, trip.endDate, languageCode: l.localeName);
  final headerLine = dates == null ? title : '$title ($dates)';

  final summaryParts = <String>[
    l.inPackSummary(w(packGrams)),
    l.baseSummary(w(baseGrams)),
    if (wornGrams > 0) l.wornSummary(w(wornGrams)),
  ];

  final sections = <String>[
    '$headerLine\n${summaryParts.join(' · ')}',
  ];

  String formatItemLine(Item item) {
    final qty = item.quantity > 1 ? ' × ${item.quantity}' : '';
    final consumable = item.consumable == true ? ' (${l.consumableTag})' : '';
    return '• ${item.name}$qty$consumable — ${w(itemTotalGrams(item))}';
  }

  String formatSection(String heading, List<Item> sectionItems) {
    final sectionGrams = sectionItems.fold<int>(0, (sum, i) => sum + itemTotalGrams(i));
    return [
      '$heading — ${w(sectionGrams)}',
      for (final item in sectionItems) formatItemLine(item),
    ].join('\n');
  }

  // Walk categories parent-before-child so every section header matches the
  // exact sum of the items listed right beneath it.
  final childrenOf = <int?, List<Category>>{};
  for (final c in categories) {
    childrenOf.putIfAbsent(c.parentId, () => []).add(c);
  }
  final knownCategoryIds = categoryById.keys.toSet();

  void visitCategory(Category category, List<String> path) {
    final nextPath = [...path, category.localizedName(l)];
    final own = [for (final item in packItems) if (item.categoryId == category.id) item];
    if (own.isNotEmpty) {
      sections.add(formatSection(nextPath.join(' / '), own));
    }
    for (final child in childrenOf[category.id] ?? const <Category>[]) {
      visitCategory(child, nextPath);
    }
  }

  for (final root in childrenOf[null] ?? const <Category>[]) {
    visitCategory(root, const []);
  }

  final uncategorized = [
    for (final item in packItems)
      if (item.categoryId == null || !knownCategoryIds.contains(item.categoryId)) item,
  ];
  if (uncategorized.isNotEmpty) {
    sections.add(formatSection(l.uncategorized, uncategorized));
  }

  if (wornItems.isNotEmpty) {
    sections.add(formatSection(l.wornBadge, wornItems));
  }

  return sections.join('\n\n');
}
