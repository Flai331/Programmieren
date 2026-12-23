import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/relocation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Völker umsetzen: die Nummern am Ziel und die Spur im Verlauf.
///
/// Der Umzug ist das Einzige am Volk, was sich nicht ableiten lässt – der
/// neue Platz steht am Volk, der alte nirgends. Darum muss beides stimmen:
/// die neuen Nummern **und** die Maßnahme, die den alten Platz festhält.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final dienst = RelocationService(datenbank);
  final jetzt = DateTime(2026, 5, 20, 9);

  Future<void> leer() async {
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
  }

  Future<HiveModel> volk(
    String id, {
    int? nummer,
    String? ort,
    String? platz,
  }) async {
    final neu = HiveModel(
      id: id,
      number: nummer,
      qrId: 'hive-$id',
      location: ort,
      position: platz,
      createdAt: jetzt,
    );
    await datenbank.insertHive(neu);
    return neu;
  }

  Future<HiveModel?> frisch(String id) => datenbank.getHive(id);

  group('Welche Nummer am Ziel', () {
    test('zählt hinter der höchsten am Zielplatz weiter', () async {
      await leer();
      await volk('steht', nummer: 3, ort: 'Heidkamp', platz: 'Reihe 1');
      final zieht =
          await volk('zieht', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1');

      final plaene = await dienst.plan(
        hives: [zieht],
        location: 'Heidkamp',
        position: 'Reihe 1',
      );
      expect(plaene.single.number, 4);
    });

    test('mehrere bekommen fortlaufende Nummern', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause');
      final b = await volk('b', nummer: 2, ort: 'Zuhause');

      final plaene = await dienst.plan(
        hives: [a, b],
        location: 'Heidkamp',
        position: 'Reihe 1',
      );
      expect(plaene.map((p) => p.number), [1, 2]);
    });

    test('ein leerer Zielplatz fängt bei 1 an', () async {
      await leer();
      final a = await volk('a', nummer: 7, ort: 'Zuhause');
      final plaene =
          await dienst.plan(hives: [a], location: 'Heidkamp');
      expect(plaene.single.number, 1);
    });

    test('die eigene alte Nummer treibt die Zählung am Ziel nicht hoch',
        () async {
      await leer();
      // Nur eine Reihe weiter am selben Stand: Die 9 ist gleich wieder frei.
      final a = await volk('a', nummer: 9, ort: 'Zuhause', platz: 'Reihe 1');
      final plaene = await dienst.plan(
        hives: [a],
        location: 'Zuhause',
        position: 'Reihe 2',
      );
      expect(plaene.single.number, 1);
    });

    test('wer schon am Ziel steht, behält seine Nummer', () async {
      await leer();
      final bleibt =
          await volk('bleibt', nummer: 2, ort: 'Heidkamp', platz: 'Reihe 1');
      final zieht = await volk('zieht', nummer: 1, ort: 'Zuhause');

      final plaene = await dienst.plan(
        hives: [bleibt, zieht],
        location: 'Heidkamp',
        position: 'Reihe 1',
      );
      expect(plaene.first.hive.id, 'bleibt');
      expect(plaene.first.number, 2);
      expect(plaene.last.number, 3);
    });

    test('die Reihenfolge der Übergabe bleibt erhalten', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause');
      final b = await volk('b', nummer: 2, ort: 'Zuhause');

      final plaene = await dienst.plan(
        hives: [b, a],
        location: 'Heidkamp',
      );
      expect(plaene.map((p) => p.hive.id), ['b', 'a']);
    });

    test('abgegebene Völker am Ziel zählen mit – ihre Nummer steht noch da',
        () async {
      await leer();
      // Der Platz ist frei, die Nummer aber noch vergeben: Sonst stünden
      // zwei Völker mit der 2 im Verlauf desselben Platzes.
      await datenbank.insertHive(HiveModel(
        id: 'weg',
        number: 2,
        qrId: 'hive-weg',
        location: 'Heidkamp',
        status: 'abgegeben',
        createdAt: jetzt,
      ));
      final a = await volk('a', nummer: 1, ort: 'Zuhause');
      final plaene = await dienst.plan(hives: [a], location: 'Heidkamp');
      expect(plaene.single.number, 3);
    });
  });

  group('Umsetzen schreibt', () {
    test('Standort, Aufstellungsort und Nummer stehen danach am Volk',
        () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1');

      final bewegt = await dienst.apply(
        plans: [HiveMovePlan(hive: a, number: 4)],
        location: 'Heidkamp',
        position: 'Reihe 2',
        date: jetzt,
      );

      expect(bewegt, 1);
      final danach = await frisch('a');
      expect(danach!.location, 'Heidkamp');
      expect(danach.position, 'Reihe 2');
      expect(danach.number, 4);
    });

    test('der Umzug steht als Maßnahme im Verlauf', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause');

      await dienst.apply(
        plans: [HiveMovePlan(hive: a, number: 2)],
        location: 'Heidkamp',
        date: jetzt,
      );

      final spuren = await datenbank.getHiveActions('a');
      expect(spuren, hasLength(1));
      expect(spuren.single.type, HiveActionTypes.moved);
      // Der alte Stand ist nach dem Schreiben nirgends mehr ablesbar –
      // außer hier, und zwar in eigenen Spalten: Das Wanderbuch braucht
      // Stand und Nummer einzeln, nicht in einem Satz.
      expect(spuren.single.fromLocation, 'Zuhause');
      expect(spuren.single.fromNumber, 1);
      // Wohin es ging, steht am Volk und nicht noch einmal hier.
      expect(spuren.single.note, isNull);
    });

    test('die eigene Notiz steht allein in der Notiz', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause');

      await dienst.apply(
        plans: [HiveMovePlan(hive: a, number: 2)],
        location: 'Heidkamp',
        note: 'mit dem Hänger gefahren',
        date: jetzt,
      );

      final spur = (await datenbank.getHiveActions('a')).single;
      // Was der Imker getippt hat, steht so da, wie er es getippt hat –
      // kein vorangestellter Satz, den er nicht geschrieben hat.
      expect(spur.note, 'mit dem Hänger gefahren');
      expect(spur.fromLocation, 'Zuhause');
    });

    test('ein Volk, an dem sich nichts ändert, wird übersprungen', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1');

      final bewegt = await dienst.apply(
        plans: [HiveMovePlan(hive: a, number: 1)],
        location: 'Zuhause',
        position: 'Reihe 1',
        date: jetzt,
      );

      expect(bewegt, 0);
      expect(await datenbank.getHiveActions('a'), isEmpty);
    });

    test('ohne Ziel wird das Volk vom Stand genommen', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1');

      final bewegt =
          await dienst.apply(plans: [HiveMovePlan(hive: a)], date: jetzt);

      expect(bewegt, 1);
      final danach = await frisch('a');
      expect(danach!.location, isEmpty);
      expect(danach.position, isEmpty);
      // Die Nummer bleibt: Weggenommen ist nicht umnummeriert.
      expect(danach.number, 1);
      // Die Herkunft bleibt vollständig stehen, auch wenn es kein Ziel gibt.
      final spur = (await datenbank.getHiveActions('a')).single;
      expect(spur.fromLocation, 'Zuhause');
      expect(spur.fromPosition, 'Reihe 1');
      expect(spur.fromNumber, 1);
    });

    test('ohne Nummer bleibt die bisherige stehen', () async {
      await leer();
      final a = await volk('a', nummer: 5, ort: 'Zuhause');

      await dienst.apply(
        plans: [HiveMovePlan(hive: a)],
        location: 'Heidkamp',
        date: jetzt,
      );

      expect((await frisch('a'))!.number, 5);
    });

    test('mehrere auf einmal: jedes bekommt seine Zeile', () async {
      await leer();
      final a = await volk('a', nummer: 1, ort: 'Zuhause');
      final b = await volk('b', nummer: 2, ort: 'Zuhause');

      final bewegt = await dienst.apply(
        plans: [
          HiveMovePlan(hive: a, number: 1),
          HiveMovePlan(hive: b, number: 2),
        ],
        location: 'Heidkamp',
        position: 'Reihe 1',
        date: jetzt,
      );

      expect(bewegt, 2);
      expect(await datenbank.getHiveActions('a'), hasLength(1));
      expect(await datenbank.getHiveActions('b'), hasLength(1));
      expect((await frisch('a'))!.location, 'Heidkamp');
      expect((await frisch('b'))!.position, 'Reihe 1');
    });
  });

  group('Die Maßnahmenart steht zur Verfügung', () {
    test('„umgesetzt“ ist eine Werksart mit Beschriftung', () {
      expect(HiveActionTypes.defaultAll, contains(HiveActionTypes.moved));
      expect(HiveActionTypes.labelOf(HiveActionTypes.moved), isNotEmpty);
    });
  });
}
