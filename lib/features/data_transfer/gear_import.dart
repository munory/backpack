import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:excel/excel.dart' as xl;
import 'package:flutter/widgets.dart' show Locale;

import '../../common/l10n.dart';
import '../../common/product_link.dart';
import '../../common/text_format.dart' show nameKey, nextCopyName;
import '../../common/weight_format.dart';
import '../../data/database.dart';

// ---------------------------------------------------------------------------
// Reading a file into a plain table
// ---------------------------------------------------------------------------

typedef ImportRow = ({int lineNumber, List<String> cells});

/// The first non-empty row supplies the headers. Data rows retain their
/// original line numbers even when the spreadsheet has blank rows.
class ImportTable {
  ImportTable._(this.headers, List<ImportRow> rows)
      : rows = [
          for (final r in rows)
            (lineNumber: r.lineNumber, cells: [...r.cells, for (var i = r.cells.length; i < headers.length; i++) '']),
        ];

  final List<String> headers;
  final List<ImportRow> rows;
}

List<ImportRow> _nonEmptyRows(Iterable<ImportRow> rows) =>
    rows.where((row) => row.cells.any((cell) => cell.trim().isNotEmpty)).toList();

/// Reads a .csv or .xlsx file in a background isolate so large spreadsheets
/// don't block the UI thread. Kept top-level so the isolate closure never
/// captures a caller's [BuildContext] or [NavigatorState].
Future<ImportTable> readImportTableAsync(Uint8List bytes, String fileName) {
  return Isolate.run(() => readImportTable(bytes, fileName));
}

/// Reads a .csv or .xlsx file. Throws [FormatException] for anything else
/// or a file with no rows at all.
ImportTable readImportTable(List<int> bytes, String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.xlsx')) return _readXlsx(bytes);
  if (lower.endsWith('.csv') || lower.endsWith('.txt')) {
    return parseCsv(utf8.decode(bytes, allowMalformed: true));
  }
  throw const FormatException('unsupported');
}

ImportTable _readXlsx(List<int> bytes) {
  final book = xl.Excel.decodeBytes(bytes);
  for (final sheet in book.tables.values) {
    final rows = _nonEmptyRows([
      for (final (index, row) in sheet.rows.indexed)
        (lineNumber: index + 1, cells: [for (final cell in row) _cellText(cell?.value)]),
    ]);
    if (rows.isNotEmpty) return ImportTable._(rows.first.cells, rows.sublist(1));
  }
  throw const FormatException('empty');
}

String _cellText(xl.CellValue? value) => switch (value) {
      null => '',
      xl.IntCellValue(:final value) => '$value',
      // Excel stores 120 as 120.0 — drop the needless ".0".
      xl.DoubleCellValue(:final value) =>
        value == value.roundToDouble() ? '${value.round()}' : '$value',
      _ => value.toString(),
    };

/// Parses CSV text: quoted fields with doubled quotes and line breaks
/// inside, a leading byte-order mark, and whichever separator the header
/// line uses — comma, or the semicolon Excel with Russian settings saves
/// with, or a tab.
ImportTable parseCsv(String text) {
  if (text.startsWith('﻿')) text = text.substring(1);
  final separator = _detectSeparator(text);

  final rows = <ImportRow>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;
  var line = 1;
  var rowStart = 1;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(ch);
        if (ch == '\n' || (ch == '\r' && (i + 1 == text.length || text[i + 1] != '\n'))) line++;
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == separator) {
      row.add(field.toString());
      field.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(field.toString());
      field.clear();
      rows.add((lineNumber: rowStart, cells: row));
      row = [];
      rowStart = ++line;
    } else {
      field.write(ch);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) {
    row.add(field.toString());
    rows.add((lineNumber: rowStart, cells: row));
  }
  final nonEmpty = _nonEmptyRows(rows);
  if (nonEmpty.isEmpty) throw const FormatException('empty');
  return ImportTable._(nonEmpty.first.cells, nonEmpty.sublist(1));
}

/// Semicolon or tab if one appears the same number of times in each of the
/// first lines — checked before the comma, because in a Russian sheet a
/// comma is as likely the decimal mark ("1,5") as a separator. Otherwise
/// whichever is most common in the header, comma by default.
String _detectSeparator(String text) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .where((l) => l.trim().isNotEmpty)
      .take(5)
      .toList();
  if (lines.isEmpty) return ',';
  for (final candidate in [';', '\t']) {
    final counts = lines.map((l) => _countOutsideQuotes(l, candidate)).toSet();
    if (counts.length == 1 && counts.first > 0) return candidate;
  }
  return [',', ';', '\t'].reduce(
    (a, b) => _countOutsideQuotes(lines.first, b) > _countOutsideQuotes(lines.first, a) ? b : a,
  );
}

int _countOutsideQuotes(String line, String ch) {
  var count = 0;
  var inQuotes = false;
  for (final c in line.split('')) {
    if (c == '"') inQuotes = !inQuotes;
    if (!inQuotes && c == ch) count++;
  }
  return count;
}

// ---------------------------------------------------------------------------
// Which column means what
// ---------------------------------------------------------------------------

/// What a column can hold. Only [name] and [weight] are required.
enum ImportField {
  name, weight, unit, quantity, category, parentCategory, condition, section, consumable, worn, description, productLink,
}

/// Recognizes a unit however it's written: "g", "гр.", "grams", "кг",
/// "oz", "унц.", "lbs", "фнт"…
MassUnit? parseUnit(String text) {
  final t = text.trim().toLowerCase().replaceAll('.', '');
  return switch (t) {
    'g' || 'gr' || 'gram' || 'grams' || 'г' || 'гр' || 'грамм' || 'граммы' => MassUnit.g,
    'kg' || 'kgs' || 'kilogram' || 'kilograms' || 'кг' || 'килограмм' || 'килограммы' => MassUnit.kg,
    'oz' || 'ounce' || 'ounces' || 'унц' || 'унция' || 'унции' => MassUnit.oz,
    'lb' || 'lbs' || 'pound' || 'pounds' || 'фнт' || 'фунт' || 'фунты' => MassUnit.lb,
    _ => null,
  };
}

/// What the user (or the guess) decided: a column per field, and the unit
/// to assume when neither a unit column nor the weight cell says.
class ColumnMapping {
  ColumnMapping(this.columns, {required this.defaultUnit});

  final Map<ImportField, int> columns;
  MassUnit defaultUnit;

  ColumnMapping copy() => ColumnMapping({...columns}, defaultUnit: defaultUnit);

  bool get isComplete =>
      columns.containsKey(ImportField.name) && columns.containsKey(ImportField.weight);
}

String _norm(String s) =>
    s.replaceAll('﻿', '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Header spellings for each field, in both languages — LighterPack's,
/// our own exports', and what people tend to type in their own sheets.
const _synonyms = {
  ImportField.name: ['item name', 'name', 'item', 'название', 'наименование', 'вещь', 'предмет'],
  ImportField.description: ['desc', 'description', 'notes', 'описание', 'заметки', 'примечание'],
  ImportField.productLink: ['url', 'link', 'product link', 'ссылка', 'ссылка на товар'],
  ImportField.quantity: ['qty', 'quantity', 'count', 'количество', 'кол-во', 'кол', 'шт'],
  ImportField.unit: ['unit', 'units', 'единица', 'единицы', 'ед', 'ед изм'],
  ImportField.category: ['category', 'категория'],
  ImportField.parentCategory: ['parent category', 'родительская категория'],
  ImportField.condition: ['condition', 'состояние'],
  ImportField.section: ['section', 'раздел'],
  ImportField.consumable: ['consumable', 'расходник'],
  ImportField.worn: ['worn', 'надето', 'надето на мне'],
};

/// The header without a trailing unit — "Вес за шт., г" → "вес за шт",
/// "Weight (kg)" → "weight" — plus that unit if there was one.
(String, MassUnit?) _splitHeaderUnit(String header) {
  final h = _norm(header);
  final match = RegExp(r'^(.*?)[\s,(]+([a-zа-я.]+)\)?$').firstMatch(h);
  if (match != null) {
    final unit = parseUnit(match.group(2)!);
    if (unit != null) return (match.group(1)!.trim(), unit);
  }
  return (h.replaceAll('.', '').trim(), null);
}

MassUnit? importHeaderUnit(String header) => _splitHeaderUnit(header).$2;

/// The best guess at a mapping from the headers alone. For a weight
/// column, "per item" beats "total": totals already include the quantity.
ColumnMapping guessMapping(List<String> headers, {required MassUnit defaultUnit}) {
  final columns = <ImportField, int>{};
  MassUnit? headerUnit;
  for (var i = 0; i < headers.length; i++) {
    final (base, unit) = _splitHeaderUnit(headers[i]);
    // Backpack's CSV distinguishes an explicit mark from LighterPack's
    // consumable marker for all food and water.
    if (base == 'item consumable') {
      columns[ImportField.consumable] = i;
      continue;
    }
    final isTotal = base.contains('total') || base.contains('всего');
    final isWeight = !isTotal &&
        (base == 'weight' || base == 'вес' || base == 'масса' ||
            base.startsWith('weight each') || base.startsWith('вес за'));
    if (isWeight && !columns.containsKey(ImportField.weight)) {
      columns[ImportField.weight] = i;
      headerUnit = unit;
      continue;
    }
    for (final MapEntry(key: field, value: names) in _synonyms.entries) {
      if (!columns.containsKey(field) && names.contains(base.replaceAll('.', ''))) {
        columns[field] = i;
        break;
      }
    }
  }
  return ColumnMapping(columns, defaultUnit: headerUnit ?? defaultUnit);
}

/// True when the guess needs no confirming: a name, a weight, and a unit
/// that comes from the file itself (a unit column, or one in the weight
/// header) — LighterPack's files and our own exports.
bool isConfidentGuess(List<String> headers, ColumnMapping mapping) {
  if (!mapping.isComplete) return false;
  if (mapping.columns.containsKey(ImportField.unit)) return true;
  return _splitHeaderUnit(headers[mapping.columns[ImportField.weight]!]).$2 != null;
}

// ---------------------------------------------------------------------------
// Rows into items
// ---------------------------------------------------------------------------

/// One row, read and cleaned up — ready to become a closet item.
class ImportedItem {
  const ImportedItem({
    required this.name,
    required this.weightGrams,
    this.quantity = 1,
    this.categoryName,
    this.parentCategoryName,
    this.existingCategoryId,
    this.condition = ItemCondition.newItem,
    this.packType,
    this.worn = false,
    this.description,
    this.productLink,
    this.consumable = false,
  });

  final String name;

  /// For one item — quantity is separate, as everywhere else in the app.
  final int weightGrams;
  final int quantity;
  final String? categoryName;
  final String? parentCategoryName;
  final int? existingCategoryId;
  ImportCategoryPath? get categoryPath => categoryName == null
      ? null
      : (parent: parentCategoryName, name: categoryName!);
  final ItemCondition condition;

  /// Null leaves the section to the category.
  final PackType? packType;
  final bool worn;
  final String? description;
  final String? productLink;
  final bool consumable;

  ImportedItem assignToCategory(int id) {
    assert(categoryPath == null);
    return ImportedItem(
      name: name,
      weightGrams: weightGrams,
      quantity: quantity,
      existingCategoryId: id,
      condition: condition,
      packType: packType,
      worn: worn,
      description: description,
      productLink: productLink,
      consumable: consumable,
    );
  }
}

class ImportResult {
  const ImportResult(this.items, {required this.skippedRows});

  final List<ImportedItem> items;
  final List<SkippedImportRow> skippedRows;

  int get skipped => skippedRows.length;
}

enum ImportRowIssue { missingName, missingWeight, invalidWeight }

typedef SkippedImportRow = ({
  int lineNumber,
  String name,
  String weight,
  int? weightGrams,
  List<ImportRowIssue> issues,
});

/// A number with an optional unit right after it: "120", "1,5 кг",
/// "7.05oz". Null if there's no number.
(double, MassUnit?)? parseWeightCell(String text) {
  final match =
      RegExp(r'^\s*(\d+(?:[.,]\d+)?)\s*([a-zA-Zа-яА-Я.]*)\s*$').firstMatch(text);
  if (match == null) return null;
  final value = double.tryParse(match.group(1)!.replaceAll(',', '.'));
  if (value == null || !value.isFinite) return null;
  final unitText = match.group(2)!;
  return (value, unitText.isEmpty ? null : parseUnit(unitText));
}

/// Every label a condition or section has ever had in either language, so
/// a file exported in Russian imports into the English app and back.
final _ru = lookupAppLocalizations(const Locale('ru'));
final _en = lookupAppLocalizations(const Locale('en'));

ItemCondition? _parseCondition(String text) {
  final t = _norm(text);
  for (final c in ItemCondition.values) {
    if (t == c.name.toLowerCase() ||
        t == _norm(conditionLabel(_ru, c)) ||
        t == _norm(conditionLabel(_en, c))) {
      return c;
    }
  }
  return null;
}

PackType? _parseSection(String text) {
  final t = _norm(text);
  for (final p in PackType.values) {
    if (t == p.name || t == _norm(packTypeLabel(_ru, p)) || t == _norm(packTypeLabel(_en, p))) {
      return p;
    }
  }
  return null;
}

/// A yes/no column: LighterPack writes the column's own name ("Worn",
/// "Consumable") for yes; our Excel writes "да"/"yes". Anything but blank
/// or an explicit no counts.
bool _isMarked(String text) =>
    text.isNotEmpty && !const {'false', '0', 'no', 'нет'}.contains(_norm(text));

ImportResult parseRows(ImportTable table, ColumnMapping mapping) {
  String cell(List<String> row, ImportField field, {bool trim = true}) {
    final i = mapping.columns[field];
    if (i == null || i >= row.length) return '';
    return trim ? row[i].trim() : row[i];
  }

  final items = <ImportedItem>[];
  final skipped = <SkippedImportRow>[];
  for (final (lineNumber: lineNumber, cells: row) in table.rows) {
    final name = cell(row, ImportField.name);
    final weightText = cell(row, ImportField.weight);
    final weight = parseWeightCell(weightText);
    final unit = weight?.$2 ?? parseUnit(cell(row, ImportField.unit)) ?? mapping.defaultUnit;
    final grams = weight == null ? null : weight.$1 * unit.grams;
    if (name.isEmpty || grams == null || !grams.isFinite) {
      skipped.add((lineNumber: lineNumber, name: name, weight: weightText,
        weightGrams: grams != null && grams.isFinite ? grams.round() : null, issues: [
        if (name.isEmpty) ImportRowIssue.missingName,
        if (weightText.isEmpty)
          ImportRowIssue.missingWeight
        else if (grams == null || !grams.isFinite)
          ImportRowIssue.invalidWeight,
      ]));
      continue;
    }
    final quantity = int.tryParse(cell(row, ImportField.quantity).split(RegExp(r'[.,]')).first);
    final category = cell(row, ImportField.category);
    final parent = cell(row, ImportField.parentCategory);
    final description = cell(row, ImportField.description, trim: false);

    items.add(ImportedItem(
      name: name,
      weightGrams: grams.round(),
      quantity: quantity == null || quantity < 1 ? 1 : quantity,
      categoryName: category.isEmpty ? null : category,
      parentCategoryName: parent.isEmpty ? null : parent,
      condition: _parseCondition(cell(row, ImportField.condition)) ?? ItemCondition.newItem,
      packType: _parseSection(cell(row, ImportField.section)) ??
          _parseSection(category),
      worn: _isMarked(cell(row, ImportField.worn)),
      description: description.trim().isEmpty ? null : description,
      productLink: parseProductLink(cell(row, ImportField.productLink))?.toString(),
      consumable: _isMarked(cell(row, ImportField.consumable)),
    ));
  }
  return ImportResult(items, skippedRows: skipped);
}

typedef ImportCategoryPath = ({String? parent, String name});

/// A choice of zero deliberately keeps the category from the file.
const createImportCategory = 0;

final _categoryAliases = {
  for (final starter in StarterCategory.values)
    starter: {
      nameKey(starter.label(_ru)),
      nameKey(starter.label(_en)),
      if (starter == StarterCategory.packs) 'backpack',
      if (starter == StarterCategory.sleep) ...['sleeping', 'sleep system'],
    },
};

final _itemCategoryHints = [
  (_categoryAliases[StarterCategory.packs]!, const ['рюкзак', 'backpack', 'rucksack']),
  (_categoryAliases[StarterCategory.sleep]!, const ['спальник', 'коврик', 'quilt', 'sleeping']),
  (_categoryAliases[StarterCategory.kitchen]!, const ['горелк', 'котелок', 'котелк', 'кружк', 'stove', 'cookpot', 'mug']),
  (_categoryAliases[StarterCategory.clothing]!, const ['носк', 'носок', 'дождевик', 'raincoat', 'socks']),
  (_categoryAliases[StarterCategory.food]!, const ['перекус', 'батончик', 'snack']),
  (const {'укрытие', 'палатки', 'shelter', 'tents'}, const ['палатк', 'колыш', 'tent', 'peg', 'stake']),
];

class ImportCategoryMatcher {
  ImportCategoryMatcher(List<Category> categories)
      : _categories = categories,
        byId = {for (final category in categories) category.id: category};

  final List<Category> _categories;
  final Map<int, Category> byId;

  Category? _find(String name, {int? parentId, bool suggest = true}) {
    final key = nameKey(name);
    final candidates = _categories.where((c) => c.parentId == parentId);
    final exact = candidates.where((c) => nameKey(c.name) == key).firstOrNull;
    if (exact != null) return exact;
    final translated = candidates
        .where((c) => c.recognizedNames.any((n) => nameKey(n) == key))
        .firstOrNull;
    if (translated != null || !suggest) return translated;

    final aliases = _categoryAliases.values.where((names) => names.contains(key)).firstOrNull;
    if (aliases == null) return null;
    final matches = candidates
        .where((c) => c.recognizedNames.any((n) => aliases.contains(nameKey(n))))
        .take(2)
        .toList();
    return matches.length == 1 ? matches.single : null;
  }

  Category? _findUniqueNested(String name) {
    final key = nameKey(name);
    final matches = _categories
        .where((c) => c.parentId != null && c.recognizedNames.any((n) => nameKey(n) == key))
        .take(2)
        .toList();
    return matches.length == 1 ? matches.single : null;
  }

  Category? parentOf(ImportCategoryPath path) {
    final name = path.parent;
    return name == null ? null : _find(name) ?? _findUniqueNested(name);
  }

  Category? destination(ImportCategoryPath path, {int? choice}) {
    if (choice != null && choice != createImportCategory) return byId[choice];
    final parent = parentOf(path);
    if (path.parent != null && parent == null) return null;
    final match = _find(path.name, parentId: parent?.id, suggest: choice != createImportCategory);
    if (match != null || parent != null || choice == createImportCategory) return match;

    // A flat file may name a subcategory without specifying its parent.
    return _findUniqueNested(path.name);
  }

  Category? destinationFor(ImportedItem item, Map<ImportCategoryPath, int> choices) {
    if (item.existingCategoryId case final id?) return byId[id];
    final path = item.categoryPath;
    return path == null ? null : destination(path, choice: choices[path]);
  }

  Category? suggestForItem(ImportedItem item) {
    if (item.categoryPath != null) return null;
    final words = nameKey(item.name).split(RegExp(r'[^a-zа-я]+'));
    final hints = _itemCategoryHints.where(
      (hint) => words.any((word) => hint.$2.any(word.startsWith)),
    ).take(2).toList();
    if (hints.length != 1) return null;

    final aliases = hints.single.$1;
    final matches = _categories.where((category) =>
        category.parentId == null &&
        category.recognizedNames.any((name) => aliases.contains(nameKey(name)))).take(2).toList();
    if (matches.length != 1) return null;
    final category = matches.single;
    return item.packType == null || item.packType == category.packType ? category : null;
  }
}

/// An item is a duplicate only in its resolved destination category.
Set<int> findDuplicates(
  List<ImportedItem> incoming, {
  required List<Item> existing,
  required List<Category> categories,
  Map<ImportCategoryPath, int> categoryChoices = const {},
}) {
  final matcher = ImportCategoryMatcher(categories);
  final have = {for (final item in existing) (_norm(item.name), item.categoryId)};
  final duplicates = <int>{};
  for (final (index, item) in incoming.indexed) {
    final category = matcher.destinationFor(item, categoryChoices);
    if ((item.categoryPath != null || item.existingCategoryId != null) && category == null) continue;
    if (have.contains((_norm(item.name), category?.id))) duplicates.add(index);
  }
  return duplicates;
}

/// Names assigned to the selected copies, indexed by the original file rows.
Map<int, String> importCopyNames(
  List<ImportedItem> incoming, {
  required List<Item> existing,
  required ImportCategoryMatcher matcher,
  required Set<int> duplicates,
  required String copyWord,
  Map<ImportCategoryPath, int> categoryChoices = const {},
}) {
  if (duplicates.isEmpty) return const {};

  final taken = <int?, List<String>>{};
  for (final item in existing) {
    (taken[item.categoryId] ??= []).add(item.name);
  }

  final destinations = <int, int?>{};
  for (final (index, item) in incoming.indexed) {
    final category = matcher.destinationFor(item, categoryChoices);
    if ((item.categoryPath != null || item.existingCategoryId != null) && category == null) continue;
    destinations[index] = category?.id;
    // Reserve ordinary file rows before naming copies, regardless of row order.
    if (!duplicates.contains(index)) (taken[category?.id] ??= []).add(item.name);
  }

  final names = <int, String>{};
  for (final (index, item) in incoming.indexed) {
    if (!duplicates.contains(index)) continue;
    final used = taken[destinations[index]] ??= [];
    final name = nextCopyName(item.name, used, copyWord, normalize: _norm);
    names[index] = name;
    used.add(name);
  }
  return names;
}

/// How many categories the import would add that don't exist yet.
int countNewCategories(
  List<ImportedItem> incoming,
  List<Category> categories, {
  Map<ImportCategoryPath, int> categoryChoices = const {},
}) {
  final matcher = ImportCategoryMatcher(categories);
  final missing = <(int?, String?, String)>{};
  for (final item in incoming) {
    final path = item.categoryPath;
    if (path == null || matcher.destination(path, choice: categoryChoices[path]) != null) continue;
    final parent = matcher.parentOf(path);
    final newParent = path.parent == null || parent != null ? null : nameKey(path.parent!);
    if (newParent != null) missing.add((null, null, newParent));
    missing.add((parent?.id, newParent, nameKey(path.name)));
  }
  return missing.length;
}

// ---------------------------------------------------------------------------
// Writing to the database
// ---------------------------------------------------------------------------

/// Icon keys guessed from a new category's name, in both languages — a
/// "Аптечка" gets the first-aid icon instead of a generic one.
const _iconKeywords = {
  'backpack': ['рюкзак', 'backpack', 'pack'],
  'tent': ['палат', 'tent', 'shelter', 'укрыт', 'тент'],
  'sleep': ['спал', 'sleep', 'quilt'],
  'kitchen': ['кух', 'kitchen', 'cook', 'посуд', 'stove', 'горел'],
  'clothing': ['одежд', 'cloth', 'wear', 'apparel'],
  'food': ['еда', 'food', 'питан', 'snack', 'meal'],
  'water': ['вод', 'water', 'hydrat'],
  'firstAid': ['аптеч', 'first aid', 'medic', 'мед'],
  'navigation': ['навиг', 'navig', 'map', 'карт'],
  'electronics': ['электр', 'electr', 'gadget', 'power'],
  'hygiene': ['гигиен', 'hygien', 'toilet', 'туалет'],
  'tools': ['инструм', 'tool', 'repair', 'ремонт'],
  'footwear': ['обув', 'foot', 'shoe', 'boot'],
};

String _guessIcon(String name, PackType packType) {
  final n = name.toLowerCase();
  for (final MapEntry(key: icon, value: words) in _iconKeywords.entries) {
    if (words.any(n.contains)) return icon;
  }
  return switch (packType) {
    PackType.food => 'food',
    PackType.water => 'water',
    PackType.gear => 'misc',
  };
}

const _newCategoryColors = ['terracotta', 'sage', 'teal', 'mustard', 'plum', 'slate'];

/// Adds [items] to the closet in one transaction, creating any category
/// (and parent category) that doesn't exist yet — matched by name,
/// ignoring case — with a guessed icon and the next color in turn.
/// Returns how many items were added.
Future<int> importItems(
  AppDatabase db,
  List<ImportedItem> items, {
  Map<ImportCategoryPath, int> categoryChoices = const {},
  String? copyWord,
}) {
  return db.transaction(() async {
    final categories = await db.select(db.categories).get();
    final matcher = ImportCategoryMatcher(categories);
    var copyNames = const <int, String>{};
    if (copyWord != null) {
      final existing = await db.select(db.items).get();
      copyNames = importCopyNames(
        items,
        existing: existing,
        matcher: matcher,
        duplicates: findDuplicates(items, existing: existing, categories: categories, categoryChoices: categoryChoices),
        copyWord: copyWord,
        categoryChoices: categoryChoices,
      );
    }
    final paths = items.map((item) => item.categoryPath).nonNulls.toSet();
    final destinations = {
      for (final path in paths) path: matcher.destination(path, choice: categoryChoices[path]),
    };
    final parents = {for (final path in paths) path: matcher.parentOf(path)};
    var colorIndex = 0;

    Future<Category> findOrCreate(String name, {Category? parent, PackType? packType}) async {
      final key = nameKey(name);
      for (final c in categories) {
        if (c.parentId == parent?.id && nameKey(c.name) == key) return c;
      }
      // A subcategory always shares its root's section, as everywhere else.
      final type = parent?.packType ?? packType ?? PackType.gear;
      final id = await db.into(db.categories).insert(CategoriesCompanion.insert(
            name: name,
            parentId: Value(parent?.id),
            packType: type,
            starterKey: Value(StarterCategory.availableFor(name, categories, parentId: parent?.id)),
            icon: Value(_guessIcon(name, type)),
            color: Value(_newCategoryColors[colorIndex++ % _newCategoryColors.length]),
          ));
      final created = await (db.select(db.categories)..where((c) => c.id.equals(id))).getSingle();
      categories.add(created);
      return created;
    }

    for (final (index, item) in items.indexed) {
      Category? category;
      if (item.existingCategoryId case final id?) {
        category = matcher.byId[id];
        if (category == null) throw StateError('The selected import category no longer exists');
      } else if (item.categoryPath case final path?) {
        category = destinations[path];
        if (category == null) {
          final choice = categoryChoices[path];
          if (choice != null && choice != createImportCategory) {
            throw StateError('The selected import category no longer exists');
          }
          final parent = parents[path] ??
              (path.parent == null ? null : await findOrCreate(path.parent!, packType: item.packType));
          category = await findOrCreate(path.name, parent: parent, packType: item.packType);
        }
      }
      await db.addItem(
        name: copyNames[index] ?? item.name,
        weightGrams: item.weightGrams,
        categoryId: category?.id,
        condition: item.condition,
        packType: category == null ? item.packType ?? PackType.gear : null,
        quantity: item.quantity,
        worn: item.worn,
        description: item.description,
        productLink: item.productLink,
        consumable: item.consumable,
      );
    }
    return items.length;
  });
}
