import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_short_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Nummern eines Volkes und das Kürzel seines Aufstellungsorts.
///
/// Die Nummern werden je Stand vergeben: Standort und Aufstellungsort
/// zusammen bilden den Stand, und dort fängt die Zählung bei 1 an. Das
/// Kürzel dagegen gehört dem Aufstellungsort – es wechselt mit dem Stand,
/// nicht mit dem einzelnen Volk.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<Database> leer() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  Future<void> volk(int nummer, {String? ort, String? platz}) async {
    await datenbank.insertHive(
      HiveModel(
        id: 'v$nummer-${ort ?? '-'}-${platz ?? '-'}',
        number: nummer,
        qrId: 'hive-$nummer',
        location: ort,
        position: platz,
        createdAt: jetzt,
      ),
    );
  }

  Future<int> naechste({String? ort, String? platz}) =>
      datenbank.getNextHiveNumber(location: ort, position: platz);

  group('Nächste Nummer je Stand', () {
    test('ohne Völker ist die nächste Nummer 1', () async {
      await leer();
      expect(await naechste(ort: 'Zuhause', platz: 'Wirtschaftsstand'), 1);
    });

    test('zählt am Stand weiter', () async {
      await leer();
      await volk(1, ort: 'Zuhause', platz: 'Wirtschaftsstand');
      await volk(2, ort: 'Zuhause', platz: 'Wirtschaftsstand');

      expect(await naechste(ort: 'Zuhause', platz: 'Wirtschaftsstand'), 3);
    });

    test(
      'ein anderer Aufstellungsort am selben Standort fängt bei 1 an',
      () async {
        // Zwei Reihen am selben Stand sind zwei Stände für die Nummern – sonst
        // hätte die Reihe nach dem Ableger schon eine Lücke.
        await leer();
        await volk(1, ort: 'Zuhause', platz: 'Wirtschaftsstand');
        await volk(2, ort: 'Zuhause', platz: 'Wirtschaftsstand');

        expect(await naechste(ort: 'Zuhause', platz: 'Ablegerstand'), 1);
      },
    );

    test(
      'derselbe Aufstellungsort an einem anderen Standort fängt bei 1 an',
      () async {
        await leer();
        await volk(1, ort: 'Zuhause', platz: 'Wirtschaftsstand');
        await volk(2, ort: 'Zuhause', platz: 'Wirtschaftsstand');

        expect(await naechste(ort: 'Waldrand', platz: 'Wirtschaftsstand'), 1);
      },
    );

    test(
      'Groß- und Kleinschreibung und Leerzeichen sind derselbe Stand',
      () async {
        // Getippt wird, wie es gerade kommt – der Stand darf deswegen nicht
        // in zwei Zählungen zerfallen.
        await leer();
        await volk(1, ort: 'Zuhause', platz: 'Wirtschaftsstand');
        await volk(2, ort: 'Zuhause', platz: 'Wirtschaftsstand');

        expect(await naechste(ort: ' zuhause ', platz: 'WIRTSCHAFTSSTAND'), 3);
      },
    );

    test(
      'Völker ohne Ort zählen untereinander, nicht mit den Ständen',
      () async {
        await leer();
        await volk(1);
        await volk(2);
        await volk(7, ort: 'Zuhause', platz: 'Wirtschaftsstand');

        expect(await naechste(), 3, reason: 'die beiden ohne Ort zählen');
        expect(await naechste(ort: 'Zuhause', platz: 'Wirtschaftsstand'), 8);
      },
    );
  });

  group('Das Kürzel am Aufstellungsort', () {
    late PlaceShortService dienst;

    setUp(() {
      dienst = PlaceShortService(datenbank);
    });

    // Der Dienst legt die Kürzel in PlaceShorts ab. Ohne Rücksetzen würde
    // ein Test „WS" für den nächsten stehen lassen.
    tearDown(() => PlaceShorts.use(const {}));

    test('set speichert, of liest das Kürzel', () async {
      await leer();
      await dienst.set('Wirtschaftsstand', 'WS');

      expect(await dienst.of('Wirtschaftsstand'), 'WS');
    });

    test('ein leeres Kürzel löscht die Zeile', () async {
      // „   " ist kein Kürzel, sondern „keins" – sonst stünde eine Zeile
      // mit Leerzeichen als Kürzel im Namen.
      final db = await leer();
      await dienst.set('Wirtschaftsstand', 'WS');
      await dienst.set('Wirtschaftsstand', '');
      expect(await dienst.of('Wirtschaftsstand'), isNull);
      expect(await db.query('place_shorts'), isEmpty);

      await dienst.set('Wirtschaftsstand', 'WS');
      await dienst.set('Wirtschaftsstand', '   ');
      expect(await dienst.of('Wirtschaftsstand'), isNull);
      expect(await db.query('place_shorts'), isEmpty);
    });

    test('zweimal setzen lässt genau eine Zeile stehen', () async {
      final db = await leer();
      await dienst.set('Wirtschaftsstand', 'WS');
      await dienst.set('Wirtschaftsstand', 'WS');

      expect(await db.query('place_shorts'), hasLength(1));
    });

    test('Groß- und Kleinschreibung ersetzt dieselbe Zeile', () async {
      final db = await leer();
      await dienst.set('Wirtschaftsstand', 'WS');
      await dienst.set('wirtschaftsstand', 'W2');

      final zeilen = await db.query('place_shorts');
      expect(zeilen, hasLength(1));
      expect(zeilen.single['short'], 'W2');
    });

    test(
      'ein unbekannter Ort hat kein Kürzel, und „  " setzt nichts',
      () async {
        final db = await leer();
        expect(await dienst.of('Buchenweg'), isNull);

        await dienst.set('  ', 'WS');
        expect(await db.query('place_shorts'), isEmpty);
      },
    );

    test('load legt die Kürzel in PlaceShorts ab', () async {
      final db = await leer();
      // Direkt in die Tabelle, nicht über set: set lädt selbst und würde
      // den Test damit schon erfüllen.
      await db.insert('place_shorts', {
        'name': 'Wirtschaftsstand',
        'short': 'WS',
      });
      PlaceShorts.use(const {});

      await dienst.load();

      expect(PlaceShorts.of('Wirtschaftsstand'), 'WS');
    });
  });
}
