import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/honey_year_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der zugekaufte Honig: Zeilen, Eimer und die Lieferung dahinter.
///
/// Drei Dinge sind hier zu beweisen:
///
/// * Die Zeilen rechnen mit dem, was auf der Waage stand, und ein fehlender
///   Preis bleibt ein fehlender Preis – nicht 0 €.
/// * Eine Lieferung legt Eimer an, ersetzt aber keine. Ein Eimer trägt
///   Verlauf, Abfüllungen und einen Code auf dem Deckel.
/// * Wird der Beleg gelöscht, bleibt der Honig im Keller. Und die Auswertung
///   trennt den Zukauf mit Beleg vom Zukauf ohne.
PurchaseModel _einkauf({
  String id = 'ek-1',
  double brutto = 119,
  double? satz = 19,
}) =>
    PurchaseModel(
      id: id,
      supplier: 'Imkerei Degen',
      invoiceNumber: 'D-2026-14',
      date: DateTime(2026, 7, 20),
      totalGross: brutto,
      vatRate: satz,
      createdAt: DateTime(2026, 7, 20),
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Die Zeilen der Lieferung', () {
    test('die Menge ist Anzahl mal Einwaage', () {
      const zeile = HoneyPurchaseLine(
        variety: HoneyVarieties.summer,
        count: 4,
        filledKg: 24.8,
      );

      expect(zeile.kg, closeTo(99.2, 0.005));
    });

    test('der Preis ist Anzahl mal Preis je Eimer', () {
      const zeile = HoneyPurchaseLine(
        variety: HoneyVarieties.summer,
        count: 4,
        filledKg: 24.8,
        pricePerBucket: 34,
      );

      expect(zeile.total, closeTo(136, 0.005));
    });

    test('ohne Preis ist die Zeilensumme null, nicht 0', () {
      const zeile = HoneyPurchaseLine(
        variety: HoneyVarieties.summer,
        count: 4,
        filledKg: 24.8,
      );

      expect(zeile.total, isNull,
          reason: 'null heißt „kein Preis angegeben" – eine 0 würde im Jahr '
              'als bezahlt zählen');
    });

    test('ist an keiner Zeile ein Preis, ist die Summe null', () {
      final summe = HoneyPurchaseLine.sum(const [
        HoneyPurchaseLine(
            variety: HoneyVarieties.summer, count: 2, filledKg: 25),
        HoneyPurchaseLine(
            variety: HoneyVarieties.rape, count: 1, filledKg: 20),
      ]);

      expect(summe, isNull);
    });

    test('ohne Zeilen ist die Summe null', () {
      expect(HoneyPurchaseLine.sum(const []), isNull);
    });

    test('die Summe zählt nur die Zeilen mit Preis', () {
      // 2 × 30 € = 60 €. Die zweite Zeile hat keinen Preis und darf weder
      // als 0 mitzählen noch die Summe unbrauchbar machen.
      final summe = HoneyPurchaseLine.sum(const [
        HoneyPurchaseLine(
            variety: HoneyVarieties.summer,
            count: 2,
            filledKg: 25,
            pricePerBucket: 30),
        HoneyPurchaseLine(variety: HoneyVarieties.rape, count: 3, filledKg: 20),
      ]);

      expect(summe, closeTo(60, 0.005),
          reason: 'nur die Zeile mit Preis – die andere steht im Kilo, '
              'nicht im Geld');
    });
  });

  group('Eimer aus der Lieferung', () {
    final datenbank = DatabaseService();

    Future<Database> frischeDb() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 10));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      return db;
    }

    test('eine Zeile mit drei Eimern legt drei an, mit drei Codes', () async {
      await frischeDb();
      final honig = HoneyService();

      final eimer = await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.summer, count: 3, filledKg: 24.8),
        ],
      );

      expect(eimer, hasLength(3));
      expect(eimer.map((e) => e.code).toSet(), hasLength(3),
          reason: 'jeder Eimer trägt seinen eigenen Code auf dem Deckel');
      expect(eimer.every((e) => e.filledKg == 24.8), isTrue);
    });

    test('jeder Eimer trägt Lieferung, Herkunft, Lieferant und Ort', () async {
      await frischeDb();
      final honig = HoneyService();

      await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        beekeeper: 'Imkerei Degen',
        location: 'Keller',
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.summer,
              count: 2,
              filledKg: 25,
              pricePerBucket: 34),
        ],
      );

      final gespeichert =
          await datenbank.getHoneyBucketsForPurchase('ek-1');
      expect(gespeichert, hasLength(2));
      for (final e in gespeichert) {
        expect(e.purchaseId, 'ek-1');
        expect(e.origin, HoneyOrigins.bought);
        expect(e.beekeeper, 'Imkerei Degen');
        expect(e.harvestDate, DateTime(2026, 7, 20),
            reason: 'bei gekauftem Honig ist das Datum das Kaufdatum');
        expect(e.location, 'Keller');
        expect(e.priceTotal, closeTo(34, 0.005),
            reason: 'der Preis je Eimer – nicht die Summe der Zeile (68)');
      }
    });

    test('eine leere Zeile legt nichts an', () async {
      await frischeDb();
      final honig = HoneyService();

      final eimer = await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.summer, count: 0, filledKg: 25),
          HoneyPurchaseLine(
              variety: HoneyVarieties.rape, count: 2, filledKg: 0),
        ],
      );

      expect(eimer, isEmpty);
      expect(await datenbank.getHoneyBucketsForPurchase('ek-1'), isEmpty);
    });

    test('ohne Preis an der Zeile ist der Preis am Eimer null', () async {
      await frischeDb();
      final honig = HoneyService();

      final eimer = await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.summer, count: 1, filledKg: 25),
        ],
      );

      expect(eimer.single.priceTotal, isNull);
    });

    test('zweimal anlegen legt weitere Eimer an, nicht dieselben', () async {
      await frischeDb();
      final honig = HoneyService();
      const zeilen = [
        HoneyPurchaseLine(
            variety: HoneyVarieties.summer, count: 2, filledKg: 25),
      ];

      await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: zeilen,
      );
      await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: zeilen,
      );

      final gespeichert =
          await datenbank.getHoneyBucketsForPurchase('ek-1');
      expect(gespeichert, hasLength(4),
          reason: 'an einem Eimer hängen Verlauf, Abfüllungen und ein '
              'aufgemalter Code – ein zweiter Lauf darf keinen davon '
              'ersetzen, also legt er dazu');
      expect(gespeichert.map((e) => e.id).toSet(), hasLength(4));
      expect(gespeichert.map((e) => e.code).toSet(), hasLength(4));
    });

    test('getHoneyBucketsForPurchase liefert nur diese Lieferung, aufsteigend',
        () async {
      await frischeDb();
      final honig = HoneyService();

      await honig.createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.summer, count: 2, filledKg: 25),
        ],
      );
      await honig.createPurchasedBuckets(
        purchaseId: 'ek-2',
        date: DateTime(2026, 8, 2),
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.rape, count: 1, filledKg: 20),
        ],
      );

      final eigene = await datenbank.getHoneyBucketsForPurchase('ek-1');
      expect(eigene.map((e) => e.purchaseId).toSet(), {'ek-1'});
      expect(await datenbank.getHoneyBucketsForPurchase('gibtesnicht'),
          isEmpty);
    });

    test('die Eimer stehen nach Nummer, nicht nach Eintragsreihenfolge',
        () async {
      final db = await frischeDb();
      // Von Hand eingetragen, der höhere Code zuerst: käme die Liste in
      // der Reihenfolge der Zeilen, stünde 7 vor 3 – und die Codes auf den
      // Deckeln wären eine andere Reihenfolge als die auf dem Schirm.
      for (final n in [7, 3]) {
        await db.insert('honey_buckets', {
          'id': 'b$n',
          'code': 'SO-26-$n',
          'number': n,
          'variety': HoneyVarieties.summer,
          'harvest_date': DateTime(2026, 7, 20).toIso8601String(),
          'filled_kg': 25.0,
          'state': HoneyStates.extracted,
          'purchase_id': 'ek-9',
          'created_at': DateTime(2026, 7, 20).toIso8601String(),
        });
      }

      final eimer = await datenbank.getHoneyBucketsForPurchase('ek-9');
      expect(eimer.map((e) => e.number), [3, 7]);
    });
  });

  group('Der Beleg geht, der Honig bleibt', () {
    final datenbank = DatabaseService();

    test('ein gelöschter Einkauf lässt seine Eimer stehen', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 10));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });

      await datenbank.insertPurchase(_einkauf());
      await HoneyService().createPurchasedBuckets(
        purchaseId: 'ek-1',
        date: DateTime(2026, 7, 20),
        lines: const [
          HoneyPurchaseLine(
              variety: HoneyVarieties.summer, count: 2, filledKg: 25),
        ],
      );

      await datenbank.deletePurchase('ek-1');

      final eimer = await datenbank.getAllHoneyBuckets();
      expect(eimer, hasLength(2),
          reason: 'der Honig im Keller verschwindet nicht mit dem Beleg');
      expect(eimer.every((e) => e.purchaseId == null), isTrue,
          reason: 'sie verlieren nur ihre Spur zur Lieferung');
      expect(await datenbank.getHoneyBucketsForPurchase('ek-1'), isEmpty);
    });
  });

  group('Migration auf v31', () {
    test('die Spur vom Eimer zur Lieferung kommt als Spalte, ohne Erfindung',
        () async {
      // Die Datenbank steht auf v30: honey_buckets ohne purchase_id.
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 30));
      addTearDown(db.close);
      await db.execute('''
        CREATE TABLE honey_buckets (
          id TEXT PRIMARY KEY,
          code TEXT UNIQUE NOT NULL,
          number INTEGER NOT NULL,
          variety TEXT NOT NULL,
          harvest_date TEXT NOT NULL,
          filled_kg REAL NOT NULL,
          state TEXT NOT NULL,
          price_total REAL,
          created_at TEXT
        )
      ''');
      await db.insert('honey_buckets', {
        'id': 'b1',
        'code': 'SO-001',
        'number': 1,
        'variety': HoneyVarieties.summer,
        'harvest_date': DateTime(2026, 7, 14).toIso8601String(),
        'filled_kg': 25.0,
        'state': HoneyStates.extracted,
        'price_total': 140.0,
      });

      await DatabaseService().upgradeForTests(db, 30);

      final spalten = {
        for (final s in await db.rawQuery('PRAGMA table_info(honey_buckets)'))
          s['name'] as String
      };
      expect(spalten, contains('purchase_id'));

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['purchase_id'], isNull,
          reason: 'die Lieferung zu einem alten Eimer ist nicht bekannt – '
              'geraten wird nicht');
      expect(reihe['price_total'], 140.0, reason: 'der Preis bleibt stehen');
    });
  });

  group('Die Auswertung trennt Zukauf mit und ohne Beleg', () {
    /// Ein gekaufter Eimer mit Preis – optional an einer Lieferung hängend.
    HoneyBucketStatus eimer({
      required String id,
      required double preis,
      String? beleg,
      double kg = 25,
    }) =>
        HoneyBucketStatus(
          bucket: HoneyBucketModel(
            id: id,
            code: 'XX-26-$id',
            number: 1,
            variety: HoneyVarieties.summer,
            origin: HoneyOrigins.bought,
            beekeeper: 'Imkerei Degen',
            harvestDate: DateTime(2026, 7, 20),
            filledKg: kg,
            priceTotal: preis,
            purchaseId: beleg,
            state: HoneyStates.readyToBottle,
            createdAt: DateTime(2026, 7, 20),
          ),
          bottledKg: 0,
          withdrawnKg: 0,
        );

    test('mit Lieferung und ohne Lieferung ergeben zusammen den Zukauf', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(id: '1', preis: 140, beleg: 'ek-1'),
          eimer(id: '2', preis: 60),
        ],
      );

      expect(jahr.purchasedTotal, closeTo(200, 0.005));
      expect(jahr.purchasedLinkedTotal, closeTo(140, 0.005));
      expect(jahr.purchasedLooseTotal, closeTo(60, 0.005));
    });

    test('ohne Zukauf sind alle drei Summen null', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          HoneyBucketStatus(
            bucket: HoneyBucketModel(
              id: 'eigen',
              code: 'SO-26-eigen',
              number: 2,
              variety: HoneyVarieties.summer,
              harvestDate: DateTime(2026, 7, 14),
              filledKg: 25,
              priceTotal: 999,
              state: HoneyStates.extracted,
              createdAt: DateTime(2026, 7, 14),
            ),
            bottledKg: 0,
            withdrawnKg: 0,
          ),
        ],
      );

      expect(jahr.purchasedTotal, 0);
      expect(jahr.purchasedLinkedTotal, 0);
      expect(jahr.purchasedLooseTotal, 0);
    });

    test('nur Eimer mit Lieferung lassen den losen Zukauf bei null', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(id: '1', preis: 140, beleg: 'ek-1'),
          eimer(id: '2', preis: 70, beleg: 'ek-1'),
        ],
      );

      expect(jahr.purchasedLinkedTotal, closeTo(210, 0.005));
      expect(jahr.purchasedLooseTotal, closeTo(0, 0.005));
    });
  });
}
