import 'dart:convert';
import 'dart:io';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/import_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Was ein Import wirklich in der App anrichtet.
///
/// Das Zuordnen prüft `import_service_test.dart` – ohne Datenbank, Feld für
/// Feld. Hier geht es um das, was danach passiert: Bilder landen auf der
/// Platte, Datensätze in den Tabellen, und der Imker bekommt zu lesen, was
/// übernommen wurde **und was nicht**.
///
/// Das Letzte war bis Build 93 falsch herum: Der Satz „Rechnungen sind nicht
/// dabei" kam genau dann, wenn in der Datei **keine** standen. Lagen welche
/// darin, verschwanden sie still – kein Datensatz, kein Hinweis.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late Database db;
  late Directory bilder;

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 9));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    bilder = await Directory.systemTemp.createTemp('beebrain-import');
    ImportRunner.overrideImageDir = bilder;
    addTearDown(() async {
      ImportRunner.overrideImageDir = null;
      datenbank.databaseForTests = null;
      await db.close();
      if (bilder.existsSync()) await bilder.delete(recursive: true);
    });
  });

  /// Ein Export wie der des Rechnungsgenerators.
  String export({
    Map<String, dynamic>? design,
    String? letzteNummer,
    List<Map<String, dynamic>>? kunden,
    List<Object?>? rechnungen,
    List<Object?>? artikel,
    bool mitRechnungsschluessel = false,
  }) =>
      jsonEncode({
        'source': 'RECHNUNGSGENERATOR WebApp',
        'design': design ??
            {
              'senderName': 'Imkerei Otte',
              'senderStreet': 'Blütenweg 3',
              'senderCity': '26123 Oldenburg',
              'senderIban': 'DE02120300000000202051',
            },
        'lastInvoiceNumber': ?letzteNummer,
        'customers': ?kunden,
        if (rechnungen != null || mitRechnungsschluessel)
          'invoices': rechnungen ?? const [],
        'articles': ?artikel,
      });

  /// Eine Data-URL mit echten Bytes dahinter.
  String bild(String typ, List<int> bytes) =>
      'data:image/$typ;base64,${base64Encode(bytes)}';

  Future<void> saeheFirma({String id = 'firma-1'}) async {
    await datenbank.insertCompany(CompanyModel(
      id: id,
      name: 'Alte Imkerei',
      email: 'alt@example.de',
      street: 'Alter Weg 1',
      city: 'Oldenburg',
      zipcode: '26123',
      phone: '0441 999',
      taxId: 'DE999999999',
      createdAt: DateTime(2026, 1, 1),
    ));
  }

  group('Die Firma', () {
    test('wird angelegt, wenn noch keine da ist', () async {
      final ergebnis = await ImportRunner(datenbank).run(export());

      expect(ergebnis.companyImported, isTrue);
      final firmen = await datenbank.getAllCompanies();
      expect(firmen, hasLength(1));
      expect(firmen.single.name, 'Imkerei Otte');
      expect(firmen.single.iban, 'DE02120300000000202051');
      expect(firmen.single.zipcode, '26123',
          reason: 'die PLZ steckt beim Generator im Ortsfeld');
    });

    test('wird ergänzt statt ersetzt, wenn schon eine da ist', () async {
      await saeheFirma();

      await ImportRunner(datenbank).run(export(design: {
        'senderName': 'Imkerei Otte',
        'senderStreet': 'Blütenweg 3',
      }));

      final firmen = await datenbank.getAllCompanies();
      expect(firmen, hasLength(1), reason: 'keine zweite Firma anlegen');
      expect(firmen.single.id, 'firma-1', reason: 'dieselbe Kennung');
      expect(firmen.single.street, 'Blütenweg 3', reason: 'das kam neu');
      expect(firmen.single.taxId, 'DE999999999',
          reason: 'was die Datei nicht kennt, bleibt stehen');
      expect(firmen.single.zipcode, '26123',
          reason: 'auch die PLZ, obwohl die Datei kein Ortsfeld hatte');
    });

    test('bleibt aus, wenn die Datei keine Vorlage enthält', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(
        design: const {},
        kunden: [
          {'name': 'Hofladen Meyer', 'city': '26197 Großenkneten'},
        ],
      ));

      expect(ergebnis.companyImported, isFalse);
      expect(ergebnis.designImported, isFalse,
          reason: 'ohne Firma gibt es nichts, woran ein Entwurf hinge');
      expect(await datenbank.getAllCompanies(), isEmpty);
      expect(ergebnis.customers, 1, reason: 'die Kunden kommen trotzdem');
    });
  });

  group('Bilder', () {
    test('Logo und Briefkopf landen als Datei und im Entwurf', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(design: {
        'senderName': 'Imkerei Otte',
        'logo': bild('png', [1, 2, 3, 4]),
        'topHeader': bild('jpeg', [5, 6, 7]),
      }));

      expect(ergebnis.logoImported, isTrue);
      expect(ergebnis.headerImported, isTrue);

      final logo = File('${bilder.path}/logo.png');
      final kopf = File('${bilder.path}/briefkopf.jpg');
      expect(logo.existsSync(), isTrue, reason: 'Endung folgt dem Bildtyp');
      expect(kopf.existsSync(), isTrue);
      expect(logo.readAsBytesSync(), [1, 2, 3, 4]);

      final firma = (await datenbank.getAllCompanies()).single;
      final entwurf = await datenbank.getDesignSettings(firma.id);
      expect(entwurf!.logoUrl, logo.path);
      expect(entwurf.topHeaderUrl, kopf.path);
    });

    test('eine kaputte Data-URL wird gemeldet, nicht verschluckt', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(design: {
        'senderName': 'Imkerei Otte',
        'logo': 'data:image/png;base64,###kein base64###',
      }));

      expect(ergebnis.logoImported, isFalse);
      expect(ergebnis.notes, contains('Das Logo konnte nicht gelesen werden.'));
    });

    test('ein leeres Bild gilt als nicht vorhanden', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(design: {
        'senderName': 'Imkerei Otte',
        'topHeader': bild('png', const []),
      }));

      expect(ergebnis.headerImported, isFalse);
      expect(ergebnis.notes,
          contains('Der Briefkopf konnte nicht gelesen werden.'));
      expect(bilder.listSync(), isEmpty, reason: 'keine leere Datei ablegen');
    });
  });

  group('Der Entwurf', () {
    test('wird angelegt, wenn keiner da ist', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(design: {
        'senderName': 'Imkerei Otte',
        'headerTextColor': '#fda085',
        'headerTextSize': '24',
      }));

      expect(ergebnis.designImported, isTrue);
      final firma = (await datenbank.getAllCompanies()).single;
      final entwurf = await datenbank.getDesignSettings(firma.id);
      expect(entwurf!.headerTextColor, '#fda085');
      expect(entwurf.headerTextSize, 24);
    });

    test('ein bestehender wird geändert, nicht verdoppelt', () async {
      await saeheFirma();
      await datenbank.insertDesignSettings(DesignSettingsModel(
        id: 'entwurf-1',
        companyId: 'firma-1',
        headerTextColor: '#000000',
        headerTextSize: 16,
        logoUrl: '/altes/logo.png',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ));

      await ImportRunner(datenbank).run(export(design: {
        'senderName': 'Imkerei Otte',
        'headerTextColor': '#fda085',
      }));

      final zeilen = await db.query('design_settings');
      expect(zeilen, hasLength(1), reason: 'kein zweiter Entwurf');
      final entwurf = await datenbank.getDesignSettings('firma-1');
      expect(entwurf!.id, 'entwurf-1');
      expect(entwurf.headerTextColor, '#fda085', reason: 'das kam neu');
      expect(entwurf.logoUrl, '/altes/logo.png',
          reason: 'ohne neues Logo bleibt das alte stehen');
      expect(entwurf.headerTextSize, 16,
          reason: 'was die Datei nicht sagt, bleibt wie es war');
    });
  });

  group('Kunden', () {
    test('kommen in die Datenbank', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(kunden: [
        {'name': 'Hofladen Meyer', 'city': '26197 Großenkneten'},
        {'name': 'Café Linde', 'zipcode': '26121', 'city': 'Oldenburg'},
        {'name': '', 'city': 'Nirgendwo'},
      ]));

      expect(ergebnis.customers, 2, reason: 'der ohne Namen fällt weg');
      final kunden = await datenbank.getAllCustomers();
      expect(kunden.map((k) => k.name), containsAll(['Hofladen Meyer', 'Café Linde']));
      expect(kunden.firstWhere((k) => k.name == 'Hofladen Meyer').zipcode,
          '26197', reason: 'PLZ aus dem Ortsfeld getrennt');
    });
  });

  group('Was nicht übernommen wurde, steht da', () {
    test('ohne Rechnungen in der Datei: der Satz dazu', () async {
      final ergebnis = await ImportRunner(datenbank).run(export());

      expect(
          ergebnis.notes.any((h) => h.startsWith('Rechnungen sind nicht dabei')),
          isTrue);
    });

    test('mit Rechnungen in der Datei: sie werden genannt', () async {
      // Das war bis Build 93 der Fehler: Rechnungen in der Datei fielen
      // still unter den Tisch, und der Hinweis sagte sogar, es seien keine
      // dabei gewesen.
      final ergebnis = await ImportRunner(datenbank).run(export(rechnungen: [
        {'invoiceNumber': 'RE-2024-001'},
        {'invoiceNumber': 'RE-2024-002'},
      ]));

      expect(ergebnis.notes.any((h) => h.contains('2 Rechnungen stehen in der Datei')),
          isTrue,
          reason: 'sonst sucht der Imker sie hinterher in der App');
      expect(
          ergebnis.notes.any((h) => h.startsWith('Rechnungen sind nicht dabei')),
          isFalse,
          reason: 'beides zugleich wäre gelogen');
    });

    test('eine leere Rechnungsliste zählt als keine', () async {
      final ergebnis =
          await ImportRunner(datenbank).run(export(mitRechnungsschluessel: true));

      expect(
          ergebnis.notes.any((h) => h.startsWith('Rechnungen sind nicht dabei')),
          isTrue);
      expect(ergebnis.notes.any((h) => h.contains('stehen in der Datei')), isFalse);
    });

    test('Artikel in der Datei werden genannt', () async {
      final ergebnis = await ImportRunner(datenbank).run(export(artikel: [
        {'name': 'Sommerblüte 500 g'},
      ]));

      expect(ergebnis.notes.any((h) => h.contains('1 Artikel stehen in der Datei')),
          isTrue);
    });

    test('ohne Artikel bleibt der Hinweis weg', () async {
      final ergebnis = await ImportRunner(datenbank).run(export());

      expect(ergebnis.notes.any((h) => h.contains('Artikel')), isFalse);
    });

    test('die letzte Rechnungsnummer wird weitergereicht', () async {
      final ergebnis =
          await ImportRunner(datenbank).run(export(letzteNummer: 'RE-2026-014'));

      expect(ergebnis.lastInvoiceNumber, 'RE-2026-014');
      expect(ergebnis.notes.any((h) => h.contains('RE-2026-014')), isTrue,
          reason: 'das Nummernmuster muss der Imker selbst nachziehen');
    });
  });

  test('eine unlesbare Datei kommt gar nicht erst bis zur Datenbank', () async {
    await expectLater(
        ImportRunner(datenbank).run('kein json'),
        throwsA(isA<ImportFormatException>()));
    expect(await datenbank.getAllCompanies(), isEmpty);
  });
}
