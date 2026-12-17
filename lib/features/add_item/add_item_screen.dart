import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/insets.dart';
import '../../common/app_checkbox.dart';
import '../../common/category_actions.dart';
import '../../common/category_form_sheet.dart';
import '../../common/input_decoration.dart';
import '../../common/l10n.dart';
import '../../common/open_product_link.dart';
import '../../common/pack_type_chips.dart';
import '../../common/primary_button.dart';
import '../../common/product_link.dart';
import '../../common/text_format.dart';
import '../../common/theme.dart';
import '../../common/weight_format.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import 'product_page.dart';

class AddItemScreen extends ConsumerStatefulWidget {
  const AddItemScreen({
    super.key,
    this.editing,
    this.initialCategoryId,
    this.initialSharedLink,
    this.initialSharedName,
    this.initialSharedWeightGrams,
    this.autoFetchFromLink = false,
  });

  /// When set, the form edits this existing item in place instead of
  /// creating a new one.
  final Item? editing;

  /// Pre-selects this category for a brand-new item — e.g. tapping "+
  /// Добавить вещь" inside an already-expanded, empty category. Ignored
  /// when [editing] is set.
  final int? initialCategoryId;

  /// Pre-fills the product link when opened via Android's Share Sheet.
  final String? initialSharedLink;

  /// Pre-fills the name from a marketplace's share text when available.
  final String? initialSharedName;

  /// Pre-fills the weight when the shared product title includes an unambiguous
  /// mass (e.g. "Клубника сушеная 500 гр").
  final double? initialSharedWeightGrams;

  /// When true and [initialSharedLink] is valid, fetches page metadata
  /// automatically right after the screen opens.
  final bool autoFetchFromLink;

  @override
  ConsumerState<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends ConsumerState<AddItemScreen> {
  late final TextInputFormatter _productLinkFormatter = TextInputFormatter.withFunction((previous, next) {
    final selectedLength = previous.selection.isValid
        ? previous.selection.end - previous.selection.start
        : 0;
    final insertedLength = next.text.length - previous.text.length + selectedLength;
    if (!next.composing.isCollapsed || insertedLength <= 1 || parseProductLink(next.text) != null) {
      return next;
    }
    final shared = extractSharedProduct(next.text);
    if (shared == null) return next;
    if (shared.title != null && _nameController.text.trim().isEmpty) {
      _nameController.text = shared.title!;
    }
    if (shared.weightGrams != null && _weightController.text.trim().isEmpty) {
      _preciseGrams = shared.weightGrams;
      _showPreciseGrams();
    }
    final text = shared.link.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  });

  final _nameController = TextEditingController();
  final _weightController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _productLinkController = TextEditingController();
  final _productLinkFieldKey = GlobalKey();
  int? _categoryId;
  ItemCondition _condition = ItemCondition.newItem;
  int _quantity = 1;
  // Only used when _categoryId is null — an item without a category still
  // needs to know its own section to count toward the right total.
  PackType _itemPackType = PackType.gear;
  MassUnit _weightUnit = MassUnit.g;
  bool _worn = false;
  bool _consumable = false;
  bool _showProductLink = false;
  bool _invalidProductLink = false;
  bool _loadingProductPage = false;
  bool _showProductPageFallback = false;
  int _productPageRequest = 0;
  String? _productPageNote;
  String? _error;

  // The field only ever displays a *rounded* value, so re-parsing that text
  // as the source of truth on every unit switch compounds rounding error
  // (200g -> 7.05oz -> 199.86g -> ...). This holds the actual weight at full
  // precision, in grams, independent of whatever's currently rounded for
  // display; only user keystrokes (not our own reformatting) update it.
  double? _preciseGrams;
  bool _suppressWeightSync = false;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _nameController.text = editing.name;
      _preciseGrams = editing.weightGrams.toDouble();
      _categoryId = editing.categoryId;
      _condition = editing.condition;
      _itemPackType = editing.packType ?? PackType.gear;
      _quantity = editing.quantity;
      _worn = editing.worn;
      _descriptionController.text = editing.description ?? '';
      _productLinkController.text = editing.productLink ?? '';
      _showProductLink = editing.productLink != null;
      _consumable = editing.consumable ?? false;
    } else {
      if (widget.initialCategoryId != null) {
        _categoryId = widget.initialCategoryId;
      }
      if (widget.initialSharedName != null && widget.initialSharedName!.trim().isNotEmpty) {
        final parsed = extractWeightFromTitle(widget.initialSharedName!.trim());
        _nameController.text = parsed.title;
        if (widget.initialSharedWeightGrams == null && parsed.weightGrams != null) {
          _preciseGrams = parsed.weightGrams;
        }
      }
      if (widget.initialSharedWeightGrams != null && widget.initialSharedWeightGrams! > 0) {
        _preciseGrams = widget.initialSharedWeightGrams;
      }
      if (widget.initialSharedLink != null && widget.initialSharedLink!.trim().isNotEmpty) {
        _productLinkController.text = widget.initialSharedLink!.trim();
        _showProductLink = true;
        final link = parseProductLink(_productLinkController.text);
        if (widget.autoFetchFromLink && link != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fillFromProductLink(link);
          });
        }
      }
    }
    // The submit button is disabled until the form is actually fillable —
    // needs a rebuild on every keystroke to keep that in sync.
    _nameController.addListener(() => setState(() {}));
    _weightController.addListener(_syncPreciseGramsFromText);
  }

  bool _unitChosen = false;

  /// The field starts in the user's small unit (grams, or ounces for
  /// pounds) — done here rather than in initState, which can't read
  /// settings that depend on the language yet. Kilograms and pounds are in
  /// the unit menu too, for a tent read off a kitchen scale.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_unitChosen) return;
    _unitChosen = true;
    _weightUnit = weightUnitOf(context) == WeightUnit.imperial ? MassUnit.oz : MassUnit.g;
    _showPreciseGrams();
  }

  void _showPreciseGrams() {
    if (_preciseGrams == null) return;
    _suppressWeightSync = true;
    _weightController.text = formatInputNumber(
      _preciseGrams! / _weightUnit.grams,
      languageCode: context.l10n.localeName,
    );
    _suppressWeightSync = false;
  }

  void _syncPreciseGramsFromText() {
    if (_suppressWeightSync) return;
    final raw = parseInputNumber(_weightController.text);
    _preciseGrams = raw == null ? null : raw * _weightUnit.grams;
    setState(() {});
  }

  void _onWeightUnitChanged(MassUnit unit) {
    _weightUnit = unit;
    _showPreciseGrams();
    setState(() {});
  }

  bool get _canSubmit {
    return _nameController.text.trim().isNotEmpty && _preciseGrams != null && _preciseGrams! > 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    _descriptionController.dispose();
    _productLinkController.dispose();
    super.dispose();
  }

  Future<void> _createCategory() async {
    final created = await showCategoryFormSheet(context);
    if (created != null) {
      setState(() => _categoryId = created);
    }
  }

  Future<void> _submit() async {
    final name = capitalizeFirst(_nameController.text.trim());

    if (name.isEmpty) {
      setState(() => _error = context.l10n.itemNameRequired);
      return;
    }
    if (_preciseGrams == null || _preciseGrams! <= 0) {
      setState(() => _error = context.l10n.weightRequired);
      return;
    }
    final weightGrams = _preciseGrams!.round();
    final description = _descriptionController.text;
    final savedDescription = description.trim().isEmpty ? null : description;
    final link = _productLinkController.text.trim();
    final productLink = parseProductLink(link)?.toString();
    if (link.isNotEmpty && productLink == null) {
      setState(() => _invalidProductLink = true);
      if (_productLinkFieldKey.currentContext case final fieldContext?) {
        await Scrollable.ensureVisible(fieldContext);
      }
      return;
    }

    final db = ref.read(databaseProvider);
    final editing = widget.editing;
    int? newId;
    if (editing == null) {
      newId = await db.addItem(
        name: name,
        weightGrams: weightGrams,
        categoryId: _categoryId,
        condition: _condition,
        packType: _categoryId == null ? _itemPackType : null,
        quantity: _quantity,
        worn: _worn,
        description: savedDescription,
        productLink: productLink,
        consumable: _consumable,
      );
    } else {
      await db.updateItem(
        id: editing.id,
        name: name,
        weightGrams: weightGrams,
        categoryId: _categoryId,
        condition: _condition,
        packType: _categoryId == null ? _itemPackType : null,
        quantity: _quantity,
        worn: _worn,
        description: Value(savedDescription),
        productLink: Value(productLink),
        consumable: Value(_consumable),
      );
    }
    // The new item's id tells whoever opened the screen what to show; null
    // when an existing item was edited.
    if (mounted) Navigator.pop(context, newId);
  }


  Future<void> _openProductLink(Uri link) => openExternalProductLink(context, link);

  Future<void> _fillFromProductLink(Uri link) async {
    FocusScope.of(context).unfocus();
    final request = ++_productPageRequest;
    setState(() {
      _loadingProductPage = true;
      _showProductPageFallback = false;
      _productPageNote = null;
    });
    final result = await ref.read(productPageLoaderProvider)(link);
    if (!mounted || request != _productPageRequest) return;
    final suggestion = result.suggestion;

    final parsedTitle = suggestion?.name == null ? null : extractWeightFromTitle(suggestion!.name!);
    final suggestedWeight = suggestion?.weightGrams ?? parsedTitle?.weightGrams;

    final fillName = parsedTitle != null && _nameController.text.trim().isEmpty;
    final fillDescription = suggestion?.description != null && _descriptionController.text.trim().isEmpty;
    final fillWeight = suggestedWeight != null && _weightController.text.trim().isEmpty;
    if (fillName) {
      final name = parsedTitle.title;
      _nameController.text = suggestion!.isCampingStove ? context.l10n.campingStoveProductName(name) : name;
    }
    if (fillDescription) _descriptionController.text = suggestion!.description!;
    if (fillWeight) {
      _preciseGrams = suggestedWeight;
      _showPreciseGrams();
    }

    final l = context.l10n;
    setState(() {
      _loadingProductPage = false;
      if (suggestion == null) {
        _showProductPageFallback = true;
        _productPageNote = result.accessDenied ? l.productPageAccessDenied : l.productPageUnavailable;
      } else if (fillName || fillDescription || fillWeight) {
        _productPageNote = _weightController.text.trim().isEmpty
            ? '${l.productPageFilled}\n${l.productPageNoWeight}'
            : l.productPageFilled;
      } else {
        _productPageNote = l.productPageFieldsKept;
      }
    });
  }

  Widget _productLinkSection({required bool autofill}) {
    final l = context.l10n;
    if (!_showProductLink) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => setState(() => _showProductLink = true),
          icon: const Icon(Icons.link, size: 18),
          label: Text(autofill ? l.addItemByLink : l.addProductLink),
        ),
      );
    }

    final link = parseProductLink(_productLinkController.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(l.productLink),
        TextField(
          key: _productLinkFieldKey,
          controller: _productLinkController,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          minLines: 1,
          maxLines: 2,
          inputFormatters: [_productLinkFormatter],
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (_) => setState(() {
            _invalidProductLink = false;
            _loadingProductPage = false;
            _showProductPageFallback = false;
            _productPageNote = null;
            _productPageRequest++;
          }),
          decoration: appFieldDecoration().copyWith(
            errorText: _invalidProductLink ? l.invalidProductLink : null,
            errorMaxLines: 3,
          ),
        ),
        if (autofill)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: link == null || _loadingProductPage ? null : () => _fillFromProductLink(link),
              icon: _loadingProductPage
                  ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_fix_high, size: 18),
              label: Text(_loadingProductPage ? l.loadingProductPage : l.fillFromProductLink),
            ),
          ),
        if (link != null && (!autofill || _showProductPageFallback))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => _openProductLink(link),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(l.openProductLink),
            ),
          ),
        if (_productPageNote case final note?) FieldNote(note),
      ],
    );
  }

  Future<void> _onMenu(String action) async {
    final db = ref.read(databaseProvider);
    final editing = widget.editing!;
    switch (action) {
      case 'duplicate':
        // A copy nearly always needs changing, so it opens straight away.
        final copy = await db.duplicateItem(editing, copyWord: context.l10n.copyWord);
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => AddItemScreen(editing: copy)),
          );
        }
      case 'delete':
        final deleted = await deleteItemWithConfirmation(context, db, editing);
        if (deleted && mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final flat = flattenCategories(categories);

    final isEditing = widget.editing != null;
    final l = context.l10n;

    // Two of the same item are real (two headlamps), so this only points
    // the twin out; often the quantity is what someone actually meant.
    final key = nameKey(_nameController.text);
    final twin = key.isEmpty
        ? null
        : (ref.watch(allItemsProvider).value ?? const <Item>[])
            .where((i) => i.id != widget.editing?.id && nameKey(i.name) == key)
            .firstOrNull;
    final twinCategory = categories.where((c) => c.id == twin?.categoryId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? l.editItem : l.addItem),
        actions: [
          if (isEditing)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz),
              tooltip: l.moreActions,
              onSelected: _onMenu,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'duplicate', child: Text(l.duplicate)),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(l.delete, style: TextStyle(color: AppColors.overWeight)),
                ),
              ],
            ),
        ],
      ),
      // Scrolls — with every field showing it no longer fits a small phone.
      body: SingleChildScrollView(
        padding: clearOfSystemBar(context, const EdgeInsets.all(20)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isEditing) ...[
              _productLinkSection(autofill: true),
              const SizedBox(height: 12),
            ],
            FieldLabel(l.itemName),
            SizedBox(
              height: kFieldHeight,
              child: TextField(
                controller: _nameController,
                decoration: appFieldDecoration(),
              ),
            ),
            if (twin != null)
              FieldNote(twinCategory == null ? l.itemNameExists : l.itemNameExistsIn(twinCategory.localizedName(l))),
            const SizedBox(height: 20),
            FieldLabel(l.weight),
            SizedBox(
              height: kFieldHeight,
              child: TextField(
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: appFieldDecoration().copyWith(
                  suffixIcon: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 1,
                          height: 24,
                          color: AppColors.textPrimary.withValues(alpha: 0.15),
                        ),
                        const SizedBox(width: 8),
                        PopupMenuButton<MassUnit>(
                          initialValue: _weightUnit,
                          onSelected: _onWeightUnitChanged,
                          itemBuilder: (context) => [
                            for (final u in MassUnit.values)
                              PopupMenuItem(value: u, child: Text(u.label(l))),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _weightUnit.label(l),
                                style: TextStyle(color: AppColors.textPrimary),
                              ),
                              const Icon(Icons.arrow_drop_down, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            FieldLabel(
              l.quantity,
              trailing: _quantity > 1 && _preciseGrams != null
                  ? Text(
                      l.weightTotal(formatWeight(context, (_preciseGrams! * _quantity).round())),
                      style: TextStyle(
                        color: AppColors.textSecondary.withValues(alpha: 0.6),
                        fontSize: 12,
                      ),
                    )
                  : null,
            ),
            Container(
              height: kFieldHeight,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.textPrimary.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove, size: 18),
                    color: AppColors.textPrimary,
                    onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$_quantity',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, size: 18),
                    color: AppColors.textPrimary,
                    onPressed: () => setState(() => _quantity++),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FieldLabel(l.category),
            AppSelectField<int?>(
              value: _categoryId,
              onChanged: (v) => setState(() => _categoryId = v),
              options: [
                SelectOption(null, l.noCategory),
                for (final f in flat)
                  SelectOption(f.category.id, f.category.localizedName(l), depth: f.depth + 1),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _createCategory,
                icon: const Icon(Icons.add, size: 18),
                label: Text(l.createCategory),
              ),
            ),
            // No category chosen — the item still needs to know its own
            // section to count toward the right total on the dashboard.
            if (_categoryId == null) ...[
              const SizedBox(height: 20),
              FieldLabel(l.section),
              PackTypeChips(
                value: _itemPackType,
                onChanged: (v) => setState(() => _itemPackType = v),
              ),
            ],
            const SizedBox(height: 20),
            FieldLabel(l.condition),
            AppSelectField<ItemCondition>(
              value: _condition,
              onChanged: (v) => setState(() => _condition = v),
              pinSelectedFirst: true,
              options: [
                for (final c in conditionOrder) SelectOption(c, conditionLabel(l, c)),
              ],
            ),
            const SizedBox(height: 16),
            _ItemWeightOption(
              label: l.wornLabel,
              hint: l.wornHint,
              value: _worn,
              onChanged: (value) => setState(() => _worn = value),
            ),
            _ItemWeightOption(
              label: l.fieldConsumable,
              hint: l.consumableHint,
              value: _consumable,
              onChanged: (value) => setState(() => _consumable = value),
            ),
            const SizedBox(height: 20),
            FieldLabel(l.itemDescription),
            TextField(
              controller: _descriptionController,
              minLines: 2,
              maxLines: 5,
              decoration: appFieldDecoration(),
              keyboardType: TextInputType.multiline,
            ),
            if (isEditing) ...[
              const SizedBox(height: 8),
              _productLinkSection(autofill: false),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: AppColors.overWeight)),
            ],
            const SizedBox(height: 32),
            PrimaryButton(
              label: isEditing ? l.save : l.addItem,
              onPressed: _canSubmit ? _submit : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemWeightOption extends StatelessWidget {
  const _ItemWeightOption({
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            AppCheckbox(value: value, onChanged: onChanged),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 15)),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
