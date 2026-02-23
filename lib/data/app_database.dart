import 'package:drift/drift.dart';
import 'open_connection.dart';

part 'app_database.g.dart';

class AssetTypes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

class Assets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get date => text()();
  IntColumn get typeId => integer().nullable().references(AssetTypes, #id)();
  TextColumn get name => text().nullable()();
  RealColumn get amount => real().withDefault(const Constant(0))();
  TextColumn get currency => text().nullable()();
  TextColumn get createdAt =>
      text().clientDefault(() => DateTime.now().toIso8601String())();
}

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  TextColumn get updatedAt =>
      text().clientDefault(() => DateTime.now().toIso8601String())();

  @override
  Set<Column> get primaryKey => {key};
}

class ExchangeRates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get baseCurrency => text()();
  TextColumn get quoteCurrency => text()();
  RealColumn get rate => real()();
  TextColumn get source => text().withDefault(const Constant('manual'))();
  TextColumn get updatedAt =>
      text().clientDefault(() => DateTime.now().toIso8601String())();

  @override
  List<String> get customConstraints =>
      ['UNIQUE(base_currency, quote_currency)'];
}

@DriftDatabase(tables: [AssetTypes, Assets, Settings, ExchangeRates])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (migrator) async {
          await migrator.createAll();
        },
        beforeOpen: (details) async {
          await _seedDefaults();
        },
        onUpgrade: (migrator, from, to) async {
          // Future migrations go here.
        },
      );

  Future<void> _seedDefaults() async {
    await batch((batch) {
      batch.insert(
        settings,
        SettingsCompanion.insert(
          key: 'app.language',
          value: 'en-US',
        ),
        mode: InsertMode.insertOrIgnore,
      );
      batch.insert(
        settings,
        SettingsCompanion.insert(
          key: 'app.display_currency',
          value: 'USD',
        ),
        mode: InsertMode.insertOrIgnore,
      );
      batch.insert(
        settings,
        SettingsCompanion.insert(
          key: 'fx.cache_ttl_days',
          value: '90',
        ),
        mode: InsertMode.insertOrIgnore,
      );

      batch.insert(
        assetTypes,
        AssetTypesCompanion.insert(name: '美股'),
        mode: InsertMode.insertOrIgnore,
      );
      batch.insert(
        assetTypes,
        AssetTypesCompanion.insert(name: '中国股票'),
        mode: InsertMode.insertOrIgnore,
      );
      batch.insert(
        assetTypes,
        AssetTypesCompanion.insert(name: '现金人民币'),
        mode: InsertMode.insertOrIgnore,
      );
    });

    final cashType = await (select(assetTypes)
          ..where((tbl) => tbl.name.equals('现金人民币')))
        .getSingleOrNull();
    if (cashType != null) {
      final existing = await (select(assets)..limit(1)).get();
      if (existing.isEmpty) {
        await into(assets).insert(AssetsCompanion.insert(
          date: DateTime.now().toIso8601String().split('T').first,
          typeId: Value(cashType.id),
          name: const Value('现金人民币'),
          amount: const Value(10000.0),
          currency: const Value('CNY'),
          createdAt: Value(DateTime.now().toIso8601String()),
        ));
      }
    }
  }

  Future<List<AssetWithType>> getAssetsWithType() async {
    final query = select(assets).join([
      leftOuterJoin(assetTypes, assetTypes.id.equalsExp(assets.typeId)),
    ])
      ..orderBy([
        OrderingTerm.desc(assets.date),
        OrderingTerm.desc(assets.id),
      ]);

    final rows = await query.get();
    return rows
        .map((row) => AssetWithType(
              asset: row.readTable(assets),
              type: row.readTableOrNull(assetTypes),
            ))
        .toList();
  }

  Stream<List<AssetWithType>> watchAssetsWithType() {
    final query = select(assets).join([
      leftOuterJoin(assetTypes, assetTypes.id.equalsExp(assets.typeId)),
    ])
      ..orderBy([
        OrderingTerm.desc(assets.date),
        OrderingTerm.desc(assets.id),
      ]);

    return query.watch().map(
          (rows) => rows
              .map((row) => AssetWithType(
                    asset: row.readTable(assets),
                    type: row.readTableOrNull(assetTypes),
                  ))
              .toList(),
        );
  }

  Stream<List<Asset>> watchAssets() {
    return (select(assets)
          ..orderBy([
            (t) => OrderingTerm.desc(t.date),
            (t) => OrderingTerm.desc(t.id),
          ]))
        .watch();
  }

  Future<List<AssetWithType>> getLatestAssetsWithType() async {
    final latestDateQuery = select(assets)
      ..orderBy([(t) => OrderingTerm.desc(t.date)])
      ..limit(1);
    final latestRow = await latestDateQuery.getSingleOrNull();
    if (latestRow == null) return [];

    final query = select(assets).join([
      leftOuterJoin(assetTypes, assetTypes.id.equalsExp(assets.typeId)),
    ])
      ..where(assets.date.equals(latestRow.date))
      ..orderBy([OrderingTerm.asc(assets.id)]);

    final rows = await query.get();
    return rows
        .map((row) => AssetWithType(
              asset: row.readTable(assets),
              type: row.readTableOrNull(assetTypes),
            ))
        .toList();
  }

  Future<double> getTotalAssetAmount() async {
    final query = selectOnly(assets)..addColumns([assets.amount.sum()]);
    final row = await query.getSingle();
    return row.read(assets.amount.sum()) ?? 0;
  }

  Future<List<AssetType>> getAssetTypes() async {
    return (select(assetTypes)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Stream<List<ExchangeRate>> watchExchangeRates() {
    return (select(exchangeRates)..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();
  }

  Future<int> addAssetType(String name) async {
    return into(assetTypes).insert(
      AssetTypesCompanion.insert(name: name),
      mode: InsertMode.insertOrIgnore,
    );
  }

  Future<int> updateAssetType(int id, String name) async {
    return (update(assetTypes)..where((t) => t.id.equals(id))).write(
      AssetTypesCompanion(name: Value(name)),
    );
  }

  Future<int> deleteAssetType(int id) async {
    final countQuery = selectOnly(assets)
      ..addColumns([assets.id.count()])
      ..where(assets.typeId.equals(id));
    final row = await countQuery.getSingle();
    final count = row.read(assets.id.count()) ?? 0;
    if (count > 0) {
      throw StateError('Type is in use by $count assets.');
    }
    return (delete(assetTypes)..where((t) => t.id.equals(id))).go();
  }

  Future<int> addAsset({
    required String date,
    required int? typeId,
    required String name,
    required double amount,
    required String currency,
  }) async {
    return into(assets).insert(
      AssetsCompanion.insert(
        date: date,
        typeId: typeId == null ? const Value.absent() : Value(typeId),
        name: Value(name),
        amount: Value(amount),
        currency: Value(currency),
        createdAt: Value(DateTime.now().toIso8601String()),
      ),
    );
  }

  Future<int> updateAsset({
    required int id,
    required String date,
    required int? typeId,
    required String name,
    required double amount,
    required String currency,
  }) async {
    return (update(assets)..where((t) => t.id.equals(id))).write(
      AssetsCompanion(
        date: Value(date),
        typeId: typeId == null ? const Value.absent() : Value(typeId),
        name: Value(name),
        amount: Value(amount),
        currency: Value(currency),
      ),
    );
  }

  Future<int> deleteAsset(int id) async {
    return (delete(assets)..where((t) => t.id.equals(id))).go();
  }

  Future<Map<String, String>> getSettingsMap() async {
    final rows = await select(settings).get();
    return {for (final row in rows) row.key: row.value};
  }

  Stream<Map<String, String>> watchSettingsMap() {
    return select(settings).watch().map((rows) {
      return {for (final row in rows) row.key: row.value};
    });
  }

  Future<int> setSetting(String key, String value) async {
    return into(settings).insert(
      SettingsCompanion.insert(
        key: key,
        value: value,
      ),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<List<ExchangeRate>> getExchangeRates() async {
    return (select(exchangeRates)
          ..orderBy([
            (t) => OrderingTerm.asc(t.baseCurrency),
            (t) => OrderingTerm.asc(t.quoteCurrency),
          ]))
        .get();
  }

  Future<int> upsertExchangeRate({
    required String base,
    required String quote,
    required double rate,
  }) async {
    return into(exchangeRates).insert(
      ExchangeRatesCompanion.insert(
        baseCurrency: base,
        quoteCurrency: quote,
        rate: rate,
        source: const Value('manual'),
      ),
      mode: InsertMode.insertOrReplace,
    );
  }
}

class AssetWithType {
  AssetWithType({required this.asset, required this.type});

  final Asset asset;
  final AssetType? type;
}
