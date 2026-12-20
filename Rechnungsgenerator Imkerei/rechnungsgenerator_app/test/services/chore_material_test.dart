import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/season_service.dart';

/// Das Material an den eigenen Schritten eines Gangs.
///
/// Zwei Dinge sind hier zu beweisen:
///
/// * Es steht am Schritt und wird in die Packliste **gerechnet** – nicht
///   zweimal hingeschrieben. Ein abgehakter Schritt nimmt sein Material
///   von der Liste, wie eine erledigte Arbeit ihres.
/// * Es skaliert **nicht** mit der Völkerzahl. „Zwei Kilo Soda zum
///   Beutenreinigen" hängt an der Arbeit und nicht am Bestand; eine Zahl,
///   die sich mit den Völkern ändert, hätte er nicht so getippt.
HiveModel _hive(String id) => HiveModel(
      id: id,
      qrId: 'qr-$id',
      status: 'aktiv',
      createdAt: DateTime(2026, 1, 1),
    );

/// Die Frühjahrsgruppe im April, mit den gegebenen Schritten.
SeasonBundleStatus _fruehjahr({
  required List<HiveModel> hives,
  List<BundleChore> chores = const [],
  List<BundleChoreMark> marks = const [],
}) {
  final alle = SeasonService.buildStatuses(
    hives: hives,
    actions: const [],
    reference: DateTime(2026, 4, 15),
  );
  return SeasonService.buildBundles(alle, chores: chores, marks: marks)
      .firstWhere((g) => g.bundle.id == 'fruehjahr');
}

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

  BundleChore schritt(
    String id, {
    String bundleId = 'fruehjahr',
    String title = 'Beuten reinigen',
    int position = 0,
    List<ChoreItem> items = const [],
  }) =>
      BundleChore(
        id: id,
        bundleId: bundleId,
        title: title,
        position: position,
        createdAt: DateTime(2026, 2, 1, 9),
        items: items,
      );

  ChoreItem posten(
    String id, {
    String choreId = 'b1',
    String name = 'Soda',
    double? menge = 2,
    String einheit = 'kg',
    int position = 0,
  }) =>
      ChoreItem(
        id: id,
        choreId: choreId,
        name: name,
        quantity: menge,
        unit: einheit,
        position: position,
      );

  group('Material schreiben und lesen', () {
    test('kommt am Schritt zurück, in seiner Reihenfolge', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.setChoreItems('b1', [
        posten('p2', name: 'Bürste', menge: null, einheit: '', position: 1),
        posten('p1', name: 'Soda', menge: 2, einheit: 'kg', position: 0),
      ]);

      final schritte = await datenbank.getBundleChores(bundleId: 'fruehjahr');

      expect(schritte, hasLength(1));
      final material = schritte.single.items;
      expect(material.map((p) => p.name), ['Soda', 'Bürste'],
          reason: 'die Reihenfolge ist die, in der er sie eingetragen hat');
      expect(material.first.quantity, 2);
      expect(material.first.unit, 'kg');
      expect(material.last.quantity, isNull,
          reason: 'ohne Menge ist es Werkzeug');
    });

    test('zweimal speichern verdoppelt nichts', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.setChoreItems('b1', [posten('p1')]);
      await datenbank.setChoreItems('b1', [posten('p1')]);

      expect(await datenbank.getChoreItems(), hasLength(1));
    });

    test('eine weggenommene Zeile verschwindet', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.setChoreItems(
          'b1', [posten('p1'), posten('p2', name: 'Bürste')]);

      await datenbank.setChoreItems('b1', [posten('p1')]);

      final uebrig = await datenbank.getChoreItems();
      expect(uebrig.map((p) => p.id), ['p1']);
    });

    test('das Material eines anderen Schritts bleibt stehen', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.insertBundleChore(schritt('b2', position: 1));
      await datenbank.setChoreItems('b1', [posten('p1')]);
      await datenbank
          .setChoreItems('b2', [posten('p2', choreId: 'b2', name: 'Draht')]);

      await datenbank.setChoreItems('b1', const []);

      final uebrig = await datenbank.getChoreItems();
      expect(uebrig.map((p) => p.id), ['p2']);
    });

    test('ein gelöschter Schritt nimmt sein Material mit', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.setChoreItems('b1', [posten('p1')]);

      await datenbank.deleteBundleChore('b1');

      expect(await datenbank.getChoreItems(), isEmpty,
          reason: 'Fremdschlüssel sind aus – bliebe das Material stehen, '
              'stünde es für immer auf der Packliste');
    });

    test('SeasonService.setChoreItems nummeriert die Reihenfolge durch',
        () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));

      await dienst.setChoreItems('b1', [
        posten('p1', name: 'Soda', position: 7),
        posten('p2', name: 'Bürste', position: 7),
      ]);

      final material = await datenbank.getChoreItems();
      expect(material.map((p) => p.position), [0, 1],
          reason: 'die Reihenfolge kommt aus der Liste, nicht aus dem, was '
              'vorher in den Zeilen stand');
      expect(material.map((p) => p.name), ['Soda', 'Bürste']);
    });

    test('Alles löschen räumt das Material mit ab', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.setChoreItems('b1', [posten('p1')]);

      await datenbank.clearAllData();

      expect(await datenbank.getChoreItems(), isEmpty);
    });
  });

  group('Das Material steht auf der Packliste', () {
    test('ein offener Schritt bringt sein Material mit', () {
      final g = _fruehjahr(
        hives: [_hive('v1'), _hive('v2')],
        chores: [
          schritt('b1', items: [posten('p1', name: 'Soda', menge: 2)]),
        ],
      );

      final soda = g.packList.firstWhere((e) => e.label == 'Soda');
      expect(soda.quantity, 2);
      expect(soda.quantityLabel, contains('kg'));
    });

    test('mit der Völkerzahl wird nicht multipliziert', () {
      final zwei = _fruehjahr(
        hives: [_hive('v1'), _hive('v2')],
        chores: [schritt('b1', items: [posten('p1', menge: 2)])],
      );
      final zehn = _fruehjahr(
        hives: [for (var i = 0; i < 10; i++) _hive('v$i')],
        chores: [schritt('b1', items: [posten('p1', menge: 2)])],
      );

      expect(zwei.packList.firstWhere((e) => e.label == 'Soda').quantity, 2);
      expect(zehn.packList.firstWhere((e) => e.label == 'Soda').quantity, 2,
          reason: 'zwei Kilo Soda zum Beutenreinigen hängen an der Arbeit '
              'und nicht am Bestand');
    });

    test('ein abgehakter Schritt nimmt sein Material von der Liste', () {
      final g = _fruehjahr(
        hives: [_hive('v1')],
        chores: [schritt('b1', items: [posten('p1')])],
        marks: [
          BundleChoreMark(
            id: 'h1',
            choreId: 'b1',
            seasonYear: 2026,
            doneAt: DateTime(2026, 4, 2),
          ),
        ],
      );

      expect(g.packList.where((e) => e.label == 'Soda'), isEmpty,
          reason: 'was getan ist, muss nicht mehr mit');
    });

    test('ein Haken aus dem Vorjahr nimmt nichts weg', () {
      final g = _fruehjahr(
        hives: [_hive('v1')],
        chores: [schritt('b1', items: [posten('p1')])],
        marks: [
          BundleChoreMark(
            id: 'h1',
            choreId: 'b1',
            seasonYear: 2025,
            doneAt: DateTime(2025, 4, 2),
          ),
        ],
      );

      expect(g.packList.map((e) => e.label), contains('Soda'));
    });

    test('derselbe Posten aus Arbeit und Schritt wird addiert', () {
      // „Mittelwände" steht im Katalog der Frühjahrsgruppe; zwei je Volk.
      final ohne = _fruehjahr(hives: [_hive('v1')]);
      final vorher = ohne.packList
          .firstWhere((e) => e.label == 'Mittelwände')
          .quantity!;

      final g = _fruehjahr(
        hives: [_hive('v1')],
        chores: [
          schritt('b1', items: [
            posten('p1', name: 'Mittelwände', menge: 5, einheit: 'Stk'),
          ]),
        ],
      );

      final zeilen = g.packList.where((e) => e.label == 'Mittelwände');
      expect(zeilen, hasLength(1),
          reason: 'derselbe Posten steht einmal da, mit der Summe');
      expect(zeilen.single.quantity, vorher + 5);
    });

    test('Werkzeug am Schritt steht ohne Menge da', () {
      final g = _fruehjahr(
        hives: [_hive('v1')],
        chores: [
          schritt('b1', items: [
            posten('p1', name: 'Bürste', menge: null, einheit: ''),
          ]),
        ],
      );

      final buerste = g.packList.firstWhere((e) => e.label == 'Bürste');
      expect(buerste.quantity, isNull);
      expect(buerste.quantityLabel, '');
    });

    test('das Material eines anderen Gangs bleibt draußen', () {
      final g = _fruehjahr(
        hives: [_hive('v1')],
        chores: [
          schritt('b1',
              bundleId: 'einwintern',
              items: [posten('p1', name: 'Soda')]),
        ],
      );

      expect(g.packList.where((e) => e.label == 'Soda'), isEmpty);
    });
  });
}
