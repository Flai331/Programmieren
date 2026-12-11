import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/document_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/legacy_schema.dart';

/// Die Bestellung und die Rechnung, die aus ihr wird.
///
/// Für diesen Weg gab es keinen Test: er stand zweimal fast gleich in
/// Bildschirmen – in der Rechnungsliste und auf dem Start-Bildschirm – und war
/// damit nur über die Oberfläche erreichbar. Jetzt liegt er im
/// [DocumentService], und hier steht, was er zusagen muss.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<Database> frischeDb() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 9));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      // Ohne das Schließen trägt der nächste Test seine Tabellen in dieselbe
      // Datenbank ein und scheitert an „table already exists".
      await db.close();
    });
    await einstellungen.load();

    // Alle Adressfelder, auch die leeren: `CustomerModel.fromMap` liest
    // Straße, Ort und Postleitzahl als nicht-null. Fehlt eine, wirft schon
    // das Lesen des Kunden – und die Umwandlung käme nie bis zur Nummer.
    await db.insert('customers', {
      'id': 'kunde-1',
      'customer_number': 7,
      'name': 'Hofladen Meyer',
      'street': 'Dorfstraße 1',
      'city': 'Gülzow',
      'zipcode': '21483',
      'phone': '',
      'email': '',
      'created_at': '2026-11-01T08:00:00.000',
    });
    return db;
  }

  InvoiceModel dokument({
    String id = 'best-1',
    String nummer = 'BE-2026-001',
    String typ = 'order',
    String stand = 'open',
    double summe = 53.5,
    String? herkunft,
  }) =>
      InvoiceModel(
        id: id,
        invoiceNumber: nummer,
        companyId: 'firma-1',
        customerId: 'kunde-1',
        date: DateTime(2026, 11, 20),
        paymentTerms: 14,
        taxRate: 7,
        subtotal: 50,
        vat: 3.5,
        total: summe,
        createdAt: DateTime(2026, 11, 20, 9),
        status: stand,
        documentType: typ,
        deliveryDate: typ == 'order' ? DateTime(2026, 12, 6) : null,
        sourceId: herkunft,
      );

  InvoiceItemModel posten(String id, String text, double menge) =>
      InvoiceItemModel(
        id: id,
        invoiceId: 'best-1',
        description: text,
        quantity: menge,
        unit: 'Stk',
        price: 5.5,
        taxRate: 7,
        createdAt: DateTime(2026, 11, 20, 9),
      );

  /// Eine Bestellung mit zwei Posten in der Datenbank.
  Future<InvoiceModel> bestellungMitPosten() async {
    final best = dokument();
    await datenbank.insertInvoice(best);
    await datenbank.insertInvoiceItem(posten('p-1', 'Sommerblüte 500 g', 5));
    await datenbank.insertInvoiceItem(posten('p-2', 'Lindenhonig 250 g', 2));
    return best;
  }

  group('Aus der Bestellung wird eine Rechnung', () {
    test('die Rechnung ist neu und trägt eine eigene Nummer', () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      final rechnung = await DocumentService().convertToInvoice(best);

      expect(rechnung.id, isNot(best.id));
      expect(rechnung.invoiceNumber, isNot(best.invoiceNumber));
      expect(rechnung.invoiceNumber, startsWith('RE-'),
          reason: 'die Nummer kommt aus dem Rechnungsformat, nicht aus dem '
              'Bestellformat');
      expect(rechnung.documentType, 'invoice');
      expect(rechnung.status, 'draft');
    });

    test('die Posten sind kopiert, nicht verschoben', () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      final rechnung = await DocumentService().convertToInvoice(best);

      final aufRechnung = await datenbank.getInvoiceItems(rechnung.id);
      final aufBestellung = await datenbank.getInvoiceItems(best.id);
      expect(aufRechnung, hasLength(2));
      expect(aufBestellung, hasLength(2),
          reason: 'die Bestellung behält ihre Posten – sonst stünde nach dem '
              'Abrechnen eine leere Bestellung da');
      expect(aufRechnung.map((p) => p.description).toSet(),
          aufBestellung.map((p) => p.description).toSet());
      expect(aufRechnung.map((p) => p.id).toSet()
          ..removeAll(aufBestellung.map((p) => p.id)),
          hasLength(2),
          reason: 'eigene Kennungen, sonst hingen die Posten an beiden '
              'Dokumenten');
      final glaeser = aufRechnung
          .firstWhere((p) => p.description == 'Sommerblüte 500 g');
      expect(glaeser.quantity, 5);
      expect(glaeser.price, 5.5);
    });

    test('die Herkunft steht in der Rechnung – auch in der Datenbank',
        () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      final rechnung = await DocumentService().convertToInvoice(best);

      expect(rechnung.sourceId, best.id);
      // Nicht nur im Objekt: wäre die Spalte nicht da oder würde sie nicht
      // geschrieben, käme hier null zurück und „Abgerechnet" verschwände
      // beim nächsten Start.
      final gelesen = await datenbank.getInvoice(rechnung.id);
      expect(gelesen!.sourceId, best.id);
    });

    test('die Bestellung bleibt, wie sie war', () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      await DocumentService().convertToInvoice(best);

      final danach = await datenbank.getInvoice(best.id);
      expect(danach!.documentType, 'order');
      expect(danach.invoiceNumber, 'BE-2026-001');
      expect(danach.normalizedStatus, 'open');
      expect(danach.sourceId, isNull);
      expect(danach.deliveryDate, DateTime(2026, 12, 6));
    });

    test('der Liefertermin wandert mit – absichtlich', () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      final rechnung = await DocumentService().convertToInvoice(best);

      // Er steht auf keinem Rechnungsbeleg, ist aber eine Tatsache über
      // diesen Vorgang. Ihn beim Umwandeln wegzuwerfen hieße, ihn zu
      // vergessen.
      expect(rechnung.deliveryDate, DateTime(2026, 12, 6));
    });
  });

  group('„Abgerechnet" wird abgeleitet, nicht gespeichert', () {
    test('vor dem Umwandeln ist die Bestellung nicht abgerechnet', () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      final alle = await datenbank.getAllInvoices();
      expect(DocumentService.isInvoiced(best, alle), isFalse);
      expect(DocumentService.invoiceFrom(best, alle), isNull);
    });

    test('danach zeigt die Rechnung auf sie – mit ihrer Nummer', () async {
      await frischeDb();
      final best = await bestellungMitPosten();
      final rechnung = await DocumentService().convertToInvoice(best);

      final alle = await datenbank.getAllInvoices();
      expect(DocumentService.isInvoiced(best, alle), isTrue);
      // Die Nummer ist das, was auf der Karte steht: „Abgerechnet · RE-…".
      expect(DocumentService.invoiceFrom(best, alle)!.invoiceNumber,
          rechnung.invoiceNumber);
    });

    test('wird die Rechnung gelöscht, ist die Bestellung wieder offen',
        () async {
      await frischeDb();
      final best = await bestellungMitPosten();
      final rechnung = await DocumentService().convertToInvoice(best);

      await datenbank.deleteInvoice(rechnung.id);

      final alle = await datenbank.getAllInvoices();
      expect(DocumentService.isInvoiced(best, alle), isFalse,
          reason: 'genau dafür wird der Stand abgeleitet und nicht '
              'gespeichert: ein gespeicherter stünde jetzt falsch da');
    });

    test('ein Angebot ist genauso erkennbar', () async {
      await frischeDb();
      final angebot = dokument(
          id: 'ang-1', nummer: 'AN-2026-004', typ: 'quote', stand: 'sent');
      await datenbank.insertInvoice(angebot);

      await DocumentService().convertToInvoice(angebot);

      final alle = await datenbank.getAllInvoices();
      expect(DocumentService.isInvoiced(angebot, alle), isTrue,
          reason: 'dieselbe Lücke gab es bei den Angeboten: niemand schrieb '
              'mit, dass schon eine Rechnung daraus wurde');
    });

    test('gefragt ist eine Rechnung, nicht irgendein Dokument', () async {
      await frischeDb();
      final best = await bestellungMitPosten();
      // So entsteht das heute nicht – `convertToInvoice` macht immer eine
      // Rechnung. Der Name der Funktion sagt aber „invoice", und daran soll
      // sie sich halten, falls später eine Bestellung aus einem Angebot
      // entstehen kann: ein Dokument, das keine Rechnung ist, rechnet nichts
      // ab.
      final kein = dokument(
          id: 'ang-9',
          nummer: 'AN-2026-009',
          typ: 'quote',
          stand: 'sent',
          herkunft: best.id);
      await datenbank.insertInvoice(kein);

      final alle = await datenbank.getAllInvoices();
      expect(DocumentService.invoiceFrom(best, alle), isNull);
      expect(DocumentService.isInvoiced(best, alle), isFalse);
    });

    test('eine zweite Rechnung ist in den Daten zu sehen', () async {
      await frischeDb();
      final best = await bestellungMitPosten();

      await DocumentService().convertToInvoice(best);
      await DocumentService().convertToInvoice(best);

      final alle = await datenbank.getAllInvoices();
      final ausBestellung = alle.where((d) => d.sourceId == best.id).toList();
      expect(ausBestellung, hasLength(2),
          reason: 'verboten wird es nicht – die Rückfrage kann aber warnen, '
              'weil die Herkunft dasteht');
      expect(ausBestellung.map((d) => d.invoiceNumber).toSet(), hasLength(2),
          reason: 'zwei Rechnungen, zwei Nummern');
    });
  });

  group('Was das Verschicken am Stand ändert', () {
    String nachVersand(String typ, String? stand) =>
        DocumentService.statusAfterSending(typ, stand);

    test('ein Entwurf rückt vor', () {
      expect(nachVersand('invoice', 'draft'), 'sent');
      expect(nachVersand('quote', 'draft'), 'sent');
      expect(nachVersand('invoice', null), 'sent',
          reason: 'ein neues Dokument fängt als Entwurf an');
    });

    test('alles andere bleibt, wie es ist', () {
      // In der Liste setzte „Teilen" bis Build 21 jede Rechnung auf
      // „gestellt" – auch eine bezahlte.
      expect(nachVersand('invoice', 'paid'), 'paid');
      expect(nachVersand('invoice', 'sent'), 'sent');
      expect(nachVersand('quote', 'accepted'), 'accepted');
      expect(nachVersand('quote', 'rejected'), 'rejected');
    });

    test('eine Bestellung behält ihren Stand', () {
      // Dass du sie dem Kunden geschickt hast, sagt nichts darüber, ob sie
      // abgefüllt oder geliefert ist. „Gestellt" kennt sie nicht.
      for (final stand in InvoiceModel.orderStatuses) {
        expect(nachVersand('order', stand), stand);
      }
      expect(nachVersand('order', null), 'open');
      expect(InvoiceModel.orderStatuses, isNot(contains('sent')));
    });
  });

  group('Der Text, mit dem der Beleg rausgeht', () {
    // Verschickt wird aus dem Editor und aus der Liste. Stünde der Text
    // zweimal im Code, hieße dasselbe Dokument in der einen Mail anders als
    // in der anderen – genau so war es bei den Beschriftungen schon.
    test('die Bestellung heißt im Betreff Bestellung', () {
      final betreff = DocumentService.mailSubject(dokument());
      expect(betreff, startsWith('Bestellung: BE-2026-001'));
      expect(betreff, contains('20.11.2026'));
    });

    test('die Rechnung behält ihren gewohnten Betreff', () {
      // „Rechnungsnummer: …" steht so in Mails, die schon draußen sind.
      expect(
        DocumentService.mailSubject(
            dokument(id: 're-1', nummer: 'RE-2026-001', typ: 'invoice')),
        'Rechnungsnummer: RE-2026-001 vom 20.11.2026',
      );
    });

    test('jeder Typ hat seinen eigenen Text', () {
      final texte = {
        for (final typ in ['invoice', 'quote', 'order'])
          typ: DocumentService.mailBody(dokument(typ: typ)),
      };
      expect(texte['order'], contains('Bestellung'));
      expect(texte['quote'], contains('Angebot'));
      expect(texte['invoice'], contains('Rechnung'));
      expect(texte.values.toSet(), hasLength(3),
          reason: 'drei Dokumenttypen, drei Texte – keiner geteilt');
      for (final text in texte.values) {
        expect(text, startsWith('Moin,'));
      }
    });
  });

  group('Migration auf v9', () {
    /// Genau die Tabelle, die vor v9 auf den Geräten lag: ohne
    /// `delivery_date` und ohne `source_id`.
    Future<Database> alteDb() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 8));
      addTearDown(db.close);
      await db.execute('''
        CREATE TABLE invoices (
          id TEXT PRIMARY KEY,
          invoice_number TEXT,
          company_id TEXT,
          customer_id TEXT,
          date TEXT,
          payment_terms INTEGER DEFAULT 14,
          additional_info TEXT,
          tax_rate REAL,
          subtotal REAL,
          vat REAL,
          total REAL,
          synced INTEGER DEFAULT 0,
          header_text TEXT,
          header_text_size INTEGER DEFAULT 24,
          is_gross_price INTEGER DEFAULT 1,
          status TEXT DEFAULT 'draft',
          document_type TEXT DEFAULT 'invoice',
          created_at TEXT,
          updated_at TEXT
        )
      ''');
      // Das Lager liegt auf einem v8-Gerät längst da – seit v5. Es gehört
      // in die Ausgangslage, weil die Kette bis heute weiterläuft: der
      // Schritt auf v10 rüstet an `stock_movements` zwei Spalten nach und
      // bräche ohne die Tabelle ab, mitten in der Migration.
      await db.execute(DatabaseService.stockItemsTableSql);
      await db.execute(stockMovementsV9Sql);
      // Die Eimer aus demselben Grund: der Schritt auf v12 rüstet an
      // `honey_buckets` die Herkunft nach.
      await db.execute(honeyBucketsV11Sql);
      return db;
    }

    /// Ausgeschrieben, nicht aus `DatabaseService.orderColumns` gelesen:
    /// sonst schrumpft die Erwartung mit dem Fehler mit. Nimmt man die
    /// Spalte dort weg, prüfte der Test nur noch die eine übrige — und
    /// bliebe grün, während das Gerät ohne `source_id` dasteht.
    const erwartet = {'delivery_date', 'source_id'};

    test('migriert werden genau diese zwei Spalten', () {
      expect(DatabaseService.orderColumns.keys.toSet(), erwartet,
          reason: 'Liste im Code und Erwartung im Test dürfen nicht '
              'auseinanderlaufen');
    });

    Future<Set<String>> spalten(Database db) async {
      final reihen = await db.rawQuery('PRAGMA table_info(invoices)');
      return reihen.map((r) => r['name'] as String).toSet();
    }

    test('die zwei Spalten fehlen vorher und sind nachher da', () async {
      final db = await alteDb();
      final vorher = await spalten(db);
      for (final spalte in erwartet) {
        expect(vorher, isNot(contains(spalte)));
      }

      await DatabaseService.addOrderColumns(db);

      expect(await spalten(db), containsAll(erwartet));
    });

    test('bestehende Rechnungen überleben den Schritt', () async {
      final db = await alteDb();
      await db.insert('invoices', {
        'id': 'alt-1',
        'invoice_number': 'RE-2025-012',
        'company_id': 'firma-1',
        'customer_id': 'kunde-1',
        'date': '2025-07-01T00:00:00.000',
        'payment_terms': 14,
        'tax_rate': 7.0,
        'subtotal': 100.0,
        'vat': 7.0,
        'total': 107.0,
        'synced': 0,
        'status': 'paid',
        'document_type': 'invoice',
        'created_at': '2025-07-01T09:00:00.000',
      });

      await DatabaseService.addOrderColumns(db);

      final reihe = (await db.query('invoices', where: 'id = ?',
              whereArgs: ['alt-1']))
          .single;
      expect(reihe['invoice_number'], 'RE-2025-012');
      expect(reihe['total'], 107.0);
      expect(reihe['status'], 'paid');
      // Erst nachsehen, dass die Spalten da sind: ein fehlender
      // Schlüssel liest sich aus der Zeile genauso wie ein leerer Wert,
      // `isNull` allein wäre also auch ohne Migration grün.
      expect(reihe.keys, containsAll(erwartet));
      expect(reihe['delivery_date'], isNull,
          reason: 'eine alte Rechnung hat keinen Liefertermin');
      expect(reihe['source_id'], isNull);
      // Und lesbar bleibt sie auch.
      expect(InvoiceModel.fromMap(reihe).invoiceNumber, 'RE-2025-012');
    });

    test('zweimal ausgeführt tut es nichts Schlimmes', () async {
      final db = await alteDb();
      await DatabaseService.addOrderColumns(db);
      await DatabaseService.addOrderColumns(db);
      expect(await spalten(db), containsAll(erwartet));
    });

    test('der ganze Weg von v8 bis heute', () async {
      final db = await alteDb();
      // `upgradeForTests` läuft alle Schritte, die ein Gerät mit v8 geht –
      // nicht nur den auf v9. Dass das hier mitgeprüft wird, hat einen
      // Grund: ein später angehängter Schritt, der über eine Tabelle
      // stolpert, die in dieser Ausgangslage fehlt, lässt die Migration
      // auf dem Gerät abbrechen. Dann wäre auch `source_id` nicht da,
      // obwohl der Schritt davor sauber ist.
      await DatabaseService().upgradeForTests(db, 8);

      expect(await spalten(db), containsAll(erwartet));
      final tabellen = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table'");
      expect(tabellen.map((r) => r['name']), contains('purchases'),
          reason: 'der Schritt auf v10 muss auch gelaufen sein');
      // Der Schritt auf v11 legte `bottling_rules` an; v17 hat daraus
      // `booking_rules` gemacht. Wer von v8 kommt, landet direkt in der
      // neuen Form – die alte Tabelle darf danach nicht mehr dastehen.
      expect(tabellen.map((r) => r['name']), contains('booking_rules'),
          reason: 'und der auf v11, in der Form von v17');
      expect(tabellen.map((r) => r['name']), isNot(contains('bottling_rules')),
          reason: 'die alte Tabelle ist weg');
      final eimerSpalten =
          (await db.rawQuery('PRAGMA table_info(honey_buckets)'))
              .map((r) => r['name'])
              .toSet();
      expect(eimerSpalten, containsAll(['origin', 'origin_name', 'beekeeper']),
          reason: 'und der auf v12');
      expect(tabellen.map((r) => r['name']),
          containsAll(['orders', 'order_items']),
          reason: 'und der auf v13 – der Merkzettel');
    });
  });

  // Fremdschlüssel sind in dieser App aus, `ON DELETE CASCADE` feuert also
  // nie. Was beim Löschen mitgeht, muss von Hand mitgehen – und genau das
  // steht hier.
  group('Eine gelöschte Rechnung nimmt ihre Mahnungen mit', () {
    Future<void> mahnung(String id, String zuRechnung) =>
        datenbank.insertReminder(PaymentReminderModel(
          id: id,
          invoiceId: zuRechnung,
          stage: DunningStage.reminder,
          sentAt: DateTime(2026, 12, 1),
          route: DunningRoute.mail,
          createdAt: DateTime(2026, 12, 1),
        ));

    test('die eigenen gehen mit, die der anderen bleiben', () async {
      await frischeDb();
      await datenbank.insertInvoice(dokument(
          id: 're-1', nummer: 'RE-2026-001', typ: 'invoice', stand: 'sent'));
      await datenbank.insertInvoice(dokument(
          id: 're-2', nummer: 'RE-2026-002', typ: 'invoice', stand: 'sent'));
      await mahnung('m1', 're-1');
      await mahnung('m2', 're-2');

      await datenbank.deleteInvoice('re-1');

      final uebrig = await datenbank.getAllReminders();
      expect(uebrig.map((m) => m.id), ['m2'],
          reason: 'sonst bliebe eine Mahnung zu einer Rechnung stehen, die '
              'es nicht mehr gibt – und die Liste läse sie jedes Mal mit');
    });

    test('eine Stufe zurücknehmen trifft nur diese eine', () async {
      await frischeDb();
      await datenbank.insertInvoice(dokument(
          id: 're-1', nummer: 'RE-2026-001', typ: 'invoice', stand: 'sent'));
      await mahnung('m1', 're-1');
      await mahnung('m2', 're-1');

      await datenbank.deleteReminder('m1');

      final uebrig = await datenbank.getAllReminders();
      expect(uebrig.map((m) => m.id), ['m2'],
          reason: 'zwei Stufen an derselben Rechnung: zurückgenommen wird '
              'die angetippte, nicht der ganze Verlauf');
    });
  });
}
