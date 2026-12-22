import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/supply_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Futterbedarf und Einkaufsliste, so wie der Dienst sie zusammenträgt.
///
/// Gerechnet wird in [FeedNeed], [FeedPlan] und [SupplyForecast] – die
/// Regeln dort stehen woanders geprüft. Hier geht es um das, was nur der
/// Dienst tut: welche Völker er mitzählt, welche Maßnahme zu welchem Volk
/// gehört, welches Jahr zugrunde liegt und woher Bestand und Reparatur
/// kommen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 8, 1, 10);

  setUp(() {
    HiveTargetWeights.useDefaults();
    FeedYield.useDefaults();
  });

  tearDown(() {
    HiveTargetWeights.useDefaults();
    FeedYield.useDefaults();
  });

  /// Ein frisches Schema in einer Datenbank im Speicher.
  Future<Database> schema() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  HiveModel volk(
    String id, {
    int number = 1,
    String status = 'aktiv',
    String? standort,
  }) =>
      HiveModel(
        id: id,
        number: number,
        qrId: 'qr-$id',
        status: status,
        location: standort,
        createdAt: jetzt,
      );

  HiveActionModel massnahme(
    String id, {
    required String volkId,
    required String art,
    required DateTime tag,
    double? menge,
    String? einheit,
  }) =>
      HiveActionModel(
        id: id,
        hiveId: volkId,
        date: tag,
        type: art,
        amount: menge,
        unit: einheit,
        createdAt: tag,
      );

  StockItemModel posten(
    String id, {
    String name = '',
    String unit = 'kg',
    double? pricePerUnit,
  }) =>
      StockItemModel(
        id: id,
        name: name,
        category: StockCategories.other,
        unit: unit,
        pricePerUnit: pricePerUnit,
        createdAt: jetzt,
      );

  StockMovementModel buchung(
    String id, {
    required String itemId,
    required double quantity,
    required DateTime date,
    String reason = StockReasons.consumption,
  }) =>
      StockMovementModel(
        id: id,
        itemId: itemId,
        date: date,
        quantity: quantity,
        reason: reason,
        createdAt: date,
      );

  RepairModel schaden(
    String id, {
    required String itemId,
    required double quantity,
    DateTime? fixedAt,
  }) =>
      RepairModel(
        id: id,
        itemId: itemId,
        quantity: quantity,
        problem: 'Loch',
        reportedAt: jetzt,
        fixedAt: fixedAt,
        createdAt: jetzt,
      );

  group('Wieviele Völker stehen', () {
    test('gezählt werden nur die aktiven', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertHive(volk('b', number: 2));
      await datenbank.insertHive(volk('c', number: 3, status: 'abgegeben'));
      await datenbank.insertHive(volk('d', number: 4, status: 'eingegangen'));

      expect(await SupplyService(datenbank).activeHiveCount(), 2);
    });

    test('ohne Völker ist es null', () async {
      await schema();
      expect(await SupplyService(datenbank).activeHiveCount(), 0);
    });
  });

  group('Der Futterbedarf', () {
    test('rechnet nur über die aktiven Völker', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertHive(volk('weg', number: 2, status: 'abgegeben'));

      final last = await SupplyService(datenbank).loadFeedNeeds();

      expect(last.hiveCount, 1);
      expect(last.plan.needs, hasLength(1));
      expect(last.plan.needs.single.hive.id, 'a');
    });

    test('ordnet jede Maßnahme ihrem eigenen Volk zu', () async {
      await schema();
      HiveTargetWeights.apply('20');
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertHive(volk('b', number: 2));
      await datenbank.insertHiveAction(massnahme('w-a',
          volkId: 'a',
          art: HiveActionTypes.weighing,
          tag: DateTime(2026, 7, 1),
          menge: 15,
          einheit: 'kg'));
      await datenbank.insertHiveAction(massnahme('w-b',
          volkId: 'b',
          art: HiveActionTypes.weighing,
          tag: DateTime(2026, 7, 1),
          menge: 18,
          einheit: 'kg'));

      final last = await SupplyService(datenbank).loadFeedNeeds();
      final jeVolk = {for (final n in last.plan.needs) n.hive.id: n};

      expect(jeVolk['a']!.weighing!.id, 'w-a');
      expect(jeVolk['a']!.missingKg, 5);
      expect(jeVolk['b']!.weighing!.id, 'w-b');
      expect(jeVolk['b']!.missingKg, 2);
    });

    test('ein Volk ohne Maßnahme kommt ohne Wiegung vor', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));

      final last = await SupplyService(datenbank).loadFeedNeeds();

      expect(last.plan.needs.single.weighing, isNull);
      expect(last.plan.needs.single.missingKg, isNull);
    });
  });

  group('Die Einkaufsliste', () {
    test('ohne Verbrauch bleibt sie leer, die Völker stehen trotzdem da',
        () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('futter', name: 'Zucker'));

      final last = await SupplyService(datenbank).loadShoppingList();

      expect(last.isEmpty, isTrue);
      expect(last.years, isEmpty);
      expect(last.year, isNull);
      expect(last.hiveCount, 1);
      expect(last.plannedHives, 1);
    });

    test('ein Verkauf ist kein Verbrauch und ergibt keine Liste', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('glas', unit: 'Stk'));
      await datenbank.insertStockMovement(buchung('v1',
          itemId: 'glas',
          quantity: -100,
          date: DateTime(2026, 5, 1),
          reason: StockReasons.sale));

      final last = await SupplyService(datenbank).loadShoppingList();

      expect(last.years, isEmpty);
      expect(last.lines, isEmpty);
    });

    test('ohne Angabe liegt das jüngste Verbrauchsjahr zugrunde', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('b1',
          itemId: 'futter', quantity: -10, date: DateTime(2024, 9, 1)));
      await datenbank.insertStockMovement(buchung('b2',
          itemId: 'futter', quantity: -14, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList();

      expect(last.years, [2026, 2024]);
      expect(last.year, 2026);
      expect(last.consumption.single.consumed, 14);
    });

    test('ein genanntes Jahr wird genommen', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('b1',
          itemId: 'futter', quantity: -10, date: DateTime(2024, 9, 1)));
      await datenbank.insertStockMovement(buchung('b2',
          itemId: 'futter', quantity: -14, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList(year: 2024);

      expect(last.year, 2024);
      expect(last.consumption.single.consumed, 10);
    });

    test('ein Jahr ohne Verbrauch fällt auf das jüngste zurück', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('b1',
          itemId: 'futter', quantity: -14, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList(year: 2019);

      expect(last.year, 2026);
      expect(last.lines, hasLength(1));
    });

    test('ohne geplante Zahl gilt die heutige Völkerzahl', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertHive(volk('b', number: 2));
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('b1',
          itemId: 'futter', quantity: -20, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList();

      expect(last.hiveCount, 2);
      expect(last.plannedHives, 2);
      // 20 kg auf zwei Völker, zwei geplant: wieder 20 kg.
      expect(last.lines.single.needed, 20);
    });

    test('eine geplante Zahl rechnet hoch', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertHive(volk('b', number: 2));
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('b1',
          itemId: 'futter', quantity: -20, date: DateTime(2026, 9, 1)));

      final last =
          await SupplyService(datenbank).loadShoppingList(plannedHives: 5);

      expect(last.hiveCount, 2);
      expect(last.plannedHives, 5);
      expect(last.lines.single.needed, 50);
    });

    test('der Bestand im Lager wird abgezogen', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('zu',
          itemId: 'futter',
          quantity: 30,
          date: DateTime(2026, 8, 1),
          reason: StockReasons.purchase));
      await datenbank.insertStockMovement(buchung('ab',
          itemId: 'futter', quantity: -20, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList();
      final zeile = last.lines.single;

      // 30 zugegangen, 20 verbraucht: 10 liegen noch da.
      expect(zeile.onHand, 10);
      expect(zeile.needed, 20);
      expect(zeile.toBuy, 10);
    });

    test('was offen in Reparatur liegt, zählt nicht als Bestand', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('beute', unit: 'Stk'));
      await datenbank.insertStockMovement(buchung('zu',
          itemId: 'beute',
          quantity: 10,
          date: DateTime(2026, 3, 1),
          reason: StockReasons.purchase));
      await datenbank.insertStockMovement(buchung('ab',
          itemId: 'beute', quantity: -4, date: DateTime(2026, 9, 1)));
      await datenbank.insertRepair(schaden('r1', itemId: 'beute', quantity: 2));
      await datenbank.insertRepair(schaden('r2',
          itemId: 'beute', quantity: 3, fixedAt: DateTime(2026, 7, 1)));

      final zeile = (await SupplyService(datenbank).loadShoppingList())
          .lines
          .single;

      // 10 − 4 = 6 im Lager, davon 2 offen kaputt; der behobene zählt wieder.
      expect(zeile.onHand, 6);
      expect(zeile.inRepair, 2);
      expect(zeile.usable, 4);
    });

    test('die Reparatur eines anderen Postens bleibt draußen', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('beute', unit: 'Stk'));
      await datenbank.insertStockMovement(buchung('ab',
          itemId: 'beute', quantity: -4, date: DateTime(2026, 9, 1)));
      await datenbank
          .insertRepair(schaden('r1', itemId: 'rahmen', quantity: 9));

      expect(
          (await SupplyService(datenbank).loadShoppingList())
              .lines
              .single
              .inRepair,
          0);
    });

    test('ein Posten ohne Verbrauch kommt in der Liste nicht vor', () async {
      await schema();
      await datenbank.insertHive(volk('a', number: 1));
      await datenbank.insertStockItem(posten('futter', name: 'Zucker'));
      await datenbank.insertStockItem(posten('wachs', name: 'Wachs'));
      await datenbank.insertStockMovement(buchung('ab',
          itemId: 'futter', quantity: -20, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList();

      expect(last.lines.map((z) => z.item.id).toList(), ['futter']);
    });

    test('ohne Völker bleibt der Bedarf unbekannt statt null', () async {
      await schema();
      await datenbank.insertStockItem(posten('futter'));
      await datenbank.insertStockMovement(buchung('ab',
          itemId: 'futter', quantity: -20, date: DateTime(2026, 9, 1)));

      final last = await SupplyService(datenbank).loadShoppingList();

      expect(last.hiveCount, 0);
      expect(last.lines.single.needed, isNull);
      expect(last.lines.single.toBuy, isNull);
    });
  });
}
