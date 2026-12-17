import 'dart:isolate';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/widgets.dart' show Locale;

import '../../common/l10n.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';

/// The whole closet as a real Excel workbook — for people, not for another
/// app: headers in the current language, weights as numbers (so sums and
/// sorting just work), a per-item and a total weight column, sorted by
/// category. Unlike CSV it opens correctly in any Excel, whatever its
/// regional settings.
List<int> buildGearXlsx({
  required List<Item> items,
  required List<Category> categories,
  required WeightUnit unit,
  required AppLocalizations l,
}) {
  final categoryById = {for (final c in categories) c.id: c};
  String categoryName(Item i) => categoryById[i.categoryId]?.localizedName(l) ?? '';
  final sorted = [...items]..sort((a, b) {
      final ca = categoryName(a), cb = categoryName(b);
      // Uncategorized last, then by name within a category.
      if (ca.isEmpty != cb.isEmpty) return ca.isEmpty ? 1 : -1;
      final byCategory = ca.compareTo(cb);
      return byCategory != 0 ? byCategory : a.name.compareTo(b.name);
    });

  final metric = unit == WeightUnit.metric;
  final smallUnit = metric ? l.unitG : l.unitOz;
  xl.CellValue weight(int grams) => metric
      ? xl.IntCellValue(grams)
      : xl.DoubleCellValue(double.parse((grams / gramsPerOunce).toStringAsFixed(2)));

  final excel = xl.Excel.createExcel();
  final sheetName = l.navInventory;
  excel.rename(excel.getDefaultSheet()!, sheetName);
  final sheet = excel[sheetName];

  final headers = [
    l.name, l.category, l.parentCategory, l.section, l.condition, l.quantity,
    l.colWeightEach(smallUnit), l.colWeightTotal(smallUnit), l.wornColumn,
    l.fieldDescription, l.fieldConsumable,
    l.productLink,
  ];
  sheet.appendRow([for (final h in headers) xl.TextCellValue(h)]);
  for (var c = 0; c < headers.length; c++) {
    sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle =
        xl.CellStyle(bold: true);
  }

  for (final item in sorted) {
    final category = item.categoryId == null ? null : categoryById[item.categoryId];
    final parent = category?.parentId == null ? null : categoryById[category!.parentId];
    sheet.appendRow([
      xl.TextCellValue(item.name),
      xl.TextCellValue(category?.localizedName(l) ?? ''),
      xl.TextCellValue(parent?.localizedName(l) ?? ''),
      xl.TextCellValue(packTypeLabel(l, effectivePackType(item, categoryById))),
      xl.TextCellValue(conditionLabel(l, item.condition)),
      xl.IntCellValue(item.quantity),
      weight(item.weightGrams),
      weight(item.weightGrams * item.quantity),
      xl.TextCellValue(item.worn ? l.yes : ''),
      xl.TextCellValue(item.description ?? ''),
      xl.TextCellValue(item.consumable == true ? l.yes : ''),
      xl.TextCellValue(item.productLink ?? ''),
    ]);
  }

  const widths = [34.0, 20.0, 22.0, 14.0, 18.0, 10.0, 16.0, 16.0, 10.0, 34.0, 16.0, 42.0];
  for (var c = 0; c < widths.length; c++) {
    sheet.setColumnWidth(c, widths[c]);
  }
  return excel.encode()!;
}

/// Runs [buildGearXlsx] in a background isolate so large spreadsheets never
/// block the UI thread. Kept top-level so the isolate closure never captures
/// a widget's [BuildContext] or [AppDatabase].
Future<List<int>> buildGearXlsxAsync({
  required List<Item> items,
  required List<Category> categories,
  required WeightUnit unit,
  required String localeName,
}) {
  final itemsCopy = List<Item>.of(items);
  final categoriesCopy = List<Category>.of(categories);
  return Isolate.run(
    () => buildGearXlsx(
      items: itemsCopy,
      categories: categoriesCopy,
      unit: unit,
      l: lookupAppLocalizations(Locale(localeName)),
    ),
  );
}
