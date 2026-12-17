import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../common/text_format.dart' show nameKey, nextCopyName;
import '../l10n/app_localizations.dart';

part 'database.g.dart';

/// Which section of the dashboard a category's weight is counted under.
enum PackType { food, gear, water }

/// The built-in label of a starter category, until the user renames it.
enum StarterCategory {
  packs, sleep, kitchen, clothing, food, water;

  String label(AppLocalizations l) => switch (this) {
        packs => l.seedPacks,
        sleep => l.seedSleep,
        kitchen => l.seedKitchen,
        clothing => l.seedClothing,
        food => l.packFood,
        water => l.packWater,
      };

  Iterable<String> get translatedNames => AppLocalizations.supportedLocales.map(
        (locale) => label(lookupAppLocalizations(locale)),
      );

  static StarterCategory? availableFor(
    String name,
    Iterable<Category> categories, {
    required int? parentId,
    int? exceptId,
  }) {
    final key = nameKey(name);
    final starter = values.where((value) => value.translatedNames.any((label) => nameKey(label) == key)).firstOrNull;
    if (starter == null) return null;
    final aliases = starter.translatedNames.map(nameKey).toSet();
    final taken = categories.any((category) =>
        category.id != exceptId &&
        category.parentId == parentId &&
        (category.starterKey == starter ||
            aliases.contains(nameKey(category.name)) ||
            aliases.contains(nameKey(category.translatedName ?? ''))));
    return taken ? null : starter;
  }
}

/// Rough condition of a gear item, set when adding it.
enum ItemCondition { newItem, needsReplacement, wornOut }

/// The app's own light/dark preference — independent of the system
/// setting, since someone may want this app dark while the rest of their
/// phone stays light (or vice versa). [system] defers to the phone.
enum AppThemeMode { system, light, dark }

/// The app's own language — [system] follows the phone.
enum AppLanguage { system, ru, en }

/// How weights are shown and typed in — always stored in grams regardless.
enum WeightUnit { metric, imperial }

/// Now, as stored in every `updatedAt` — milliseconds since the epoch, so
/// two edits a moment apart on different devices still order correctly.
int nowMs() => DateTime.now().millisecondsSinceEpoch;

const _uuid = Uuid();

/// What every synced row carries. [uuid] is the row's identity across
/// devices — the local `id` differs from phone to phone. [updatedAt] is
/// bumped by a database trigger on any change that doesn't set it itself
/// (see [_createSyncSchema]), so no call site can forget; the newer edit
/// wins when two devices disagree.
mixin Synced on Table {
  TextColumn get uuid => text().clientDefault(() => _uuid.v4())();
  IntColumn get updatedAt => integer().clientDefault(nowMs)();
}

/// The master, trip-independent organizational tree (e.g. Sleep System >
/// Base layers). Shared across every trip.
class Categories extends Table with Synced {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get starterKey => textEnum<StarterCategory>().nullable()();
  TextColumn get translatedName => text().nullable()();
  TextColumn get translatedNameLanguage => text().nullable()();
  IntColumn get parentId =>
      integer().nullable().references(Categories, #id)();

  /// Denormalized on every row (inherited from the root category at creation
  /// time) so dashboard totals can be a plain GROUP BY instead of a
  /// recursive tree walk.
  IntColumn get packType =>
      intEnum<PackType>()();

  /// Key into `categoryIconOptions`/`categoryColorOptions` (lib/common/
  /// category_style.dart) — null means "use the old per-section default",
  /// so existing categories don't suddenly need a choice made for them.
  TextColumn get icon => text().nullable()();
  TextColumn get color => text().nullable()();
}

/// The master gear closet — every item the user owns, regardless of which
/// trip(s) it has been packed for.
class Items extends Table with Synced {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get weightGrams => integer()();

  /// Optional — an item can be saved before you've figured out (or created)
  /// a category for it. Organize it later; it still counts toward the
  /// total in the meantime via [packType] below.
  IntColumn get categoryId => integer().nullable().references(Categories, #id)();
  IntColumn get condition => intEnum<ItemCondition>()();

  /// Only meaningful when [categoryId] is null — an uncategorized item
  /// still needs to know whether it's Food/Gear/Water to count correctly.
  /// Once it has a category, the category's packType wins instead.
  IntColumn get packType => intEnum<PackType>().nullable()();

  /// How many identical units this row represents (5 tent stakes, 3 spare
  /// batteries) — [weightGrams] is the weight of ONE, multiplied by this
  /// everywhere weight gets totaled. An alternative to duplicating the item
  /// N times for something you own several identical copies of.
  IntColumn get quantity => integer().withDefault(const Constant(1))();

  /// Worn while hiking (boots, the shell you walk in) rather than carried
  /// in the pack — left out of the pack and base weight, counted
  /// separately. Set on the item itself: what you hike in rarely changes
  /// trip to trip.
  BoolColumn get worn => boolean().withDefault(const Constant(false))();
  TextColumn get description => text().nullable()();
  TextColumn get productLink => text().nullable()();
  BoolColumn get consumable => boolean().nullable()();
}

/// A single trip/hike — or, before the user has bothered to name one, just
/// "the pack currently being put together". Target weight is optional and
/// set explicitly by the user whenever they choose to — never defaulted.
class Trips extends Table with Synced {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get targetWeightGrams => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Both optional — a trip can be planned before dates are known. A trip
  /// whose [endDate] has passed is shown in the "Архив" group.
  DateTimeColumn get startDate => dateTime().nullable()();
  DateTimeColumn get endDate => dateTime().nullable()();

  /// The scratch list for sizing up gear without a planned trip — created
  /// automatically the first time something is ticked in Инвентарь with no
  /// trip yet. Can later be turned into a real trip ("Превратить в поход").
  BoolColumn get isDraft => boolean().withDefault(const Constant(false))();
}

/// Which items from the master closet are packed for a given trip.
class TripItems extends Table {
  IntColumn get tripId => integer().references(Trips, #id)();
  IntColumn get itemId => integer().references(Items, #id)();

  /// How many of the item's owned units go on this trip (5 gas cans owned,
  /// 2 taken). Null means "all of them" — so raising the item's own
  /// quantity later carries through without touching every trip.
  IntColumn get quantity => integer().nullable()();

  /// Physically put in the bag while packing — a separate state from being
  /// on the trip's list at all (planning vs. the night-before packing run).
  BoolColumn get inBag => boolean().withDefault(const Constant(false))();

  /// No uuid of its own: across devices a row is identified by its trip's
  /// and item's uuids together — two phones adding the same item to the
  /// same trip are one row, not two.
  IntColumn get updatedAt => integer().clientDefault(nowMs)();

  @override
  Set<Column> get primaryKey => {tripId, itemId};
}

/// Synced rows deleted on this device, waiting to be deleted in the cloud
/// too — so another device's copy doesn't bring them back. Filled by
/// database triggers (see [_createSyncSchema]), never by app code.
class SyncDeletions extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The table the row was in: categories, items, trips or trip_items.
  TextColumn get entity => text()();

  /// The row's uuid — for trip_items, "tripUuid/itemUuid".
  TextColumn get entityKey => text()();
  IntColumn get deletedAt => integer()();
}

/// Synced rows created or changed on this device since they were last sent
/// to the cloud — one entry per row however often it changed, filled by
/// database triggers (see [_createSyncSchema]). A queue, not a timestamp
/// comparison, so a phone whose clock jumps back still sends every edit.
/// [rowKey] is the local id — for trip_items "tripId/itemId".
class SyncOutbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entity => text()();
  TextColumn get rowKey => text()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {entity, rowKey},
      ];
}

/// Sync's own bookmark, one row: how far into the cloud's change log this
/// device has read, and which account the local data was last synced with.
class SyncState extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();

  /// The server's `cursor` from the last sync; 0 = never synced.
  IntColumn get cursor => integer().withDefault(const Constant(0))();

  /// The account id the data was synced with — another one signing in
  /// means a first sync for it (stage 13.2).
  TextColumn get accountId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Single-row table holding app-wide state: which trip is the active one
/// shown on the dashboard, and the user's own light/dark preference.
class AppSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  IntColumn get activeTripId =>
      integer().nullable().references(Trips, #id)();
  IntColumn get themeMode =>
      intEnum<AppThemeMode>().withDefault(const Constant(0))();
  IntColumn get language =>
      intEnum<AppLanguage>().withDefault(const Constant(0))();

  /// Null until picked in Профиль — then the language decides (kilograms
  /// for Russian, pounds for English).
  IntColumn get weightUnit => intEnum<WeightUnit>().nullable()();

  /// Ask before deleting an item? On until "Больше не спрашивать" is ticked
  /// in that question; back on from Профиль. Categories and trips are
  /// always asked about — too much goes with them.
  BoolColumn get confirmItemDelete => boolean().withDefault(const Constant(true))();

  /// Shown the first-launch intro once on this device? Kept device-local
  /// (never synced) and preserved across "Очистить все данные"; the user can
  /// always replay the intro from Профиль → О приложении.
  BoolColumn get hasSeenIntro => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Categories, Items, Trips, TripItems, AppSettings, SyncDeletions, SyncOutbox, SyncState])
class AppDatabase extends _$AppDatabase {
  /// [seedLanguage] names the starter categories on a brand-new install —
  /// the phone's language, since nobody has picked one in the app yet.
  AppDatabase({this.seedLanguage = 'en'}) : super(_openConnection());

  /// For tests only — takes an executor directly (an in-memory database)
  /// instead of opening the real file on disk via [_openConnection].
  AppDatabase.forTesting(super.executor, {this.seedLanguage = 'ru'});

  final String seedLanguage;

  @override
  int get schemaVersion => 28;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createSyncSchema();
          await into(appSettings).insert(const AppSettingsCompanion());
          await into(syncState).insert(const SyncStateCompanion());
          await _seedDefaultCategories();
        },
        onUpgrade: (m, from, to) async {
          if (from < 13) {
            // Nothing below schema 13 was ever a real install — only test
            // data on dev emulators — so this old dev-only path (wipe +
            // recreate + reseed) stays as a safety net for it. Every real
            // migration from here on must be additive; see below.
            for (final table in allTables) {
              await m.deleteTable(table.actualTableName);
            }
            await m.createAll();
            await _createSyncSchema();
            await into(appSettings).insert(const AppSettingsCompanion());
            await into(syncState).insert(const SyncStateCompanion());
            await _seedDefaultCategories();
            return;
          }

          // from >= 13: real installs may exist — never wipe. Add one
          // `if (from < N) ...` step per schema bump from here on, each
          // doing only the additive change that version introduced (new
          // column/table/etc.), and nothing here may re-seed defaults or
          // re-insert the AppSettings row — both already exist for a real
          // install.
          if (from < 14) {
            await m.addColumn(appSettings, appSettings.themeMode);
          }
          if (from < 15) {
            await m.addColumn(trips, trips.startDate);
            await m.addColumn(trips, trips.endDate);
            await m.addColumn(tripItems, tripItems.quantity);
            await m.addColumn(tripItems, tripItems.inBag);
          }
          if (from < 16) {
            await m.addColumn(trips, trips.isDraft);
            // The old auto-created list was named "Мои сборы" — it is
            // exactly what a draft is now, so it becomes one.
            await (update(trips)..where((t) => t.name.equals('Мои сборы'))).write(
              const TripsCompanion(isDraft: Value(true), name: Value('Черновик')),
            );
          }
          if (from < 17) {
            await m.addColumn(appSettings, appSettings.language);
          }
          if (from < 18) {
            await m.addColumn(appSettings, appSettings.weightUnit);
          }
          if (from < 19) {
            await m.addColumn(items, items.worn);
          }
          if (from < 20) {
            // SQLite can't add a NOT NULL column without a constant default,
            // so the columns go in with a placeholder that every existing
            // row then gets replaced: its own uuid, and "changed now".
            for (final table in const ['categories', 'items', 'trips']) {
              await customStatement(
                  "ALTER TABLE $table ADD COLUMN uuid TEXT NOT NULL DEFAULT ''");
              await customStatement(
                  'ALTER TABLE $table ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0');
              final rows = await customSelect('SELECT id FROM $table').get();
              for (final row in rows) {
                await customUpdate(
                  'UPDATE $table SET uuid = ?, updated_at = ? WHERE id = ?',
                  variables: [
                    Variable(_uuid.v4()),
                    Variable(nowMs()),
                    Variable(row.read<int>('id')),
                  ],
                );
              }
            }
            await customStatement(
                'ALTER TABLE trip_items ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0');
            await customStatement('UPDATE trip_items SET updated_at = ${nowMs()}');
            await m.createTable(syncDeletions);
            await _createSyncSchema();
          }
          if (from < 21) {
            // The touch triggers changed (they never move a row back in
            // time now) — replaced, then the outbox and its triggers added.
            for (final table in const ['categories', 'items', 'trips', 'trip_items']) {
              await customStatement('DROP TRIGGER IF EXISTS ${table}_touch');
            }
            await m.createTable(syncOutbox);
            await m.createTable(syncState);
            await into(syncState).insert(const SyncStateCompanion());
            await _createSyncSchema();
          }
          if (from < 22) {
            await m.addColumn(appSettings, appSettings.confirmItemDelete);
          }
          if (from < 23) {
            await m.addColumn(categories, categories.starterKey);
          }
          if (from < 24) {
            await m.addColumn(categories, categories.translatedName);
            await m.addColumn(categories, categories.translatedNameLanguage);
          }
          if (from < 25) {
            await _enableLegacyStarterNames();
          }
          if (from < 26) {
            await m.addColumn(items, items.description);
            await m.addColumn(items, items.consumable);
          }
          if (from < 27) {
            await m.addColumn(items, items.productLink);
          }
          if (from < 28) {
            await m.addColumn(appSettings, appSettings.hasSeenIntro);
          }
        },
      );

  Future<void> _enableLegacyStarterNames() async {
    final all = await select(categories).get();
    final updates = <(Category, StarterCategory)>[];
    for (final category in all) {
      if (category.starterKey != null || category.translatedName != null) continue;
      final starter = StarterCategory.availableFor(
        category.name, all, parentId: category.parentId, exceptId: category.id,
      );
      if (starter != null) updates.add((category, starter));
    }
    if (updates.isEmpty) return;

    // The automatic backfill changes local display only. Preserve sync
    // timestamps and queued edits as they were before the upgrade.
    await transaction(() async {
      final triggers = await customSelect(
        "SELECT name, sql FROM sqlite_master WHERE type = 'trigger' "
        "AND name IN ('categories_touch', 'categories_queue_update')",
      ).get();
      for (final trigger in triggers) {
        await customStatement('DROP TRIGGER ${trigger.read<String>('name')}');
      }
      for (final (category, starter) in updates) {
        await (update(categories)..where((c) => c.id.equals(category.id))).write(
          CategoriesCompanion(starterKey: Value(starter)),
        );
      }
      for (final trigger in triggers) {
        await customStatement(trigger.read<String>('sql'));
      }
    });
  }

  /// The database's own half of sync bookkeeping, kept out of app code so
  /// no write can forget it:
  /// - every uuid is unique;
  /// - any update that doesn't set `updated_at` itself gets it bumped to
  ///   now (one that does — sync applying a change from the cloud — keeps
  ///   the value it set). Never backwards, though: if the row came from a
  ///   device whose clock runs ahead, an edit here still ends up later than
  ///   it, or the cloud would take the edit for an old one and drop it;
  /// - every insert or update is queued in [SyncOutbox] for sending;
  /// - every delete of a synced row is logged in [SyncDeletions].
  /// Idempotent, so it can run on create and in a migration alike.
  Future<void> _createSyncSchema() async {
    const now = "CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)";
    for (final table in const ['categories', 'items', 'trips']) {
      await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS ${table}_uuid ON $table (uuid)');
      await customStatement('''
        CREATE TRIGGER IF NOT EXISTS ${table}_touch AFTER UPDATE ON $table
        WHEN NEW.updated_at = OLD.updated_at
        BEGIN
          UPDATE $table SET updated_at = MAX($now, OLD.updated_at + 1) WHERE id = NEW.id;
        END''');
      for (final event in const ['INSERT', 'UPDATE']) {
        await customStatement('''
          CREATE TRIGGER IF NOT EXISTS ${table}_queue_${event.toLowerCase()} AFTER $event ON $table
          BEGIN
            INSERT OR REPLACE INTO sync_outbox (entity, row_key) VALUES ('$table', CAST(NEW.id AS TEXT));
          END''');
      }
      await customStatement('''
        CREATE TRIGGER IF NOT EXISTS ${table}_forget AFTER DELETE ON $table
        BEGIN
          INSERT INTO sync_deletions (entity, entity_key, deleted_at)
          VALUES ('$table', OLD.uuid, $now);
        END''');
    }
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trip_items_touch AFTER UPDATE ON trip_items
      WHEN NEW.updated_at = OLD.updated_at
      BEGIN
        UPDATE trip_items SET updated_at = MAX($now, OLD.updated_at + 1)
        WHERE trip_id = NEW.trip_id AND item_id = NEW.item_id;
      END''');
    for (final event in const ['INSERT', 'UPDATE']) {
      await customStatement('''
        CREATE TRIGGER IF NOT EXISTS trip_items_queue_${event.toLowerCase()} AFTER $event ON trip_items
        BEGIN
          INSERT OR REPLACE INTO sync_outbox (entity, row_key)
          VALUES ('trip_items', NEW.trip_id || '/' || NEW.item_id);
        END''');
    }
    // Logged only while the trip and the item both still exist — once
    // either is gone, its own deletion already takes the link with it.
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trip_items_forget AFTER DELETE ON trip_items
      WHEN EXISTS (SELECT 1 FROM trips WHERE id = OLD.trip_id)
        AND EXISTS (SELECT 1 FROM items WHERE id = OLD.item_id)
      BEGIN
        INSERT INTO sync_deletions (entity, entity_key, deleted_at)
        VALUES ('trip_items',
          (SELECT uuid FROM trips WHERE id = OLD.trip_id) || '/' ||
          (SELECT uuid FROM items WHERE id = OLD.item_id),
          $now);
      END''');
  }

  /// A starter closet structure so a brand-new user isn't staring at a
  /// totally empty app — every one of these is a perfectly ordinary,
  /// renameable/deletable category. "Рюкзаки" is just like any other —
  /// a backpack is simply a piece of gear, same as a stove or a jacket.
  Future<void> _seedDefaultCategories([String? language]) async {
    final code = language ?? seedLanguage;
    final l = lookupAppLocalizations(Locale(code == 'ru' ? 'ru' : 'en'));
    final starters = [
      (StarterCategory.packs, PackType.gear, 'backpack', 'terracotta'),
      (StarterCategory.sleep, PackType.gear, 'sleep', 'plum'),
      (StarterCategory.kitchen, PackType.gear, 'kitchen', 'mustard'),
      (StarterCategory.clothing, PackType.gear, 'clothing', 'sage'),
      (StarterCategory.food, PackType.food, 'food', 'terracotta'),
      (StarterCategory.water, PackType.water, 'water', 'teal'),
    ];
    for (final (starter, packType, icon, color) in starters) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: starter.label(l),
          starterKey: Value(starter),
          packType: packType,
          icon: Value(icon),
          color: Value(color),
        ),
      );
    }
  }

  Future<Trip?> activeTrip() async {
    final settings = await select(appSettings).getSingle();
    if (settings.activeTripId == null) return null;
    return (select(trips)..where((t) => t.id.equals(settings.activeTripId!)))
        .getSingleOrNull();
  }

  /// Creates a trip and makes it the active one. With [copyFromTripId], the
  /// new trip starts with that trip's whole list (and per-trip quantities) —
  /// most trips reuse most of the last one's gear — but nothing is marked
  /// as already in the bag.
  Future<int> createTrip({
    required String name,
    int? targetWeightGrams,
    DateTime? startDate,
    DateTime? endDate,
    int? copyFromTripId,
    bool isDraft = false,
  }) {
    return transaction(() async {
      final tripId = await into(trips).insert(
        TripsCompanion.insert(
          name: name,
          targetWeightGrams: Value(targetWeightGrams),
          startDate: Value(startDate),
          endDate: Value(endDate),
          isDraft: Value(isDraft),
        ),
      );
      if (copyFromTripId != null) {
        final rows = await (select(tripItems)
              ..where((t) => t.tripId.equals(copyFromTripId)))
            .get();
        for (final row in rows) {
          await into(tripItems).insert(
            TripItemsCompanion.insert(
              tripId: tripId,
              itemId: row.itemId,
              quantity: Value(row.quantity),
            ),
          );
        }
      }
      await setActiveTrip(tripId);
      return tripId;
    });
  }

  Future<void> updateTrip({
    required int id,
    required String name,
    int? targetWeightGrams,
    DateTime? startDate,
    DateTime? endDate,
    bool? isDraft,
  }) {
    return (update(trips)..where((t) => t.id.equals(id))).write(
      TripsCompanion(
        name: Value(name),
        targetWeightGrams: Value(targetWeightGrams),
        startDate: Value(startDate),
        endDate: Value(endDate),
        // Passing false is "Превратить в поход"; null leaves it as is.
        isDraft: isDraft == null ? const Value.absent() : Value(isDraft),
      ),
    );
  }

  /// A copy of [trip] with the same list, named "X (копия)"/"(копия N)" the
  /// same way duplicated items are. Becomes the active trip.
  Future<int> duplicateTrip(Trip trip, {String copyWord = 'копия'}) async {
    final all = await select(trips).get();
    return createTrip(
      name: nextCopyName(trip.name, all.map((t) => t.name), copyWord),
      targetWeightGrams: trip.targetWeightGrams,
      startDate: trip.startDate,
      endDate: trip.endDate,
      copyFromTripId: trip.id,
    );
  }

  /// Deletes a trip and its list. If it was the active one, the most
  /// recently created remaining trip takes over (or none, if it was last).
  Future<void> deleteTrip(int id) {
    return transaction(() async {
      await (delete(tripItems)..where((t) => t.tripId.equals(id))).go();
      await (delete(trips)..where((t) => t.id.equals(id))).go();
      final settings = await select(appSettings).getSingle();
      if (settings.activeTripId == id) {
        final next = await (select(trips)
              ..orderBy([(t) => OrderingTerm.desc(t.createdAt), (t) => OrderingTerm.desc(t.id)])
              ..limit(1))
            .getSingleOrNull();
        await setActiveTrip(next?.id);
      }
    });
  }

  Future<void> setActiveTrip(int? tripId) {
    return update(appSettings).write(AppSettingsCompanion(activeTripId: Value(tripId)));
  }

  /// [quantity] null means "all owned units".
  Future<void> setTripItemQuantity(int tripId, int itemId, int? quantity) {
    return (update(tripItems)
          ..where((t) => t.tripId.equals(tripId) & t.itemId.equals(itemId)))
        .write(TripItemsCompanion(quantity: Value(quantity)));
  }

  Future<void> setInBag(int tripId, int itemId, bool inBag) {
    return (update(tripItems)
          ..where((t) => t.tripId.equals(tripId) & t.itemId.equals(itemId)))
        .write(TripItemsCompanion(inBag: Value(inBag)));
  }

  /// "Начать заново" in packing mode — unchecks everything, keeps the list.
  Future<void> resetInBag(int tripId) {
    return (update(tripItems)..where((t) => t.tripId.equals(tripId)))
        .write(const TripItemsCompanion(inBag: Value(false)));
  }

  /// Returns the active trip, silently creating an unnamed/untargeted one
  /// first if none exists yet — so packing gear never requires filling out
  /// a form first.
  Future<int> ensureActiveTrip() async {
    final settings = await select(appSettings).getSingle();
    if (settings.activeTripId != null) return settings.activeTripId!;
    return createTrip(name: 'Черновик', isDraft: true);
  }

  /// Adds or removes an item from the active trip's pack (creating the
  /// active trip on first use, per [ensureActiveTrip]). A backpack is just
  /// gear — no special casing here for it or any other category.
  /// [quantity] is how many of the owned units go (2 of 5 chocolate bars);
  /// null means all of them.
  Future<void> setItemPacked(int itemId, bool packed, {int? quantity}) async {
    final tripId = await ensureActiveTrip();
    if (packed) {
      await into(tripItems).insert(
        TripItemsCompanion.insert(tripId: tripId, itemId: itemId, quantity: Value(quantity)),
        mode: InsertMode.insertOrIgnore,
      );
    } else {
      await (delete(tripItems)
            ..where((t) => t.tripId.equals(tripId) & t.itemId.equals(itemId)))
          .go();
    }
  }

  /// Packs or unpacks several items at once — a whole category ticked in
  /// Инвентарь. Packing takes all units of each; an item already on the
  /// list keeps the quantity picked for it.
  Future<void> setItemsPacked(List<int> itemIds, bool packed) {
    return transaction(() async {
      final tripId = await ensureActiveTrip();
      if (packed) {
        await batch((b) {
          for (final id in itemIds) {
            b.insert(
              tripItems,
              TripItemsCompanion.insert(tripId: tripId, itemId: id),
              mode: InsertMode.insertOrIgnore,
            );
          }
        });
      } else {
        await (delete(tripItems)..where((t) => t.tripId.equals(tripId) & t.itemId.isIn(itemIds))).go();
      }
    });
  }

  /// Takes everything in [categoryId] — and its subcategories — off the
  /// trip's list, like unticking each item. The category and the gear stay
  /// in the closet. A null [categoryId] is "Неразобранное": the gear with
  /// no category.
  Future<void> removeCategoryFromTrip(int tripId, int? categoryId) {
    return transaction(() async {
      if (categoryId == null) {
        final loose = [for (final i in await (select(items)..where((i) => i.categoryId.isNull())).get()) i.id];
        await (delete(tripItems)..where((t) => t.tripId.equals(tripId) & t.itemId.isIn(loose))).go();
        return;
      }
      final all = await select(categories).get();
      final ids = {categoryId};
      var grew = true;
      while (grew) {
        final before = ids.length;
        ids.addAll(all.where((c) => ids.contains(c.parentId)).map((c) => c.id));
        grew = ids.length > before;
      }
      final itemIds = [
        for (final i in await (select(items)..where((i) => i.categoryId.isIn(ids))).get()) i.id,
      ];
      await (delete(tripItems)
            ..where((t) => t.tripId.equals(tripId) & t.itemId.isIn(itemIds)))
          .go();
    });
  }

  Future<void> updateTripTarget(int tripId, int? targetWeightGrams) {
    return (update(trips)..where((t) => t.id.equals(tripId))).write(
      TripsCompanion(targetWeightGrams: Value(targetWeightGrams)),
    );
  }

  Future<void> updateThemeMode(AppThemeMode mode) {
    return update(appSettings).write(AppSettingsCompanion(themeMode: Value(mode)));
  }

  Future<void> updateLanguage(AppLanguage language) {
    return update(appSettings).write(AppSettingsCompanion(language: Value(language)));
  }

  /// "Очистить все данные": every item, category and trip goes, and the app
  /// is back to a fresh install — starter categories in [language] — while
  /// the user's own settings (theme, language, units) stay.
  Future<void> clearAllData({required String language}) {
    return transaction(() async {
      await setActiveTrip(null);
      await delete(tripItems).go();
      await delete(trips).go();
      await delete(items).go();
      await delete(categories).go();
      await _seedDefaultCategories(language);
    });
  }

  Future<void> updateConfirmItemDelete(bool ask) {
    return update(appSettings).write(AppSettingsCompanion(confirmItemDelete: Value(ask)));
  }

  Future<void> updateWeightUnit(WeightUnit unit) {
    return update(appSettings).write(AppSettingsCompanion(weightUnit: Value(unit)));
  }

  Future<void> markIntroSeen() {
    return update(appSettings).write(const AppSettingsCompanion(hasSeenIntro: Value(true)));
  }

  /// Applies the user's choice from the first-launch starter categories screen.
  /// Only operates when the gear closet has zero items so an existing user's
  /// data can never be touched. Keeps already-seeded categories that remain
  /// selected, removes unselected empty starters, and inserts any missing ones.
  Future<void> applyStarterCategories(
    Set<StarterCategory> selected, {
    required String language,
  }) {
    return transaction(() async {
      final hasItems = (await (select(items)..limit(1)).get()).isNotEmpty;
      if (hasItems) return;

      final existing = await select(categories).get();
      final kept = <StarterCategory>{};
      for (final category in existing) {
        final key = category.starterKey;
        if (key == null) continue;
        if (selected.contains(key)) {
          kept.add(key);
        } else {
          await (delete(categories)..where((c) => c.id.equals(category.id))).go();
        }
      }

      final missing = [for (final s in StarterCategory.values) if (selected.contains(s) && !kept.contains(s)) s];
      if (missing.isEmpty) return;

      final l = lookupAppLocalizations(Locale(language == 'ru' ? 'ru' : 'en'));
      const specs = {
        StarterCategory.packs: (PackType.gear, 'backpack', 'terracotta'),
        StarterCategory.sleep: (PackType.gear, 'sleep', 'plum'),
        StarterCategory.kitchen: (PackType.gear, 'kitchen', 'mustard'),
        StarterCategory.clothing: (PackType.gear, 'clothing', 'sage'),
        StarterCategory.food: (PackType.food, 'food', 'terracotta'),
        StarterCategory.water: (PackType.water, 'water', 'teal'),
      };
      for (final starter in missing) {
        final (packType, icon, color) = specs[starter]!;
        await into(categories).insert(
          CategoriesCompanion.insert(
            name: starter.label(l),
            starterKey: Value(starter),
            packType: packType,
            icon: Value(icon),
            color: Value(color),
          ),
        );
      }
    });
  }

  /// Adds an item to the master gear closet. Not tied to any trip — packing
  /// it for a specific trip is a separate, later action. [categoryId] is
  /// optional; when omitted, [packType] is what makes it count correctly.
  Future<int> addItem({
    required String name,
    required int weightGrams,
    int? categoryId,
    required ItemCondition condition,
    PackType? packType,
    int quantity = 1,
    bool worn = false,
    String? description,
    String? productLink,
    bool consumable = false,
  }) {
    return into(items).insert(
      ItemsCompanion.insert(
        name: name,
        weightGrams: weightGrams,
        categoryId: Value(categoryId),
        condition: condition,
        packType: Value(packType),
        quantity: Value(quantity),
        worn: Value(worn),
        description: Value(description),
        productLink: Value(productLink),
        consumable: Value(consumable),
      ),
    );
  }

  Future<void> updateItem({
    required int id,
    required String name,
    required int weightGrams,
    int? categoryId,
    required ItemCondition condition,
    PackType? packType,
    int quantity = 1,
    bool worn = false,
    Value<String?> description = const Value.absent(),
    Value<String?> productLink = const Value.absent(),
    Value<bool?> consumable = const Value.absent(),
  }) {
    return (update(items)..where((i) => i.id.equals(id))).write(
      ItemsCompanion(
        name: Value(name),
        weightGrams: Value(weightGrams),
        categoryId: Value(categoryId),
        condition: Value(condition),
        packType: Value(packType),
        quantity: Value(quantity),
        worn: Value(worn),
        description: description,
        productLink: productLink,
        consumable: consumable,
      ),
    );
  }

  /// Copies an item as a new, separate closet entry — starts unpacked even
  /// if the original is currently packed, so weight doesn't silently double
  /// on the active trip. Returns the new row itself (not just its id): a
  /// duplicate is almost always made because the copy needs to end up
  /// *slightly* different from the original (a second thermos in a
  /// different color, a spare with different wear) — an exact copy has
  /// quantity for that instead — so callers open it straight into editing.
  Future<Item> duplicateItem(Item item, {String copyWord = 'копия'}) async {
    final siblings = await select(items).get();
    final newName = nextCopyName(item.name, siblings.map((s) => s.name), copyWord);

    final id = await into(items).insert(
      ItemsCompanion.insert(
        name: newName,
        weightGrams: item.weightGrams,
        categoryId: Value(item.categoryId),
        condition: item.condition,
        packType: Value(item.packType),
        quantity: Value(item.quantity),
        worn: Value(item.worn),
        description: Value(item.description),
        productLink: Value(item.productLink),
        consumable: Value(item.consumable),
      ),
    );
    return (select(items)..where((i) => i.id.equals(id))).getSingle();
  }

  /// Deletes an item from the closet entirely, unpacking it from every trip
  /// it was part of first (there's no cascade at the schema level).
  Future<void> deleteItem(int id) async {
    await (delete(tripItems)..where((t) => t.itemId.equals(id))).go();
    await (delete(items)..where((i) => i.id.equals(id))).go();
  }

  /// Deletes several items at once, taking them off every trip first.
  Future<void> deleteItems(List<int> ids) {
    return transaction(() async {
      await (delete(tripItems)..where((t) => t.itemId.isIn(ids))).go();
      await (delete(items)..where((i) => i.id.isIn(ids))).go();
    });
  }

  /// Moves items into [categoryId]. With null they become uncategorized and
  /// keep counting in the section they were in.
  Future<void> moveItemsToCategory(List<int> ids, int? categoryId) {
    return transaction(() async {
      final packTypes = {for (final c in await select(categories).get()) c.id: c.packType};
      for (final item in await (select(items)..where((i) => i.id.isIn(ids))).get()) {
        if (item.categoryId == categoryId) continue;
        await (update(items)..where((i) => i.id.equals(item.id))).write(
          ItemsCompanion(
            categoryId: Value(categoryId),
            packType: Value(
              categoryId != null ? null : packTypes[item.categoryId] ?? item.packType ?? PackType.gear,
            ),
          ),
        );
      }
    });
  }

  Future<void> updateCategory({
    required int id,
    String? name,
    Value<StarterCategory?> starterKey = const Value.absent(),
    Value<String?> translatedName = const Value.absent(),
    Value<String?> translatedNameLanguage = const Value.absent(),
    required int? parentId,
    required PackType packType,
    String? icon,
    String? color,
  }) {
    return (update(categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: name == null ? const Value.absent() : Value(name),
        starterKey: starterKey.present || name == null ? starterKey : const Value(null),
        translatedName: translatedName.present || name == null ? translatedName : const Value(null),
        translatedNameLanguage: translatedNameLanguage.present || name == null ? translatedNameLanguage : const Value(null),
        parentId: Value(parentId),
        packType: Value(packType),
        icon: Value(icon),
        color: Value(color),
      ),
    );
  }

  Future<int> countCategoryItems(int id) {
    final count = items.id.count();
    final query = selectOnly(items)
      ..addColumns([count])
      ..where(items.categoryId.equals(id));
    return query.map((row) => row.read(count)!).getSingle();
  }

  /// Leaves subtrees intact. Recategorizing items or deleting their trip
  /// links must succeed together with deleting the category.
  Future<bool> deleteCategory(int id, {bool withItems = false}) {
    return transaction(() async {
      final children =
          await (select(categories)..where((c) => c.parentId.equals(id))..limit(1)).get();
      if (children.isNotEmpty) return false;
      final category = await (select(categories)..where((c) => c.id.equals(id))).getSingleOrNull();
      if (category == null) return false;

      if (withItems) {
        final query = selectOnly(items)
          ..addColumns([items.id])
          ..where(items.categoryId.equals(id));
        final ids = await query.map((row) => row.read(items.id)!).get();
        if (ids.isNotEmpty) await deleteItems(ids);
      } else {
        await (update(items)..where((i) => i.categoryId.equals(id))).write(
          ItemsCompanion(categoryId: const Value(null), packType: Value(category.packType)),
        );
      }
      await (delete(categories)..where((c) => c.id.equals(id))).go();
      return true;
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'backpack.sqlite'));
    return NativeDatabase.createInBackground(
      file,
      setup: (db) {
        db.execute('PRAGMA journal_mode = WAL;');
        db.execute('PRAGMA synchronous = NORMAL;');
        db.execute('PRAGMA busy_timeout = 5000;');
      },
    );
  });
}
