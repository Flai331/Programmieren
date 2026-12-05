import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/name_list_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Namen hinter einem Freitextfeld.
///
/// Der Ort am Eimer ist Text, der an Eimern, Schildern und in der
/// Verlaufszeile steht. Hier steht fest, dass die Auswahl ihn daraus liest,
/// dass Umbenennen überall hinreicht – auch in den Verlauf – und dass
/// Löschen einem Volk nicht den Standort nimmt. Die Platznummer am Eimer
/// ist eine Zahl und kein Name; sie steht in keiner dieser Listen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final dienst = NameListService(datenbank);
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<Database> leer() async {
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

  Future<void> volk(String id,
      {String? ort, String? platz, String? art}) async {
    await datenbank.insertHive(HiveModel(
      id: id,
      number: int.parse(id.substring(1)),
      qrId: 'hive-$id',
      kind: art,
      location: ort,
      position: platz,
      createdAt: jetzt,
    ));
  }

  Future<void> eimer(String id,
      {String? ort, int? nummer, String? imker}) async {
    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: id,
      code: 'SO-26-${id.substring(1)}',
      number: int.parse(id.substring(1)),
      variety: HoneyVarieties.summer,
      beekeeper: imker,
      harvestDate: jetzt,
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      location: ort,
      placeNumber: nummer,
      createdAt: jetzt,
    ));
  }

  /// Eine Verlaufszeile „an diesen Ort gebracht" – Geschichte, kein Eimer,
  /// der dort steht.
  Future<void> verlaufsZeile(String bucketId, String ort) async {
    await datenbank.insertHoneyEvent(HoneyBucketEventModel(
      id: 'h-$bucketId-$ort',
      bucketId: bucketId,
      date: jetzt,
      kind: HoneyEventKinds.location,
      location: ort,
      createdAt: jetzt,
    ));
  }

  Future<void> schild(Database db, String ort) async {
    await db.insert('scan_codes', {
      'id': 'c-$ort',
      'value': 'beebrain:ort:$ort',
      'source': 'qr',
      'kind': ScanKinds.place,
      'target': ort,
      'created_at': jetzt.toIso8601String(),
    });
  }

  group('Die Liste', () {
    test('der Standort kommt aus den Völkern und den Schildern', () async {
      final db = await leer();
      await volk('v1', ort: 'Hausstand');
      await volk('v2', ort: 'Hausstand');
      await volk('v3', ort: 'Waldrand');
      await eimer('e1', ort: 'Keller');
      await schild(db, 'Wärmeschrank');

      final namen = await dienst.names(NameFields.hiveLocation);

      expect(namen.first, 'Hausstand', reason: 'der häufigste zuerst');
      expect(namen.toSet(), {'Hausstand', 'Waldrand', 'Wärmeschrank'});
      expect(namen, isNot(contains('Keller')),
          reason: 'der Keller ist ein Lagerort und kein Stand');
    });

    test('der Lagerort kommt aus den Eimern und den Schildern', () async {
      final db = await leer();
      await volk('v1', ort: 'Hausstand');
      await eimer('e1', ort: 'Keller');
      await eimer('e2', ort: 'Keller');
      await schild(db, 'Wärmeschrank');

      final namen = await dienst.names(NameFields.storagePlace);

      expect(namen.first, 'Keller', reason: 'der häufigste zuerst');
      expect(namen.toSet(), {'Keller', 'Wärmeschrank'});
      expect(namen, isNot(contains('Hausstand')),
          reason: 'am Eimer hat der Stand nichts zu suchen');
    });

    test('der Aufstellungsort am Stand ist eine eigene Liste', () async {
      await leer();
      await volk('v1', ort: 'Hausstand', platz: 'Reihe 2');
      await eimer('e1', ort: 'Keller', nummer: 1);

      expect(await dienst.names(NameFields.hiveSpot), ['Reihe 2']);
      expect(await dienst.names(NameFields.hiveLocation), ['Hausstand'],
          reason: '„Reihe 2" hat am Ort nichts zu suchen');
      expect(await dienst.names(NameFields.storagePlace), ['Keller'],
          reason: 'die Nummer 1 am Eimer ist kein Name in der Liste');
    });

    test('leere und nur aus Leerzeichen zählen nicht', () async {
      await leer();
      await volk('v1', ort: '   ');
      await volk('v2');

      expect(await dienst.names(NameFields.hiveLocation), isEmpty);
    });

    test('die Vorgaben stehen hinten, auch ohne Daten', () async {
      await leer();
      await volk('v1', art: 'Zuchtvolk');

      final arten = await dienst.names(NameFields.hiveKind);
      expect(arten.first, 'Zuchtvolk', reason: 'was benutzt ist, steht oben');
      expect(arten, containsAll(HiveKinds.suggestions));
    });

    test('eine Vorgabe steht nur einmal da', () async {
      await leer();
      await volk('v1', art: HiveKinds.nucleus);

      final arten = await dienst.names(NameFields.hiveKind);
      expect(arten.where((a) => a == HiveKinds.nucleus), hasLength(1));
    });
  });

  group('Umbenennen', () {
    test('trifft Völker und Schilder', () async {
      final db = await leer();
      await volk('v1', ort: 'Hausstand');
      await volk('v2', ort: 'hausstand');
      await schild(db, 'Hausstand');

      final zeilen = await dienst.rename(
          NameFields.hiveLocation, 'Hausstand', 'Stand am Haus');

      expect(zeilen, 3, reason: 'zwei Völker und ein Schild');
      expect(
          await dienst.names(NameFields.hiveLocation), ['Stand am Haus']);
      final code = (await db.query('scan_codes')).single;
      expect(code['target'], 'Stand am Haus',
          reason: 'das gedruckte Schild zeigt sonst auf einen leeren Ort');
    });

    test('führt zwei Schreibweisen zusammen', () async {
      await leer();
      await volk('v1', ort: 'Haustand');
      await volk('v2', ort: 'Hausstand');

      await dienst.rename(NameFields.hiveLocation, 'Haustand', 'Hausstand');

      expect(await dienst.names(NameFields.hiveLocation), ['Hausstand'],
          reason: 'der Tippfehler ist keine zweite Zeile mehr');
      final voelker = await datenbank.getAllHives();
      expect(voelker.every((v) => v.location == 'Hausstand'), isTrue);
    });

    test('lässt andere Felder und andere Namen stehen', () async {
      await leer();
      await volk('v1', ort: 'Keller', platz: 'Keller');
      await eimer('e1', ort: 'Waldrand');

      await dienst.rename(NameFields.hiveLocation, 'Keller', 'Kellerraum');

      final volkDanach = (await datenbank.getAllHives()).single;
      expect(volkDanach.location, 'Kellerraum');
      expect(volkDanach.position, 'Keller',
          reason: 'der Platz ist ein anderes Feld');
      expect((await datenbank.getAllHoneyBuckets()).single.location,
          'Waldrand');
    });

    test('der Lagerort trifft die Eimer, nicht die Völker', () async {
      await leer();
      await volk('v1', ort: 'Keller');
      await eimer('e1', ort: 'Keller');

      expect(
          await dienst.rename(NameFields.storagePlace, 'Keller', 'Kellerraum'),
          1,
          reason: 'nur der Eimer hängt an dieser Liste');

      expect((await datenbank.getAllHoneyBuckets()).single.location,
          'Kellerraum');
      expect((await datenbank.getAllHives()).single.location, 'Keller',
          reason: 'der Stand heißt weiter, wie er hieß');
    });

    test('die Verlaufszeile zieht beim Umbenennen mit', () async {
      // Sonst erzählte der Verlauf von einem Ort, den es nicht gibt.
      await leer();
      await eimer('e1', ort: 'Keller');
      await verlaufsZeile('e1', 'Keller');

      expect(
          await dienst.rename(NameFields.storagePlace, 'Keller', 'Kellerraum'),
          2,
          reason: 'der Eimer und seine Verlaufszeile');

      final zeilen = await datenbank.getHoneyEvents('e1');
      expect(zeilen.single.location, 'Kellerraum');
    });

    test('ein ortloser Eimer hält den Namen nicht – der Verlauf auch nicht',
        () async {
      await leer();
      await eimer('e1', ort: 'Waldrand');
      await verlaufsZeile('e1', 'Keller');

      final stand = await dienst.usage(NameFields.storagePlace, 'Keller');
      expect(stand.isFree, isTrue,
          reason: 'was der Verlauf erzählt, trägt den Namen nicht mehr');
      expect(stand.total, 0);
    });

    test('ein leerer oder gleicher Name ändert nichts', () async {
      await leer();
      await volk('v1', ort: 'Keller');

      expect(await dienst.rename(NameFields.hiveLocation, 'Keller', '  '), 0);
      expect(
          await dienst.rename(NameFields.hiveLocation, 'Keller', 'Keller'), 0);
      expect(await dienst.names(NameFields.hiveLocation), ['Keller']);
    });
  });

  group('Wo steht der Name noch', () {
    test('zählt getrennt, was ihn trägt und was darauf zeigt', () async {
      final db = await leer();
      await volk('v1', ort: 'Keller');
      await volk('v2', ort: 'Keller');
      await schild(db, 'Keller');

      final stand = await dienst.usage(NameFields.hiveLocation, 'keller');

      expect(stand.carried, {'Völker': 2});
      expect(stand.pointing, {'Schilder': 1});
      expect(stand.isFree, isFalse);
      expect(stand.total, 3);
      expect(stand.phrase, '2 Völker und 1 Schild');
    });

    test('ein einzelnes Volk heißt Volk, nicht Völker', () async {
      await leer();
      await volk('v1', ort: 'Keller');

      final stand = await dienst.usage(NameFields.hiveLocation, 'Keller');
      expect(stand.phrase, '1 Volk');
    });
  });

  group('Löschen', () {
    test('nur das Schild geht weg, wenn sonst nichts dort steht', () async {
      final db = await leer();
      await schild(db, 'Wärmeschrank');

      expect(await dienst.delete(NameFields.hiveLocation, 'Wärmeschrank'),
          isTrue);
      expect(await db.query('scan_codes'), isEmpty);
      expect(await dienst.names(NameFields.hiveLocation), isEmpty);
    });

    test('ein benutzter Ort bleibt, samt Schild', () async {
      final db = await leer();
      await volk('v1', ort: 'Keller');
      await schild(db, 'Keller');

      expect(await dienst.delete(NameFields.hiveLocation, 'Keller'), isFalse);

      final volkDanach = (await datenbank.getAllHives()).single;
      expect(volkDanach.location, 'Keller',
          reason: 'das Volk verliert seinen Standort nicht beim Aufräumen');
      expect(await db.query('scan_codes'), hasLength(1));
    });

    test('die Verlaufszeile bleibt beim Löschen stehen', () async {
      // Geschehen ist geschehen: der Name darf weg, der Verlauf nicht.
      await leer();
      await verlaufsZeile('e1', 'Keller');

      expect(await dienst.delete(NameFields.storagePlace, 'Keller'), isTrue);

      final zeilen = await datenbank.getHoneyEvents('e1');
      expect(zeilen.single.location, 'Keller');
    });

    test('eine Vorgabe der App lässt sich nicht löschen', () async {
      await leer();

      expect(await dienst.delete(NameFields.hiveKind, HiveKinds.production),
          isFalse);
      expect(await dienst.names(NameFields.hiveKind),
          containsAll(HiveKinds.suggestions));
    });
  });

  group('Das Kürzel am Aufstellungsort', () {
    Future<void> kuerzel(Database db, String platz, String kurz) async {
      await db.insert('place_shorts', {'name': platz, 'short': kurz});
    }

    test('zieht beim Umbenennen mit', () async {
      // Das Kürzel hängt am Ort, nicht am Volk: sonst stünde nach dem
      // Umbenennen „1 WS Zuhause" neben einem Ort, den es nicht gibt.
      final db = await leer();
      await volk('v1', ort: 'Zuhause', platz: 'Wirtschaftsstand');
      await kuerzel(db, 'Wirtschaftsstand', 'WS');

      await dienst.rename(NameFields.hiveSpot, 'Wirtschaftsstand', 'Westseite');

      final zeile = (await db.query('place_shorts')).single;
      expect(zeile['name'], 'Westseite');
      expect(zeile['short'], 'WS', reason: 'das Kürzel selbst bleibt');
    });

    test('geht beim Löschen weg', () async {
      final db = await leer();
      await kuerzel(db, 'Wirtschaftsstand', 'WS');

      expect(await dienst.delete(NameFields.hiveSpot, 'Wirtschaftsstand'),
          isTrue,
          reason: 'ein Kürzel allein trägt den Ort nicht');
      expect(await db.query('place_shorts'), isEmpty);
    });

    test('ein benutzter Aufstellungsort bleibt, samt Kürzel', () async {
      final db = await leer();
      await volk('v1', ort: 'Zuhause', platz: 'Wirtschaftsstand');
      await kuerzel(db, 'Wirtschaftsstand', 'WS');

      expect(await dienst.delete(NameFields.hiveSpot, 'Wirtschaftsstand'),
          isFalse);
      expect(await db.query('place_shorts'), hasLength(1));
    });

    test('steht in der Auswahl, auch ohne Volk', () async {
      // Erst das Kürzel eingetippt, dann das Volk umgestellt: der Ort
      // soll schon in der Liste stehen.
      final db = await leer();
      await kuerzel(db, 'Wirtschaftsstand', 'WS');

      expect(await dienst.names(NameFields.hiveSpot),
          contains('Wirtschaftsstand'));
    });
  });

  group('Der Lieferant', () {
    Future<void> einkauf(String id, {String? lieferant}) async {
      await datenbank.insertPurchase(PurchaseModel(
        id: id,
        supplier: lieferant,
        date: jetzt,
        totalGross: 119,
        vatRate: 19,
        createdAt: jetzt,
      ));
    }

    test('die Namen kommen aus den Einkäufen', () async {
      await leer();
      await einkauf('ek1', lieferant: 'Glashandel Nord');
      await einkauf('ek2', lieferant: 'glashandel nord');
      await einkauf('ek3', lieferant: 'Zuckermühle');
      await einkauf('ek4');

      expect(await dienst.names(NameFields.supplier),
          ['Glashandel Nord', 'Zuckermühle'],
          reason: 'der häufigere zuerst, in seiner ersten Schreibweise');
    });

    test('Umbenennen trifft alle Einkäufe', () async {
      await leer();
      await einkauf('ek1', lieferant: 'Glashandel Nord');
      await einkauf('ek2', lieferant: 'glashandel nord');
      await einkauf('ek3', lieferant: 'Zuckermühle');

      expect(
          await dienst.rename(
              NameFields.supplier, 'Glashandel Nord', 'Glas Nord GmbH'),
          2);

      final namen = [
        for (final e in await datenbank.getAllPurchases()) e.supplier
      ];
      expect(namen, containsAll(['Glas Nord GmbH', 'Zuckermühle']));
      expect(namen, isNot(contains('glashandel nord')));
    });

    test('ein Lieferant mit Einkauf lässt sich nicht löschen', () async {
      // Sonst stünde eine Rechnung ohne Absender da – und der Beleg im
      // Ordner wäre nicht mehr zuzuordnen.
      await leer();
      await einkauf('ek1', lieferant: 'Zuckermühle');

      expect(await dienst.delete(NameFields.supplier, 'Zuckermühle'), isFalse);

      final stand = await dienst.usage(NameFields.supplier, 'zuckermühle');
      expect(stand.carried, {'Einkäufe': 1});
      expect(stand.phrase, '1 Einkauf');
    });
  });

  test('jedes Feld steht in der Liste und kennt seine Spalten', () async {
    await leer();
    for (final feld in NameFields.all) {
      expect(feld.columns, isNotEmpty, reason: feld.key);
      // Jede Spalte muss lesbar sein – ein Tippfehler im Tabellennamen
      // fiele sonst erst auf dem Gerät auf. Ohne Daten steht genau das
      // da, was die App mitbringt.
      expect(await dienst.names(feld), feld.suggestions, reason: feld.key);
    }
  });
}
