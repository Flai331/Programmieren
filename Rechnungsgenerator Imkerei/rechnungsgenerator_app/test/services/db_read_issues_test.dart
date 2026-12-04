import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/utils/db_read_issues.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Lesefehler werden nicht mehr still zur leeren Liste.
///
/// Zwei Dinge sollen gelten, und beide sind am Gerät zu merken:
///
/// 1. **Eine unleserliche Zeile nimmt nicht alle mit.** Fehlt einem Eimer
///    das Anlagedatum, soll ein Eimer fehlen und nicht das ganze Lager.
/// 2. **Es steht irgendwo.** „Leer" und „nicht gelesen" sahen vorher gleich
///    aus; jetzt gibt es einen Vermerk, an dem der Streifen auf dem
///    Start-Bildschirm hängt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  setUp(DbReadIssues.clear);
  tearDown(DbReadIssues.clear);

  /// Eine Datenbank im Speicher, mit dem ganzen Schema.
  Future<Database> frisch() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  /// Ein Eimer, von Hand eingefügt — damit auch eine Zeile entstehen kann,
  /// die das Modell gar nicht bauen könnte.
  Future<void> eimerZeile(Database db,
      {required String id,
      required int nummer,
      String? angelegt = '2026-07-20T18:00:00.000'}) async {
    await db.insert('honey_buckets', {
      'id': id,
      'code': 'SO-26-${nummer.toString().padLeft(3, '0')}',
      'number': nummer,
      'variety': HoneyVarieties.summer,
      'harvest_date': '2026-07-20T00:00:00.000',
      'filled_kg': 25.0,
      'state': HoneyStates.extracted,
      'created_at': angelegt,
    });
  }

  group('eine kaputte Zeile nimmt die anderen nicht mit', () {
    test('zwei heile Eimer kommen durch, der kaputte fehlt', () async {
      final db = await frisch();
      await eimerZeile(db, id: 'e1', nummer: 1);
      // Ohne Anlagedatum wirft `HoneyBucketModel.fromMap`. Das ist keine
      // erfundene Lage: Zeilen aus einer alten Fassung und aus einem
      // Import haben die Spalte nicht gefüllt.
      await eimerZeile(db, id: 'kaputt', nummer: 2, angelegt: null);
      await eimerZeile(db, id: 'e3', nummer: 3);

      final eimer = await datenbank.getAllHoneyBuckets();

      expect(eimer.map((e) => e.id), ['e3', 'e1'],
          reason: 'vorher war bei einer kaputten Zeile das ganze Lager '
              'leer — jetzt fehlt nur der eine Eimer');
    });

    test('die kaputte Zeile ist vermerkt, mit ihrer Kennung', () async {
      final db = await frisch();
      await eimerZeile(db, id: 'kaputt', nummer: 2, angelegt: null);

      await datenbank.getAllHoneyBuckets();

      expect(DbReadIssues.all, hasLength(1));
      final v = DbReadIssues.all.single;
      expect(v.rowId, 'kaputt',
          reason: 'ohne die Kennung ist die Zeile nicht zu finden');
      expect(v.table, 'honey_buckets');
      expect(v.operation, 'getAllHoneyBuckets');
      expect(v.isSingleRow, isTrue,
          reason: 'es war eine Zeile und nicht die ganze Abfrage');
    });

    test('ist alles heil, wird nichts vermerkt', () async {
      final db = await frisch();
      await eimerZeile(db, id: 'e1', nummer: 1);

      final eimer = await datenbank.getAllHoneyBuckets();

      expect(eimer, hasLength(1));
      expect(DbReadIssues.all, isEmpty,
          reason: 'ein Streifen ohne Anlass ist ein falscher Alarm');
      expect(DbReadIssues.count.value, 0);
    });
  });

  group('fällt die Abfrage selbst aus', () {
    test('leere Liste wie bisher, aber vermerkt — und ohne Zeilenkennung',
        () async {
      final db = await frisch();
      await eimerZeile(db, id: 'e1', nummer: 1);
      // Die Tabelle weg: so verhält sich eine Datenbank, deren Schema
      // nicht zur App passt.
      await db.execute('DROP TABLE honey_buckets');

      final eimer = await datenbank.getAllHoneyBuckets();

      expect(eimer, isEmpty, reason: 'die App stürzt darüber nicht ab');
      expect(DbReadIssues.all, hasLength(1));
      expect(DbReadIssues.all.single.rowId, isNull,
          reason: 'es lag an der Abfrage, nicht an einer Zeile');
      expect(DbReadIssues.all.single.isSingleRow, isFalse);
      expect(DbReadIssues.count.value, 1,
          reason: 'daran hängt der Streifen auf dem Start-Bildschirm');
    });

    test('eine Zuordnung meldet genauso', () async {
      final db = await frisch();
      await db.execute('DROP TABLE stock_movements');

      final bestaende = await datenbank.getStockBalances();

      expect(bestaende, isEmpty);
      expect(DbReadIssues.all.single.operation, 'getStockBalances');
    });
  });

  group('die Nummernvergabe meldet, bevor sie doppelt vergibt', () {
    test('Kundennummer: 1 kommt zurück, aber nicht stillschweigend',
        () async {
      final db = await frisch();
      await db.execute('DROP TABLE customers');

      final nummer = await datenbank.getNextCustomerNumber();

      expect(nummer, 1, reason: 'das Anlegen bricht nicht ab');
      expect(DbReadIssues.all.single.operation, 'getNextCustomerNumber',
          reason: 'zwei Kunden mit der Nummer 1 fallen erst auf der '
              'Rechnung auf — darum muss es vorher dastehen');
    });

    test('Volknummer: dasselbe', () async {
      final db = await frisch();
      await db.execute('DROP TABLE hives');

      expect(await datenbank.getNextHiveNumber(), 1);
      expect(DbReadIssues.all.single.operation, 'getNextHiveNumber');
    });

    test('höchste Eimernummer: dasselbe', () async {
      final db = await frisch();
      await db.execute('DROP TABLE honey_buckets');

      expect(await datenbank.getHighestBucketNumber(), 0);
      expect(DbReadIssues.all.single.operation, 'getHighestBucketNumber');
    });
  });

  group('die Sammelstelle', () {
    void vermerken({String operation = 'getAllHives', String? rowId}) =>
        DbReadIssues.note(
            operation: operation,
            table: 'hives',
            message: 'kaputt',
            rowId: rowId);

    test('derselbe Fehler steht einmal da, wird aber gezählt', () {
      vermerken();
      vermerken();
      vermerken();

      expect(DbReadIssues.all, hasLength(1),
          reason: 'eine Liste, die alle zwei Sekunden neu lädt, schriebe '
              'sonst dreißig gleiche Zeilen und verdeckte die eine andere');
      expect(DbReadIssues.total, 3, reason: 'wie oft, steht trotzdem da');
    });

    test('verschiedene Zeilen derselben Liste stehen einzeln da', () {
      vermerken(rowId: 'a');
      vermerken(rowId: 'b');

      expect(DbReadIssues.all, hasLength(2),
          reason: 'zwei kaputte Eimer sind zwei Sachen zum Nachsehen');
    });

    test('mehr als die Höchstzahl wird gezählt, nicht aufbewahrt', () {
      for (var i = 0; i < DbReadIssues.max + 10; i++) {
        vermerken(rowId: 'zeile-$i');
      }

      expect(DbReadIssues.all, hasLength(DbReadIssues.max));
      expect(DbReadIssues.total, DbReadIssues.max + 10,
          reason: 'sonst stünde dort „50", während es hunderte waren');
      expect(DbReadIssues.all.first.rowId, 'zeile-0',
          reason: 'der erste Fehler ist der aufschlussreichste und bleibt');
    });

    test('abhaken setzt alles zurück', () {
      vermerken();
      DbReadIssues.clear();

      expect(DbReadIssues.all, isEmpty);
      expect(DbReadIssues.total, 0);
      expect(DbReadIssues.count.value, 0);
    });

    test('der Zähler meldet sich, damit der Streifen aufgeht', () {
      var gemeldet = 0;
      void horcher() => gemeldet++;
      DbReadIssues.count.addListener(horcher);
      addTearDown(() => DbReadIssues.count.removeListener(horcher));

      vermerken(rowId: 'a');

      expect(gemeldet, 1,
          reason: 'ein Lesefehler kann auftreten, während der '
              'Start-Bildschirm längst steht');
    });

    test('die Zeile für den Fehlerbericht sagt Tabelle, Stelle und Zeile',
        () {
      vermerken(rowId: 'e1');

      expect(DbReadIssues.all.single.line,
          '[hives] getAllHives (Zeile e1): kaputt');
    });
  });
}
