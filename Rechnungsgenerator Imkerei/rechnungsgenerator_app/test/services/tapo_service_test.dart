import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/tapo_klap.dart';
import 'package:beebrain/services/tapo_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_tapo.dart';

/// Die Schicht, die die App anfasst.
///
/// Das Protokoll selbst ist in `tapo_klap_test.dart` gegen einen
/// vorgetäuschten Stecker bewiesen. Hier geht es um die Entscheidungen
/// darüber: Wird überhaupt gefragt? Und – der wichtigste Punkt – gilt eine
/// Abschaltung erst dann als gesetzt, wenn sie **nachgelesen** im Stecker
/// stand.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final tapo = TapoService();

  Future<Database> seede({bool eingerichtet = true}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 14));
    addTearDown(() async {
      tapo.clientFactory = null;
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
    if (eingerichtet) {
      await tapo.save(
          host: '192.168.1.42', mail: 'imker@example.org', password: 'geheim');
    }
    return db;
  }

  group('Einrichtung', () {
    test('das Passwort landet nirgends in der Datenbank', () async {
      // Der Grund, warum nur Hashes gespeichert werden. Geprüft wird in der
      // Datenbank selbst, nicht am Dienst – sonst beweist der Test nur, dass
      // der Dienst nichts zurückgibt.
      final db = await seede();
      final zeilen = await db.query('app_settings');
      final alles = zeilen.map((e) => '${e['name']}=${e['value']}').join('|');

      expect(alles, contains('tapo_adresse=192.168.1.42'));
      expect(alles, contains('tapo_auth_v2='));
      expect(alles, isNot(contains('geheim')),
          reason: 'das Passwort darf nicht auf dem Handy liegen');
      expect(alles, isNot(contains('imker@example.org')),
          reason: 'die Mail steckt nur im Hash');
    });

    test('eingerichtet heißt Adresse UND Zugang', () async {
      await seede(eingerichtet: false);
      expect(tapo.isConfigured, isFalse);

      await einstellungen.setText(AppTexts.tapoHost, '192.168.1.42');
      expect(tapo.isConfigured, isFalse, reason: 'ohne Zugang nicht');

      await tapo.save(
          host: '192.168.1.42', mail: 'a@b.c', password: 'x');
      expect(tapo.isConfigured, isTrue);

      await tapo.forget();
      expect(tapo.isConfigured, isFalse);
    });

    test('ohne Stecker wird nicht ins Netz gegriffen', () async {
      // Die App läuft am Bienenstand ohne Netz. Ein Dienst, der dort in
      // Zeitgrenzen läuft, macht die Oberfläche langsam.
      await seede(eingerichtet: false);
      var gefragt = false;
      tapo.clientFactory = (host, zugang) {
        gefragt = true;
        return FakeTapoKlap(host: host, credentials: zugang);
      };

      final ergebnis = await tapo.read();
      expect(ergebnis.failure, TapoFailure.nichtEingerichtet);
      expect(gefragt, isFalse, reason: 'kein Client, kein Aufruf');
      expect(ergebnis.message, contains('Einstellungen'));
    });
  });

  group('Lesen', () {
    test('Zustand, Modell und die eigene Abschaltung', () async {
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
            host: h,
            credentials: z,
            an: true,
            regeln: [
              {'delay': 3600, 'remain': 1800, 'desired_states': {'on': false}}
            ],
          );

      final zustand = await tapo.read();
      expect(zustand.ok, isTrue, reason: zustand.message);
      expect(zustand.value!.on, isTrue);
      expect(zustand.value!.model, 'P100');
      expect(zustand.value!.shutdownAt, isNotNull);
      // Gezählt wird `remain`, nicht `delay`: 30 Minuten übrig, nicht 60.
      final rest = zustand.value!.shutdownAt!.difference(DateTime.now());
      expect(rest.inMinutes, closeTo(30, 1));
    });

    test('eine Einschalt-Regel ist keine Abschaltung', () async {
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
            host: h,
            credentials: z,
            regeln: [
              {'delay': 3600, 'remain': 3600, 'desired_states': {'on': true}}
            ],
          );
      expect((await tapo.read()).value!.shutdownAt, isNull);
    });

    test('eine abgeschaltete Regel zählt nicht', () async {
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
            host: h,
            credentials: z,
            regeln: [
              {'delay': 3600, 'remain': 3600, 'enable': false}
            ],
          );
      expect((await tapo.read()).value!.shutdownAt, isNull);
    });

    test('eine Firmware ohne Countdown macht den Zustand nicht unlesbar',
        () async {
      // Die Regel ist eine Zugabe. Fällt sie weg, bleibt „an oder aus" –
      // und das ist das Wichtigere.
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
          host: h, credentials: z, an: true, regelnKaputt: true);

      final zustand = await tapo.read();
      expect(zustand.ok, isTrue, reason: zustand.message);
      expect(zustand.value!.on, isTrue);
      expect(zustand.value!.shutdownAt, isNull);
    });

    test('ein unerreichbarer Stecker trägt den Fehler weiter', () async {
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
          host: h, credentials: z, fehler: TapoFailure.nichtErreichbar);

      final zustand = await tapo.read();
      expect(zustand.failure, TapoFailure.nichtErreichbar);
      expect(zustand.message, contains('192.168.1.42'));
    });
  });

  group('Die Abschaltung im Stecker', () {
    test('gesetzt gilt nur, was nachgelesen dasteht', () async {
      await seede();
      final stub = FakeTapoKlap(
          host: '192.168.1.42',
          credentials: TapoCredentials.derive(mail: 'a@b.c', password: 'x'));
      tapo.clientFactory = (h, z) => stub;

      final ergebnis = await tapo.setShutdownIn(const Duration(hours: 48));
      expect(ergebnis.ok, isTrue, reason: ergebnis.message);
      expect(ergebnis.value, isTrue);
      expect(stub.regeln.single['delay'], 48 * 3600);
      expect(stub.regeln.single['desired_states'], {'on': false});
      expect(stub.aufgeraeumt, isTrue,
          reason: 'alte Regeln erst weg – eine davon wäre die falsche');
    });

    test('ein Stecker, der die Regel still schluckt, gilt als nicht gesetzt',
        () async {
      // Der gefährlichste Fall von allen: Der Imker verlässt sich darauf,
      // dass der Schrank sich abschaltet, und er tut es nicht. Darum zählt
      // nur das Nachlesen.
      await seede();
      tapo.clientFactory =
          (h, z) => FakeTapoKlap(host: h, credentials: z, schluckt: true);

      final ergebnis = await tapo.setShutdownIn(const Duration(hours: 48));
      expect(ergebnis.ok, isTrue);
      expect(ergebnis.value, isFalse);
    });

    test('eine Ablehnung bleibt eine Ablehnung', () async {
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
          host: h, credentials: z, fehler: TapoFailure.abgelehnt);

      final ergebnis = await tapo.setShutdownIn(const Duration(hours: 48));
      expect(ergebnis.ok, isFalse);
      expect(ergebnis.failure, TapoFailure.abgelehnt);
    });

    test('eine Dauer von null wird nicht geschrieben', () async {
      await seede();
      final stub = FakeTapoKlap(
          host: 'x',
          credentials: TapoCredentials.derive(mail: 'a@b.c', password: 'x'));
      tapo.clientFactory = (h, z) => stub;

      final ergebnis = await tapo.setShutdownIn(Duration.zero);
      expect(ergebnis.value, isFalse);
      expect(stub.regeln, isEmpty);
    });
  });

  group('Timer starten', () {
    test('einschalten und abschalten lassen, in einem Zug', () async {
      await seede();
      final stub = FakeTapoKlap(
          host: 'x',
          credentials: TapoCredentials.derive(mail: 'a@b.c', password: 'x'));
      tapo.clientFactory = (h, z) => stub;

      final ergebnis = await tapo.startWarming(const Duration(hours: 48));
      expect(ergebnis.ok, isTrue, reason: ergebnis.message);
      expect(ergebnis.value, isTrue, reason: 'Abschaltung bestätigt');
      expect(stub.an, isTrue, reason: 'der Schrank läuft');
    });

    test('an, aber ohne Abschaltung – das ist die halbe Wahrheit', () async {
      // Eingeschaltet ist er. Dass er sich nicht selbst abschaltet, muss der
      // Imker erfahren, sonst verlässt er sich auf etwas, das nicht da ist.
      await seede();
      final stub = FakeTapoKlap(
          host: 'x',
          credentials: TapoCredentials.derive(mail: 'a@b.c', password: 'x'),
          schluckt: true);
      tapo.clientFactory = (h, z) => stub;

      final ergebnis = await tapo.startWarming(const Duration(hours: 48));
      expect(ergebnis.ok, isTrue);
      expect(ergebnis.value, isFalse);
      expect(stub.an, isTrue);
    });

    test('lässt sich der Stecker nicht schalten, gilt gar nichts', () async {
      await seede();
      tapo.clientFactory = (h, z) => FakeTapoKlap(
          host: h, credentials: z, fehler: TapoFailure.nichtErreichbar);

      final ergebnis = await tapo.startWarming(const Duration(hours: 48));
      expect(ergebnis.ok, isFalse);
      expect(ergebnis.failure, TapoFailure.nichtErreichbar);
    });
  });
}
