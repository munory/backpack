import 'dart:convert';

import 'package:backpack/common/weight_format.dart';
import 'package:backpack/data/database.dart';
import 'package:backpack/features/data_transfer/gear_csv.dart';
import 'package:backpack/features/data_transfer/gear_import.dart';
import 'package:backpack/features/data_transfer/gear_xlsx.dart';
import 'package:backpack/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ru = lookupAppLocalizations(const Locale('ru'));

  ImportResult importText(String csv, {MassUnit defaultUnit = MassUnit.g}) {
    final table = parseCsv(csv);
    return parseRows(table, guessMapping(table.headers, defaultUnit: defaultUnit));
  }

  group('parseCsv', () {
    test('quotes, doubled quotes, line breaks inside quotes, BOM and CRLF', () {
      final table = parseCsv('﻿Name,Note\r\n"Tent, 2p","say ""hi""\nthere"\r\nStove,x\r\n');
      expect(table.headers, ['Name', 'Note']);
      expect(table.rows.map((r) => r.cells), [
        ['Tent, 2p', 'say "hi"\nthere'],
        ['Stove', 'x'],
      ]);
      expect(table.rows.map((r) => r.lineNumber), [2, 4]);
    });

    test('picks up the semicolon Excel with Russian settings saves with', () {
      final table = parseCsv('Название;Вес, кг\nПалатка;1,5\n');
      expect(table.headers, ['Название', 'Вес, кг']);
      expect(table.rows.single.cells, ['Палатка', '1,5']);
    });

    test('blank lines are ignored', () {
      final row = parseCsv('a,b\n\n1,2\n,\n').rows.single;
      expect(row.cells, ['1', '2']);
      expect(row.lineNumber, 3);
    });
  });

  test('a LighterPack export is recognized and read without asking', () {
    const csv = 'Item Name,Category,desc,qty,weight,unit,url,price,worn,consumable\n'
        'Tent,Shelter,,1,24,oz,,,,\n'
        'Snacks,Food,,3,100,g,,,,Consumable\n'
        'Water,Water,,1,1,kg,,,,Consumable\n';
    final table = parseCsv(csv);
    final mapping = guessMapping(table.headers, defaultUnit: MassUnit.g);
    expect(isConfidentGuess(table.headers, mapping), isTrue);

    final items = parseRows(table, mapping).items;
    expect(items[0].name, 'Tent');
    expect(items[0].weightGrams, 680);
    expect(items[0].packType, isNull);
    expect(items[1].quantity, 3);
    expect(items[1].packType, PackType.food);
    expect(items[2].weightGrams, 1000);
    expect(items[2].packType, PackType.water);
    expect(items.map((i) => i.consumable), [false, true, true]);
  });

  test('a hand-made Russian sheet: unit from the header, weight with a comma', () {
    final result = importText('Наименование;Вес, кг;Кол-во;Категория\nПалатка;1,5;1;Укрытие\n');
    expect(result.items.single.name, 'Палатка');
    expect(result.items.single.weightGrams, 1500);
    expect(result.items.single.categoryName, 'Укрытие');
  });

  test('a unit written in the weight cell wins over the default', () {
    final result = importText('Item,Weight\nTent,1.2 kg\nStakes,60\n');
    expect(result.items.map((i) => i.weightGrams), [1200, 60]);
  });

  test('without any unit in the file the guess is not trusted', () {
    final table = parseCsv('Item,Weight\nTent,1200\n');
    final mapping = guessMapping(table.headers, defaultUnit: MassUnit.g);
    expect(mapping.isComplete, isTrue);
    expect(isConfidentGuess(table.headers, mapping), isFalse);
  });

  test('rows without a name or a usable weight are skipped and counted', () {
    final result = importText('Item,Weight,Unit\nTent,1200,g\n\n,0,gram\nStove,?,g\nPads,,g\nStrap,0,g\n');
    expect(result.items.map((i) => (i.name, i.weightGrams)), [('Tent', 1200), ('Strap', 0)]);
    expect(result.skipped, 3);
    expect(result.skippedRows.map((r) => (r.lineNumber, r.name, r.weight)), [
      (4, '', '0'),
      (5, 'Stove', '?'),
      (6, 'Pads', ''),
    ]);
    expect(result.skippedRows.map((r) => r.issues), [
      [ImportRowIssue.missingName],
      [ImportRowIssue.invalidWeight],
      [ImportRowIssue.missingWeight],
    ]);
  });

  test('Excel keeps the sheet row number for a missing weight after a blank row', () {
    final book = xl.Excel.createExcel();
    final sheet = book[book.getDefaultSheet()!];
    sheet.cell(xl.CellIndex.indexByString('A2')).value = xl.TextCellValue('Вещь');
    sheet.cell(xl.CellIndex.indexByString('B2')).value = xl.TextCellValue('Вес');
    sheet.cell(xl.CellIndex.indexByString('A4')).value = xl.TextCellValue('Котелок');
    final table = readImportTable(book.encode()!, 'gear.xlsx');
    final result = parseRows(table, guessMapping(table.headers, defaultUnit: MassUnit.g));
    expect(result.skippedRows.single.lineNumber, 4);
    expect(result.skippedRows.single.issues, [ImportRowIssue.missingWeight]);
  });

  group('our own exports come back unchanged', () {
    const sleep = Category(uuid: '', updatedAt: 0, id: 1, name: 'Спальная система', packType: PackType.gear);
    const pads = Category(uuid: '', updatedAt: 0, id: 2, name: 'Коврики', packType: PackType.gear, parentId: 1);
    const food = Category(uuid: '', updatedAt: 0, id: 3, name: 'Еда', packType: PackType.food);
    const original = [
      Item(uuid: '', updatedAt: 0, worn: false, id: 1, name: 'Коврик, NeoAir', weightGrams: 340, categoryId: 2,
          condition: ItemCondition.wornOut, quantity: 1, description: 'Проверить «клапан»,\nвзять ремкомплект',
          productLink: 'https://example.com/pad?size=m%2Cl', consumable: true),
      Item(uuid: '', updatedAt: 0, worn: false, id: 2, name: 'Батончик', weightGrams: 50, categoryId: 3,
          condition: ItemCondition.newItem, quantity: 4),
      Item(uuid: '', updatedAt: 0, worn: false, id: 3, name: 'Фляга', weightGrams: 120, condition: ItemCondition.needsReplacement,
          quantity: 2, packType: PackType.water),
    ];

    void expectSame(List<ImportedItem> items) {
      expect(items.map((i) => i.name), ['Коврик, NeoAir', 'Батончик', 'Фляга']);
      expect(items.map((i) => i.weightGrams), [340, 50, 120]);
      expect(items.map((i) => i.quantity), [1, 4, 2]);
      expect(items.map((i) => i.categoryName), ['Коврики', 'Еда', null]);
      expect(items.map((i) => i.parentCategoryName), ['Спальная система', null, null]);
      expect(items.map((i) => i.condition),
          [ItemCondition.wornOut, ItemCondition.newItem, ItemCondition.needsReplacement]);
      expect(items[2].packType, PackType.water);
      expect(items[0].description, original[0].description);
      expect(items.map((item) => item.productLink), [original[0].productLink, null, null]);
      expect(items.map((item) => item.consumable), [true, false, false]);
    }

    test('CSV', () {
      final csv = buildGearCsv(
        items: original,
        categories: const [sleep, pads, food],
        unit: WeightUnit.metric,
        l: ru,
      );
      final table = readImportTable(utf8.encode('﻿$csv'), 'backpack-gear.csv');
      final mapping = guessMapping(table.headers, defaultUnit: MassUnit.oz);
      expect(isConfidentGuess(table.headers, mapping), isTrue);
      expectSame(parseRows(table, mapping).items);
    });

    test('Excel', () {
      final bytes = buildGearXlsx(
        items: original,
        categories: const [sleep, pads, food],
        unit: WeightUnit.metric,
        l: ru,
      );
      final table = readImportTable(bytes, 'backpack-gear.xlsx');
      final mapping = guessMapping(table.headers, defaultUnit: MassUnit.oz);
      expect(isConfidentGuess(table.headers, mapping), isTrue);
      // The workbook is sorted by category — put it back in our order.
      final items = parseRows(table, mapping).items
        ..sort((a, b) => ['Коврик, NeoAir', 'Батончик', 'Фляга']
            .indexOf(a.name)
            .compareTo(['Коврик, NeoAir', 'Батончик', 'Фляга'].indexOf(b.name)));
      expectSame(items);
    });
  });

  test('worn items survive the round trip, and LighterPack\'s "Worn" is understood', () {
    const boots = Item(uuid: '', updatedAt: 0, worn: true, id: 1, name: 'Boots', weightGrams: 900,
        condition: ItemCondition.newItem, quantity: 1, packType: PackType.gear);
    final csv = buildGearCsv(items: const [boots], categories: const [],
        unit: WeightUnit.metric, l: ru);
    final fromCsv = readImportTable(utf8.encode(csv), 'a.csv');
    expect(parseRows(fromCsv, guessMapping(fromCsv.headers, defaultUnit: MassUnit.g))
        .items.single.worn, isTrue);

    final bytes = buildGearXlsx(items: const [boots], categories: const [],
        unit: WeightUnit.metric, l: ru);
    final fromXlsx = readImportTable(bytes, 'a.xlsx');
    expect(parseRows(fromXlsx, guessMapping(fromXlsx.headers, defaultUnit: MassUnit.g))
        .items.single.worn, isTrue);

    final lp = importText('Item Name,Category,desc,qty,weight,unit,url,price,worn,consumable\n'
        'Trail runners,Clothing,,1,600,g,,,Worn,\n'
        'Puffy,Clothing,,1,300,g,,,,\n');
    expect(lp.items.map((i) => i.worn), [true, false]);
  });

  test('a duplicate is the same name in the same category, ignoring case', () {
    const kitchen = Category(uuid: '', updatedAt: 0, id: 1, name: 'Кухня', packType: PackType.gear,
        starterKey: StarterCategory.kitchen);
    const existing = [
      Item(uuid: '', updatedAt: 0, worn: false, id: 1, name: 'Горелка', weightGrams: 80, categoryId: 1,
          condition: ItemCondition.newItem, quantity: 1),
    ];
    final dupes = findDuplicates(
      const [
        ImportedItem(name: 'горелка', weightGrams: 80, categoryName: 'КУХНЯ'),
        ImportedItem(name: 'Горелка', weightGrams: 80, categoryName: 'Запас'),
        ImportedItem(name: 'Котелок', weightGrams: 120, categoryName: 'Кухня'),
        ImportedItem(name: 'Горелка', weightGrams: 80, categoryName: 'Kitchen'),
      ],
      existing: existing,
      categories: const [kitchen],
    );
    expect(dupes, {0, 3});
  });

  test('importing creates missing categories under their parents and reuses existing ones',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final added = await importItems(db, const [
      ImportedItem(name: 'Горелка', weightGrams: 80, categoryName: 'кухня'),
      ImportedItem(name: 'Котелок', weightGrams: 120, categoryName: 'Kitchen'),
      ImportedItem(name: 'Пластырь', weightGrams: 10, categoryName: 'Аптечка'),
      ImportedItem(name: 'Коврик', weightGrams: 340, categoryName: 'Коврики',
          parentCategoryName: 'Спальная система'),
      ImportedItem(name: 'Батончик', weightGrams: 50, packType: PackType.food, quantity: 4),
    ]);
    expect(added, 5);

    final categories = await db.select(db.categories).get();
    Category named(String n) => categories.singleWhere((c) => c.name == n);
    // "кухня" matched the seeded "Кухня" instead of making a second one.
    expect(categories.where((c) => c.name.toLowerCase() == 'кухня'), hasLength(1));
    expect(named('Аптечка').icon, 'firstAid');
    expect(named('Коврики').parentId, named('Спальная система').id);

    final items = {for (final i in await db.select(db.items).get()) i.name: i};
    expect(items['Горелка']!.categoryId, named('Кухня').id);
    expect(items['Котелок']!.categoryId, named('Кухня').id);
    expect(items['Батончик']!.categoryId, isNull);
    expect(items['Батончик']!.packType, PackType.food);
    expect(items['Батончик']!.quantity, 4);
  });

  test('legacy category suggestions and manual choices agree in preview and import', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final initial = await db.select(db.categories).get();
    final kitchen = initial.singleWhere((c) => c.starterKey == StarterCategory.kitchen);
    final clothing = initial.singleWhere((c) => c.starterKey == StarterCategory.clothing);
    await db.updateCategory(id: kitchen.id, name: 'Кухня', parentId: null, packType: kitchen.packType);
    await db.addItem(
      name: 'Котелок',
      weightGrams: 100,
      categoryId: kitchen.id,
      condition: ItemCondition.newItem,
    );
    final categories = await db.select(db.categories).get();
    final existing = await db.select(db.items).get();
    const incoming = [
      ImportedItem(name: 'Котелок', weightGrams: 100, categoryName: 'Kitchen'),
      ImportedItem(name: 'Ложка', weightGrams: 10, categoryName: 'Kitchen'),
    ];
    final path = incoming.first.categoryPath!;
    expect(ImportCategoryMatcher(categories).destination(path)?.id, kitchen.id);
    expect(countNewCategories(incoming, categories), 0);
    expect(findDuplicates(incoming, existing: existing, categories: categories), {0});

    final create = {path: createImportCategory};
    expect(countNewCategories(incoming, categories, categoryChoices: create), 1);
    expect(findDuplicates(incoming, existing: existing, categories: categories, categoryChoices: create), isEmpty);
    await importItems(db, [incoming.first], categoryChoices: create);
    final importedKitchen = (await db.select(db.categories).get()).singleWhere((c) => c.name == 'Kitchen');
    expect((await db.select(db.items).get()).where((i) => i.categoryId == importedKitchen.id), hasLength(1));

    await importItems(db, [incoming.last], categoryChoices: {path: clothing.id});
    expect((await db.select(db.items).get()).singleWhere((i) => i.name == 'Ложка').categoryId, clothing.id);
  });

  test('adding import duplicates reserves distinct copy names in the selected category', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final categories = await db.select(db.categories).get();
    final kitchen = categories.singleWhere((c) => c.starterKey == StarterCategory.kitchen);
    for (final name in ['Cup', 'CUP (копия)']) {
      await db.addItem(
        name: name,
        weightGrams: 10,
        categoryId: kitchen.id,
        condition: ItemCondition.newItem,
      );
    }
    const incoming = [
      ImportedItem(name: 'Cup', weightGrams: 10, categoryName: 'Tableware'),
      ImportedItem(name: 'Cup', weightGrams: 20, categoryName: 'Tableware'),
      ImportedItem(name: 'Cup (копия 2)', weightGrams: 30, categoryName: 'Tableware'),
      ImportedItem(name: 'Cup', weightGrams: 40, categoryName: 'Clothing'),
    ];
    final choices = {incoming.first.categoryPath!: kitchen.id};
    final existing = await db.select(db.items).get();
    final duplicates = findDuplicates(incoming, existing: existing, categories: categories, categoryChoices: choices);
    final names = importCopyNames(
      incoming,
      existing: existing,
      matcher: ImportCategoryMatcher(categories),
      duplicates: duplicates,
      copyWord: 'копия',
      categoryChoices: choices,
    );
    expect(names, {0: 'Cup (копия 3)', 1: 'Cup (копия 4)'});

    expect(await importItems(db, incoming, categoryChoices: choices, copyWord: 'копия'), 4);
    final saved = (await db.select(db.items).get()).skip(2);
    expect(saved.map((item) => item.name), ['Cup (копия 3)', 'Cup (копия 4)', 'Cup (копия 2)', 'Cup']);
    expect(saved.take(3).map((item) => item.categoryId), everyElement(kitchen.id));
  });

  test('uncategorized rows can be assigned without creating new categories', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final categories = await db.select(db.categories).get();
    final matcher = ImportCategoryMatcher(categories);
    final kitchen = categories.singleWhere((c) => c.starterKey == StarterCategory.kitchen);
    const pot = ImportedItem(name: 'Котелок 900 мл', weightGrams: 172, quantity: 2);
    const flask = ImportedItem(name: 'Пустая фляга', weightGrams: 35);
    const mixed = ImportedItem(name: 'Кружка и спальник', weightGrams: 120);
    expect(matcher.suggestForItem(pot)?.id, kitchen.id);
    expect(matcher.suggestForItem(flask), isNull);
    expect(matcher.suggestForItem(mixed), isNull);
    expect(matcher.suggestForItem(const ImportedItem(
      name: 'Котелок',
      weightGrams: 200,
      packType: PackType.water,
    )), isNull);

    final assigned = pot.assignToCategory(kitchen.id);
    expect(countNewCategories([assigned, flask], categories), 0);
    await importItems(db, [assigned, flask]);
    expect(await db.select(db.categories).get(), hasLength(categories.length));
    final items = await db.select(db.items).get();
    expect(items.first.categoryId, kitchen.id);
    expect(items.first.quantity, 2);
    expect(items.last.categoryId, isNull);
    expect(findDuplicates([pot], existing: items, categories: categories), isEmpty);
    expect(findDuplicates([assigned], existing: items, categories: categories), {0});
  });
}
