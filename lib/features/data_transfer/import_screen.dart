import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/category_form_sheet.dart' show flattenCategories;
import '../../common/input_decoration.dart';
import '../../common/l10n.dart';
import '../../common/navigation.dart';
import '../../common/primary_button.dart';
import '../../common/theme.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import 'gear_csv.dart';
import 'gear_import.dart';

/// "Импорт из файла": pick a .csv/.xlsx, read it, and open [ImportScreen] —
/// straight on the preview when the file explains itself (LighterPack, our
/// own exports), on the column step otherwise.
Future<void> startImport(BuildContext context) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final unit = weightUnitOf(context) == WeightUnit.metric ? MassUnit.g : MassUnit.oz;

  final picked = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['csv', 'xlsx'],
  );
  if (picked.isEmpty) return;
  final file = picked.first;

  final ImportTable table;
  try {
    table = await readImportTableAsync(await file.readAsBytes(), file.name);
    if (table.rows.isEmpty) throw const FormatException('empty');
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.importReadError)));
    return;
  }
  final mapping = guessMapping(table.headers, defaultUnit: unit);
  navigator.push(MaterialPageRoute(
    builder: (_) => ImportScreen(
      table: table,
      fileName: file.name,
      initialMapping: mapping,
      startOnPreview: isConfidentGuess(table.headers, mapping),
    ),
  ));
}

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({
    super.key,
    required this.table,
    required this.fileName,
    required this.initialMapping,
    required this.startOnPreview,
  });

  final ImportTable table;
  final String fileName;
  final ColumnMapping initialMapping;
  final bool startOnPreview;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  late final ColumnMapping _mapping = widget.initialMapping.copy();
  late bool _preview = widget.startOnPreview;

  /// What to do with items already in the closet — asked once for the
  /// whole file. Skipping is the default, so importing the same file twice
  /// doesn't double everything.
  bool _skipDuplicates = true;
  bool _importing = false;
  final _categoryChoices = <ImportCategoryPath, int>{};
  Map<int, int>? _rowCategoryChoices;

  late final bool _isLighterPack = widget.table.headers.length >= lighterPackColumns.length &&
      lighterPackColumns.indexed.every(
        (column) => widget.table.headers[column.$1].trim().toLowerCase() == column.$2.toLowerCase(),
      );

  Future<void> _import(
    List<ImportedItem> items,
    Map<ImportCategoryPath, int> categoryChoices, {
    required String? copyWord,
  }) async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _importing = true);
    final int added;
    try {
      added = await importItems(ref.read(databaseProvider), items, categoryChoices: categoryChoices, copyWord: copyWord);
    } catch (_) {
      if (!mounted) return;
      setState(() => _importing = false);
      messenger.showSnackBar(SnackBar(content: Text(l.importSaveError)));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ref.read(currentTabProvider.notifier).state = 1;
    messenger.showSnackBar(SnackBar(content: Text(l.importDone(l.itemCount(added)))));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(_preview ? l.importTitle : l.importMappingTitle)),
      body: _preview ? _buildPreview(context) : _buildMapping(context),
    );
  }

  // --- Step 1: which column is what -----------------------------------------

  Widget _buildMapping(BuildContext context) {
    final l = context.l10n;
    final lighterPackLabels = {
      'item name': l.itemName,
      'category': l.category,
      'desc': l.importDescriptionColumn,
      'qty': l.quantity,
      'weight': l.importWeightEach,
      'unit': l.fieldUnit,
      'url': l.importLinkColumn,
      'price': l.importPriceColumn,
      'worn': l.wornLabel,
      'consumable': l.fieldConsumable,
      'item consumable': l.fieldConsumable,
    };
    SelectOption<int> columnOption(int index, String header) {
      final label = _isLighterPack ? lighterPackLabels[header.toLowerCase()] : null;
      if (label == null) return SelectOption(index, header.isEmpty ? l.columnN(index + 1) : header);
      return SelectOption(index, label, menuSubtitle: header);
    }

    final columns = [
      for (final (index, header) in widget.table.headers.indexed)
        columnOption(index, header.trim()),
    ];
    String columnNote(int index) {
      final sample = _columnSample(index);
      final header = columns[index].menuSubtitle;
      return header == null ? sample : '$header · $sample';
    }

    final optionalLabels = {
      ImportField.category: l.category,
      ImportField.quantity: l.quantity,
      ImportField.parentCategory: l.parentCategory,
      ImportField.condition: l.condition,
      ImportField.section: l.section,
      ImportField.consumable: l.fieldConsumable,
      ImportField.worn: l.wornLabel,
      ImportField.description: l.fieldDescription,
      ImportField.productLink: l.productLink,
    };
    Widget columnField(ImportField field, String label) {
      final selected = _mapping.columns[field];
      return _MappingField(
        label: label,
        sample: selected == null ? null : columnNote(selected),
        child: AppSelectField<int>(
          value: selected ?? -1,
          options: [SelectOption(-1, l.columnNone), ...columns],
          onChanged: (index) => setState(() {
            _rowCategoryChoices = null;
            if (index < 0) {
              _mapping.columns.remove(field);
            } else {
              _mapping.columns[field] = index;
              if (field == ImportField.weight) {
                _mapping.defaultUnit = importHeaderUnit(widget.table.headers[index]) ??
                    (weightUnitOf(context) == WeightUnit.metric ? MassUnit.g : MassUnit.oz);
              }
            }
          }),
        ),
      );
    }

    final unitColumn = _mapping.columns[ImportField.unit];
    final nameColumn = _mapping.columns[ImportField.name];
    final weightColumn = _mapping.columns[ImportField.weight];
    return _ImportStep(
      label: l.importPreviewAction,
      onPressed: _mapping.isComplete ? () => setState(() => _preview = true) : null,
      children: [
        Text(widget.fileName, style: _mutedStyle),
        const SizedBox(height: 16),
        columnField(ImportField.name, '${l.itemName} *'),
        columnField(ImportField.weight, '${l.importWeightEach} *'),
        _MappingField(
          label: l.fieldUnit,
          sample: unitColumn == null ? l.defaultUnit : columnNote(unitColumn),
          child: AppSelectField<Object>(
            value: unitColumn ?? _mapping.defaultUnit,
            options: [
              for (final column in columns)
                if (column.value == unitColumn || (column.value != nameColumn && column.value != weightColumn))
                  SelectOption(
                    column.value,
                    l.importColumnUnit(column.label),
                    menuSubtitle: column.menuSubtitle,
                  ),
              for (final unit in MassUnit.values) SelectOption(unit, unit.label(l)),
            ],
            onChanged: (value) => setState(() {
              _rowCategoryChoices = null;
              switch (value) {
                case int():
                  _mapping.columns[ImportField.unit] = value;
                case MassUnit():
                  _mapping.columns.remove(ImportField.unit);
                  _mapping.defaultUnit = value;
              }
            }),
          ),
        ),
        ExpansionTile(
          title: Text(l.importOptionalColumns),
          tilePadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(:key, :value) in optionalLabels.entries) columnField(key, value),
          ],
        ),
      ],
    );
  }

  String _columnSample(int column) {
    final l = context.l10n;
    final sample = <String>{};
    for (final row in widget.table.rows) {
      final value = row.cells[column].trim().replaceAll(RegExp(r'\s+'), ' ');
      if (value.isNotEmpty) sample.add(value);
      if (sample.length == 3) break;
    }
    return sample.isEmpty ? l.importColumnEmpty : l.importColumnSample(sample.join(' · '));
  }

  Widget _skippedRows(ImportResult result) {
    final l = context.l10n;
    final allMissingName = result.skippedRows.every(
      (row) => row.issues.length == 1 && row.issues.single == ImportRowIssue.missingName,
    );
    return ExpansionTile(
      title: Text(
        allMissingName ? l.importUnnamedItems(result.skipped) : l.skippedRows(result.skipped),
        style: TextStyle(color: AppColors.warning),
      ),
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in result.skippedRows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text([
                  row.name.isEmpty ? l.importUnnamedItem : row.name,
                  if (row.weightGrams case final grams?) formatWeight(context, grams),
                ].join(' · ')),
                Text(
                  [
                    l.importSourceRow(row.lineNumber),
                    for (final issue in row.issues)
                      if (issue != ImportRowIssue.missingName)
                        issue == ImportRowIssue.missingWeight
                            ? l.importMissingWeight
                            : l.importInvalidWeight(row.weight),
                  ].join(' · '),
                  style: _mutedStyle,
                ),
              ],
            ),
          ),
      ],
    );
  }

  // --- Step 2: what will be added ------------------------------------------

  Widget _buildPreview(BuildContext context) {
    final l = context.l10n;
    final result = parseRows(widget.table, _mapping);
    final categoryState = ref.watch(categoriesProvider);
    final itemState = ref.watch(allItemsProvider);
    final categories = categoryState.value ?? const <Category>[];
    final existing = itemState.value ?? const <Item>[];
    final matcher = ImportCategoryMatcher(categories);
    final categoryChoices = {
      for (final MapEntry(:key, :value) in _categoryChoices.entries)
        if (value == createImportCategory || matcher.byId.containsKey(value)) key: value,
    };
    String categoryPathLabel(Category category) {
      final parent = matcher.byId[category.parentId];
      final name = category.localizedName(l);
      return parent == null ? name : '${categoryPathLabel(parent)} / $name';
    }
    final categoryLabels = {
      for (final entry in flattenCategories(categories)) entry.category.id: categoryPathLabel(entry.category),
    };
    final categoryOptions = [
      for (final entry in categoryLabels.entries) SelectOption(entry.key, l.importExistingCategory(entry.value)),
    ];
    final rowOptions = [
      SelectOption(0, l.uncategorized),
      for (final entry in categoryLabels.entries) SelectOption(entry.key, entry.value),
    ];
    final rowChoices = _rowCategoryChoices;
    final items = [
      for (final (index, item) in result.items.indexed)
        if (rowChoices?[index] case final int id when item.categoryPath == null && categoryLabels.containsKey(id))
          item.assignToCategory(id)
        else
          item,
    ];
    final duplicates = findDuplicates(
      items,
      existing: existing,
      categories: categories,
      categoryChoices: categoryChoices,
    );
    final copyNames = _skipDuplicates
        ? const <int, String>{}
        : importCopyNames(
            items,
            existing: existing,
            matcher: matcher,
            duplicates: duplicates,
            copyWord: l.copyWord,
            categoryChoices: categoryChoices,
          );
    final toImport = [
      for (final (index, item) in items.indexed)
        if (!_skipDuplicates || !duplicates.contains(index)) item,
    ];
    final newCategories = countNewCategories(toImport, categories, categoryChoices: categoryChoices);
    final groups = <ImportCategoryPath?, List<Widget>>{};
    for (final (index, item) in items.indexed) {
      final group = groups.putIfAbsent(item.categoryPath, () => []);
      group.add(_ItemLine(
        item: item,
        name: copyNames[index] ?? item.name,
        note: _skipDuplicates && duplicates.contains(index) ? l.alreadyHave : null,
      ));
      if (item.categoryPath == null && rowChoices != null && categoryLabels.isNotEmpty) {
        group.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            label: l.importItemCategory(item.name),
            child: AppSelectField<int>(
              value: item.existingCategoryId ?? 0,
              options: rowOptions,
              onChanged: (id) => setState(() {
                if (id == 0) {
                  rowChoices.remove(index);
                } else {
                  rowChoices[index] = id;
                }
              }),
            ),
          ),
        ));
      }
    }

    Widget? groupDestination(ImportCategoryPath? path) {
      if (categoryOptions.isEmpty) return null;
      if (path == null) {
        if (rowChoices != null) return null;
        return Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() {
              _rowCategoryChoices = {
                for (final (index, item) in result.items.indexed)
                  if (matcher.suggestForItem(item) case final category?) index: category.id,
              };
            }),
            child: Text(l.importSuggestCategories),
          ),
        );
      }
      return AppSelectField<int>(
        value: matcher.destination(path, choice: categoryChoices[path])?.id ?? createImportCategory,
        options: [
          if (matcher.destination(path, choice: createImportCategory) == null)
            SelectOption(createImportCategory, l.importCreateCategory),
          ...categoryOptions,
        ],
        onChanged: (value) => setState(() => _categoryChoices[path] = value),
      );
    }

    return _ImportStep(
      label: toImport.isEmpty ? l.nothingToImport : l.importButton(l.itemCount(toImport.length)),
      onPressed: toImport.isEmpty || _importing || !categoryState.hasValue || !itemState.hasValue
          ? null
          : () => _import(toImport, categoryChoices, copyWord: _skipDuplicates ? null : l.copyWord),
      children: [
        Text(widget.fileName, style: _mutedStyle),
        const SizedBox(height: 4),
        Text(
          [l.itemCount(toImport.length), if (newCategories > 0) l.newCategoryCount(newCategories)].join(' · '),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        if (result.skipped > 0) _skippedRows(result),
        if (duplicates.isNotEmpty) ...[
          const SizedBox(height: 12),
          FieldLabel(l.duplicatesFound(duplicates.length)),
          AppSelectField<bool>(
            value: _skipDuplicates,
            options: [SelectOption(true, l.duplicatesSkip), SelectOption(false, l.duplicatesAdd)],
            onChanged: (v) => setState(() => _skipDuplicates = v),
          ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _preview = false),
            icon: const Icon(Icons.tune, size: 18),
            label: Text(l.adjustColumns),
          ),
        ),
        for (final MapEntry(key: path, :value) in groups.entries)
          _PreviewGroup(
            title: path == null
                ? rowChoices == null ? l.uncategorized : l.importWithoutCategory
                : [?path.parent, path.name].join(' / '),
            destination: groupDestination(path),
            items: value,
          ),
      ],
    );
  }

  TextStyle get _mutedStyle =>
      TextStyle(fontSize: 13, color: AppColors.textSecondary.withValues(alpha: 0.75));
}

class _ImportStep extends StatelessWidget {
  const _ImportStep({required this.children, required this.label, required this.onPressed});

  final List<Widget> children;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 12), children: children)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: PrimaryButton(label: label, onPressed: onPressed),
            ),
          ],
        ),
      );
}

class _MappingField extends StatelessWidget {
  const _MappingField({required this.label, required this.sample, required this.child});

  final String label;
  final String? sample;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(label),
            child,
            if (sample != null) ...[
              const SizedBox(height: 4),
              Text(
                sample!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      );
}

class _PreviewGroup extends StatelessWidget {
  const _PreviewGroup({required this.title, required this.items, this.destination});

  final String title;
  final List<Widget> items;
  final Widget? destination;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (destination case final field?) ...[
              const SizedBox(height: 8),
              field,
            ],
            const SizedBox(height: 4),
            ...items,
          ],
        ),
      );
}

/// Dims items that are already in the inventory when duplicates are skipped.
class _ItemLine extends StatelessWidget {
  const _ItemLine({required this.item, required this.name, this.note});

  final ImportedItem item;
  final String name;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final details = [
      if (item.worn) l.wornTag,
      if (item.consumable) l.fieldConsumable,
      ?note,
    ].join(' · ');
    final each = formatWeight(context, item.weightGrams);
    return Opacity(
      opacity: note == null ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
                  if (item.description case final description?)
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  if (details.isNotEmpty)
                    Text(
                      details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary.withValues(alpha: 0.7),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(item.quantity == 1 ? each : l.importItemWeight(item.quantity, each), textAlign: TextAlign.end),
            ),
          ],
        ),
      ),
    );
  }
}
