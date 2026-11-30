import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Einheit eines Lagerpostens: was zählt man, was wiegt man, was misst
/// man.
///
/// Anlass war ein Bild aus der App: an „Blütenhonig" stand eine Menge mit
/// einer Einheit, die zu Honig im Eimer passt, nicht zu 24 Gläsern. Der
/// Grund lag in der Vorbelegung – sie richtete sich nur nach der
/// Warengruppe, und abgefüllte Gläser liegen in derselben Gruppe wie der
/// Eimer.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Was die App vorschlägt', () {
    test('ein Glas zählt man, ein Eimer wiegt man', () {
      expect(
        StockCategories.defaultUnitOf(StockCategories.honey, hasJarSize: true),
        'Stk',
        reason: 'abgefüllte Gläser – 24 Gläser, nicht 24 kg',
      );
      expect(
        StockCategories.defaultUnitOf(StockCategories.honey),
        'kg',
        reason: 'loser Honig im Eimer',
      );
    });

    test('Leergut, Etiketten und Verschlüsse zählt man – auch mit Größe', () {
      for (final gruppe in [
        StockCategories.jars,
        StockCategories.labels,
        StockCategories.seals,
      ]) {
        expect(StockCategories.defaultUnitOf(gruppe, hasJarSize: true), 'Stk',
            reason: '$gruppe: die Glasgröße sagt, wofür – nicht wieviel');
        expect(StockCategories.defaultUnitOf(gruppe), 'Stk');
      }
    });

    test('Futter wiegt man in Kilo, nicht in Litern', () {
      // Futtersirup und Futterteig werden in kg gehandelt (Apiinvert 2,5 /
      // 16 / 28 kg, Apifonda 1 / 2,5 / 15 kg). Der Liter kommt nur als
      // Futterwert-Vergleich vor.
      expect(StockCategories.defaultUnitOf(StockCategories.feed), 'kg');
    });

    test('Behandlungsmittel misst man in Millilitern', () {
      // Dosiert wird je Zarge in ml (Liebig-Dispenser 200 ml), auch wenn
      // der Kanister einen Liter fasst.
      expect(StockCategories.defaultUnitOf(StockCategories.treatment), 'ml');
    });

    test('Mittelwände wiegt man, Rähmchen zählt man', () {
      // Mittelwände werden nach Kilo gehandelt; wieviele Platten das sind,
      // hängt vom Rähmchenmaß ab. Deshalb eine eigene Warengruppe.
      expect(StockCategories.defaultUnitOf(StockCategories.foundation), 'kg');
      expect(StockCategories.defaultUnitOf(StockCategories.combs), 'Stk');
    });

    test('alles Übrige zählt man', () {
      for (final gruppe in [
        StockCategories.hiveParts,
        StockCategories.tools,
        StockCategories.other,
        'eine-eigene-gruppe',
      ]) {
        expect(StockCategories.defaultUnitOf(gruppe), 'Stk');
      }
    });

    test('die Mittelwände stehen in der Werkseinstellung', () {
      expect(StockCategories.defaultAll, contains(StockCategories.foundation));
      expect(StockCategories.defaultLabels[StockCategories.foundation],
          'Mittelwände');
    });

    test('„Vorschlag" ist genau das, was vorgeschlagen wird', () {
      // Daran erkennt die Maske Selbstgeschriebenes. Steht hier zu wenig,
      // bleibt beim Wechsel der Warengruppe eine falsche Einheit stehen;
      // steht hier zu viel, wird Selbstgeschriebenes überschrieben.
      expect(StockCategories.defaultUnits, {'Stk', 'kg', 'ml'});
    });
  });

  group('Was schon als Stückzahl gemeint ist', () {
    test('die gebräuchlichen Schreibweisen zählen alle', () {
      for (final einheit in ['Stk', 'Stk.', 'St', 'St.', 'Stück', 'Gläser']) {
        expect(StockCategories.isPieceUnit(einheit), isTrue, reason: einheit);
      }
    });

    test('Groß- und Kleinschreibung und Leerzeichen stören nicht', () {
      expect(StockCategories.isPieceUnit(' stk '), isTrue);
      expect(StockCategories.isPieceUnit('GLAS'), isTrue);
    });

    test('Gewicht und Volumen sind keine Stückzahl', () {
      for (final einheit in ['kg', 'g', 'l', 'ml', '', 'Eimer']) {
        expect(StockCategories.isPieceUnit(einheit), isFalse, reason: einheit);
      }
    });
  });

  group('Die Richtigstellung beim Update (v13 → v14)', () {
    final datenbank = DatabaseService();

    /// Eine Datenbank mit vier Posten, von denen genau einer falsch steht.
    Future<Database> lager() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 13));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;

      Future<void> posten(String id, String kategorie, int? groesse,
              String einheit) =>
          db.insert('stock_items', {
            'id': id,
            'name': id,
            'category': kategorie,
            'unit': einheit,
            'jar_size_g': groesse,
            'created_at': DateTime(2026, 1, 1).toIso8601String(),
          });

      // Der Fall aus dem Bild: abgefüllte Gläser mit einer Volumeneinheit.
      await posten('glas-falsch', StockCategories.honey, 500, 'l');
      // Wer „Gläser" geschrieben hat, meinte dasselbe und behält es.
      await posten('glas-eigen', StockCategories.honey, 250, 'Gläser');
      // Loser Honig wird gewogen – das ist richtig so.
      await posten('eimer', StockCategories.honey, null, 'kg');
      // Leergut liegt in einer anderen Gruppe und wird nicht angefasst.
      await posten('leergut', StockCategories.jars, 500, 'l');
      return db;
    }

    Future<Map<String, String>> einheiten(Database db) async {
      final reihen = await db.query('stock_items', columns: ['id', 'unit']);
      return {
        for (final r in reihen) r['id'] as String: r['unit'] as String,
      };
    }

    test('nur das falsch stehende Glas wird umgestellt', () async {
      final db = await lager();
      await DatabaseService.fixFilledJarUnits(db);

      final nachher = await einheiten(db);
      expect(nachher['glas-falsch'], 'Stk', reason: 'der gemeldete Fall');
      expect(nachher['glas-eigen'], 'Gläser',
          reason: 'das meinte schon eine Stückzahl – nicht anfassen');
      expect(nachher['eimer'], 'kg', reason: 'loser Honig wird gewogen');
      expect(nachher['leergut'], 'l',
          reason: 'eine andere Warengruppe geht diesen Schritt nichts an');
    });

    test('Mengen und Preise bleiben unberührt', () async {
      final db = await lager();
      await db.update('stock_items', {'price_per_unit': 6.5, 'min_quantity': 5},
          where: 'id = ?', whereArgs: ['glas-falsch']);
      await db.insert('stock_movements', {
        'id': 'bew-1',
        'item_id': 'glas-falsch',
        'date': DateTime(2026, 10, 1).toIso8601String(),
        'quantity': 24,
        'reason': StockReasons.purchase,
        'created_at': DateTime(2026, 10, 1).toIso8601String(),
      });

      await DatabaseService.fixFilledJarUnits(db);

      final posten = (await db.query('stock_items',
              where: 'id = ?', whereArgs: ['glas-falsch']))
          .single;
      expect(posten['unit'], 'Stk');
      expect(posten['price_per_unit'], 6.5);
      expect(posten['min_quantity'], 5);
      final bewegungen = await db.query('stock_movements');
      expect(bewegungen.single['quantity'], 24,
          reason: 'die 24 bedeutete auch vorher 24 Gläser');
    });

    test('zweimal ausführen tut nicht weh', () async {
      final db = await lager();
      await DatabaseService.fixFilledJarUnits(db);
      await DatabaseService.fixFilledJarUnits(db);
      expect((await einheiten(db))['glas-falsch'], 'Stk');
    });

    test('der Schritt kommt über die Migration an', () async {
      final db = await lager();
      await datenbank.upgradeForTests(db, 13);
      expect((await einheiten(db))['glas-falsch'], 'Stk');
    });

    test('eine Datenbank ohne Lager hält den Schritt aus', () async {
      // Nicht jede Datenbank, die hier ankommt, hat `stock_items` – ein
      // Schritt, der liest statt anzulegen, darf daran nicht scheitern.
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 13));
      addTearDown(() async => db.close());
      await expectLater(DatabaseService.fixFilledJarUnits(db), completes);
    });
  });
}
