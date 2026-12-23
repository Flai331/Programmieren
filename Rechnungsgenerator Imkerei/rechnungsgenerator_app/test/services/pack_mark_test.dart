import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/season_service.dart';

/// Die Haken an der Packliste – gegen die echte Datenbank.
///
/// Was im Auto liegt, lässt sich aus nichts ableiten: Es steht in keiner
/// Maßnahme und in keinem Lagerbestand. Darum wird es gespeichert, und darum
/// muss dreierlei stimmen, was man sonst erst im Frühjahr am Stand merkt:
///
/// * Der Haken gilt für **einen** Durchgang. Was im letzten Frühjahr im Auto
///   lag, liegt im nächsten nicht mehr drin.
/// * Gang und einzelne Arbeit haben **getrennte** Listen. Wer nur den
///   Wabentausch angeht, packt nicht den ganzen Gang.
/// * Derselbe Posten bekommt denselben Schlüssel wie in der Packliste —
///   sonst läge der Haken unter einem Schlüssel, den die Liste nicht
///   wiederfindet.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final dienst = SeasonService();

  Future<void> frischeDb() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 40));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
  }

  PackMark haken(
    String id, {
    String scopeId = 'fruehjahr',
    String itemKey = 'mittelwaende|Stk',
    int jahr = 2026,
  }) =>
      PackMark(
        id: id,
        scopeId: scopeId,
        itemKey: itemKey,
        seasonYear: jahr,
        doneAt: DateTime(2026, 3, 20, 18),
      );

  group('Der Schlüssel eines Postens', () {
    test('ist Name und Einheit, über dieselbe Namensregel wie das Lager', () {
      expect(PackMark.keyFor('Mittelwände', 'Stk'),
          '${StockItemModel.normalizeName('Mittelwände')}|Stk');
    });

    test('fasst verschiedene Schreibweisen desselben Namens zusammen', () {
      expect(PackMark.keyFor('  MITTELWÄNDE ', 'Stk'),
          PackMark.keyFor('Mittelwände', 'Stk'));
    });

    test('trennt nach Einheit', () {
      expect(PackMark.keyFor('Futter', 'kg'),
          isNot(PackMark.keyFor('Futter', 'l')),
          reason: 'zwei Zeilen „Futter“ in kg und in l sind nicht derselbe '
              'Posten – sonst stünde dort eine Menge, die es nicht gibt');
    });

    test('behandelt Werkzeug ohne Einheit wie Einheit leer', () {
      expect(PackMark.keyFor('Stockmeißel', null),
          PackMark.keyFor('Stockmeißel', ''));
    });

    test('ist derselbe, den die Packliste benutzt', () {
      const posten = PackListEntry(
        item: PackItem('Mittelwände', perHive: 2, unit: 'Stk'),
        quantity: 12,
      );
      expect(posten.key, PackMark.keyFor('Mittelwände', 'Stk'));
    });
  });

  group('Haken schreiben und lesen', () {
    test('ein Haken kommt mit allen Feldern zurück', () async {
      await frischeDb();
      await datenbank.markPack(haken('h1'));

      final gelesen = await datenbank.getPackMarks();

      expect(gelesen, hasLength(1));
      final h = gelesen.single;
      expect(h.id, 'h1');
      expect(h.scopeId, 'fruehjahr');
      expect(h.itemKey, 'mittelwaende|Stk');
      expect(h.seasonYear, 2026);
      expect(h.doneAt, DateTime(2026, 3, 20, 18));
    });

    test('zweimal abhaken gibt keinen zweiten Haken', () async {
      await frischeDb();
      await datenbank.markPack(haken('h1'));
      await datenbank.markPack(haken('h2'));

      expect(await datenbank.getPackMarks(), hasLength(1),
          reason: 'Gang, Posten und Saison zusammen sind eindeutig');
    });

    test('unmarkPack nimmt nur diesen Posten in diesem Jahr weg', () async {
      await frischeDb();
      await datenbank.markPack(haken('h-2026'));
      await datenbank.markPack(haken('h-2027', jahr: 2027));
      await datenbank.markPack(haken('h-anderer', itemKey: 'soda|kg'));
      await datenbank
          .markPack(haken('h-arbeit', scopeId: 'wabentausch'));

      await datenbank.unmarkPack('fruehjahr', 'mittelwaende|Stk', 2026);

      final uebrig = (await datenbank.getPackMarks()).map((h) => h.id);
      expect(uebrig, unorderedEquals(['h-2027', 'h-anderer', 'h-arbeit']));
    });
  });

  group('packedKeys', () {
    test('gibt nur die Haken dieses Gangs in diesem Durchgang', () async {
      await frischeDb();
      await datenbank.markPack(haken('h1'));
      await datenbank.markPack(haken('h2', itemKey: 'soda|kg'));
      // Eigene Posten für Vorjahr und Arbeit: Stünde dort derselbe, sähe
      // man einem fehlenden Filter nichts an — das Ergebnis wäre gleich.
      await datenbank
          .markPack(haken('h-vorjahr', itemKey: 'vorjahr|kg', jahr: 2025));
      await datenbank.markPack(haken('h-arbeit',
          scopeId: 'wabentausch', itemKey: 'arbeit|kg'));

      final schluessel =
          await dienst.packedKeys(scopeId: 'fruehjahr', seasonYear: 2026);

      expect(schluessel, {'mittelwaende|Stk', 'soda|kg'},
          reason: 'das Vorjahr und die einzelne Arbeit haben eigene Listen');
    });

    test('ist leer, wenn nichts abgehakt ist', () async {
      await frischeDb();
      expect(await dienst.packedKeys(scopeId: 'fruehjahr', seasonYear: 2026),
          isEmpty);
    });
  });

  group('togglePack', () {
    test('setzt den Haken und meldet ihn als gesetzt', () async {
      await frischeDb();

      final jetzt = await dienst.togglePack(
        scopeId: 'fruehjahr',
        itemKey: 'soda|kg',
        seasonYear: 2026,
        isPacked: false,
        now: DateTime(2026, 3, 21, 7),
      );

      expect(jetzt, isTrue);
      final gelesen = await datenbank.getPackMarks();
      expect(gelesen.single.itemKey, 'soda|kg');
      expect(gelesen.single.doneAt, DateTime(2026, 3, 21, 7));
    });

    test('nimmt einen gesetzten Haken wieder weg', () async {
      await frischeDb();
      await datenbank.markPack(haken('h1', itemKey: 'soda|kg'));

      final jetzt = await dienst.togglePack(
        scopeId: 'fruehjahr',
        itemKey: 'soda|kg',
        seasonYear: 2026,
        isPacked: true,
      );

      expect(jetzt, isFalse);
      expect(await datenbank.getPackMarks(), isEmpty);
    });

    test('der Haken des nächsten Durchgangs ist ein eigener', () async {
      await frischeDb();
      await dienst.togglePack(
        scopeId: 'fruehjahr',
        itemKey: 'soda|kg',
        seasonYear: 2026,
        isPacked: false,
      );
      await dienst.togglePack(
        scopeId: 'fruehjahr',
        itemKey: 'soda|kg',
        seasonYear: 2027,
        isPacked: false,
      );

      expect(await datenbank.getPackMarks(), hasLength(2));
      expect(await dienst.packedKeys(scopeId: 'fruehjahr', seasonYear: 2026),
          {'soda|kg'});
      expect(await dienst.packedKeys(scopeId: 'fruehjahr', seasonYear: 2027),
          {'soda|kg'});
    });
  });

  group('Der Schritt auf v40', () {
    test('legt die Haken und das Material an einer v39-Datenbank an',
        () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 39));
      addTearDown(db.close);

      await datenbank.upgradeForTests(db, 39);

      final tabellen = (await db.query('sqlite_master',
              columns: ['name'], where: "type = 'table'"))
          .map((z) => z['name'])
          .toList();
      expect(tabellen, contains('pack_marks'));
      expect(tabellen, contains('bundle_chore_items'));

      // Und sie sind benutzbar – eine Tabelle ohne die richtigen Spalten
      // fiele erst am Gerät auf.
      await db.insert('pack_marks', {
        'id': 'h1',
        'scope_id': 'fruehjahr',
        'item_key': 'soda|kg',
        'season_year': 2026,
        'done_at': DateTime(2026, 3, 1).toIso8601String(),
      });
      await db.insert('bundle_chore_items', {
        'id': 'p1',
        'chore_id': 'b1',
        'name': 'Soda',
        'quantity': 2.0,
        'unit': 'kg',
        'position': 0,
      });
      expect(await db.query('pack_marks'), hasLength(1));
      expect(await db.query('bundle_chore_items'), hasLength(1));
    });
  });

  group('Alles löschen', () {
    test('räumt die Haken mit ab', () async {
      await frischeDb();
      await datenbank.markPack(haken('h1'));

      await datenbank.clearAllData();

      expect(await datenbank.getPackMarks(), isEmpty,
          reason: 'die Haken lagen für Völker und Arbeiten, die es nicht '
              'mehr gibt');
    });
  });
}
