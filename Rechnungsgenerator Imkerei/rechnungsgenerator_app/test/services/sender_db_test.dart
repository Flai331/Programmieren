import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Absenderliste in der Datenbank: anlegen, lesen, ändern, zählen,
/// löschen.
///
/// Beim Löschen steht der Kernpunkt: Fremdschlüssel sind in dieser App aus,
/// das Lösen der Spuren an Rechnung und Brief passiert von Hand. Der Beleg
/// selbst bleibt – nur die Kennung des Absenders geht weg.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = DatabaseService();
  final jetzt = DateTime(2026, 12, 11, 9);

  late Database db;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1, singleInstance: false),
    );
    await dienst.createSchemaForTests(db);
    dienst.databaseForTests = db;
  });

  tearDown(() async {
    dienst.databaseForTests = null;
    await db.close();
  });

  SenderModel absender(String id, {String name = 'Zweigstelle'}) => SenderModel(
    id: id,
    name: name,
    street: 'Dorfweg 3',
    zipcode: '26123',
    city: 'Musterstadt',
    createdAt: jetzt,
  );

  InvoiceModel rechnung(String id, {String? senderId}) => InvoiceModel(
    id: id,
    invoiceNumber: id,
    companyId: 'firma-1',
    customerId: 'kunde-1',
    date: jetzt,
    paymentTerms: 14,
    taxRate: 7,
    subtotal: 100,
    vat: 7,
    total: 107,
    createdAt: jetzt,
    senderId: senderId,
  );

  LetterModel brief(String id, {String? senderId}) =>
      LetterModel(id: id, senderId: senderId, createdAt: jetzt);

  group('Absender anlegen und lesen', () {
    test(
      'insertSender und getSender geben denselben Absender zurück',
      () async {
        await dienst.insertSender(absender('s-1', name: 'Nord'));

        final gefunden = await dienst.getSender('s-1');

        expect(gefunden, isNotNull);
        expect(gefunden!.name, 'Nord');
        expect(gefunden.street, 'Dorfweg 3');
        expect(gefunden.zipcode, '26123');
        expect(gefunden.city, 'Musterstadt');
      },
    );

    test('getSender für eine unbekannte Kennung ist null', () async {
      expect(await dienst.getSender('gibt-es-nicht'), isNull);
    });

    test('updateSender ändert die Anschrift, die Kennung bleibt', () async {
      await dienst.insertSender(absender('s-1', name: 'Nord'));

      await dienst.updateSender(
        absender('s-1', name: 'Süd').copyWith(
          city: 'Neustadt',
          updatedAt: jetzt.add(const Duration(days: 1)),
        ),
      );

      final geaendert = await dienst.getSender('s-1');
      expect(geaendert!.id, 's-1');
      expect(geaendert.name, 'Süd');
      expect(geaendert.city, 'Neustadt');
      expect(geaendert.updatedAt, isNotNull);
    });

    test('getAllSenders sortiert nach Namen', () async {
      await dienst.insertSender(absender('s-1', name: 'Zeta'));
      await dienst.insertSender(absender('s-2', name: 'Alpha'));
      await dienst.insertSender(absender('s-3', name: 'Mitte'));

      final alle = await dienst.getAllSenders();

      expect(alle.map((s) => s.name).toList(), ['Alpha', 'Mitte', 'Zeta']);
    });
  });

  group('Belege zählen', () {
    test(
      'countDocumentsForSender zählt Rechnungen und Briefe zusammen',
      () async {
        await dienst.insertSender(absender('s-1'));
        await dienst.insertSender(absender('s-2'));
        await dienst.insertInvoice(rechnung('r-1', senderId: 's-1'));
        await dienst.insertInvoice(rechnung('r-2', senderId: 's-1'));
        await dienst.insertLetter(brief('b-1', senderId: 's-1'));
        // Ohne Absender und mit einem anderen – beide nicht mitzählen.
        await dienst.insertInvoice(rechnung('r-3'));
        await dienst.insertInvoice(rechnung('r-4', senderId: 's-2'));
        await dienst.insertLetter(brief('b-2'));

        expect(await dienst.countDocumentsForSender('s-1'), 3);
        expect(await dienst.countDocumentsForSender('s-2'), 1);
      },
    );

    test(
      'countDocumentsForSender ist 0 für einen unbenutzten Absender',
      () async {
        await dienst.insertSender(absender('s-1'));

        expect(await dienst.countDocumentsForSender('s-1'), 0);
      },
    );
  });

  group('Absender löschen', () {
    test('deleteSender entfernt den Absender und löst die Spur an Rechnung '
        'und Brief, die Belege bleiben', () async {
      await dienst.insertSender(absender('s-1'));
      await dienst.insertSender(absender('s-2'));
      await dienst.insertInvoice(rechnung('r-1', senderId: 's-1'));
      await dienst.insertLetter(brief('b-1', senderId: 's-1'));
      await dienst.insertInvoice(rechnung('r-2', senderId: 's-2'));

      await dienst.deleteSender('s-1');

      expect(await dienst.getSender('s-1'), isNull);
      final rechnungEins = await dienst.getInvoice('r-1');
      expect(rechnungEins, isNotNull, reason: 'Der Beleg muss bleiben');
      expect(rechnungEins!.senderId, isNull);
      final briefEins = await dienst.getLetter('b-1');
      expect(briefEins, isNotNull, reason: 'Der Brief muss bleiben');
      expect(briefEins!.senderId, isNull);
    });

    test(
      'deleteSender rührt andere Absender und deren Belege nicht an',
      () async {
        await dienst.insertSender(absender('s-1'));
        await dienst.insertSender(absender('s-2'));
        await dienst.insertInvoice(rechnung('r-2', senderId: 's-2'));

        await dienst.deleteSender('s-1');

        expect(await dienst.getSender('s-2'), isNotNull);
        expect((await dienst.getInvoice('r-2'))!.senderId, 's-2');
        expect(await dienst.countDocumentsForSender('s-2'), 1);
      },
    );

    test('nach deleteSender zählt der Absender keine Belege mehr', () async {
      await dienst.insertSender(absender('s-1'));
      await dienst.insertInvoice(rechnung('r-1', senderId: 's-1'));
      await dienst.insertLetter(brief('b-1', senderId: 's-1'));

      await dienst.deleteSender('s-1');

      expect(await dienst.countDocumentsForSender('s-1'), 0);
    });
  });
}
