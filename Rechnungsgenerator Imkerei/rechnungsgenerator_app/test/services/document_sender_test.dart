import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/document_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Absenderanschrift auf dem Druck.
///
/// Die Regel: Ein abweichender Absender ersetzt Name, Straße, PLZ und Ort –
/// und sonst nichts. Konto, Steuernummer, Netzadresse und Telefon bleiben
/// die der Firma, weil das Geld auf dasselbe Konto geht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = DatabaseService();
  final jetzt = DateTime(2026, 12, 11, 9);

  CompanyModel firma() => CompanyModel(
    id: 'firma-1',
    name: 'Betrieb Hauptsitz',
    email: 'post@example.com',
    street: 'Hauptstraße 1',
    city: 'Hauptstadt',
    zipcode: '11111',
    phone: '01234 56789',
    taxId: '12/345/67890',
    website: 'https://example.com',
    accountHolder: 'Muster Konto',
    iban: 'DE00 0000 0000 0000 0000 00',
    bic: 'MUSTDEFF',
    bank: 'Musterbank',
    paypal: 'paypal@example.com',
    createdAt: jetzt,
    invoiceNumberPattern: 'RE-{YEAR}-{SEQ:3}',
  );

  SenderModel absender() => SenderModel(
    id: 's-1',
    name: 'Zweigstelle Nord',
    street: 'Dorfweg 3',
    zipcode: '26123',
    city: 'Nordstadt',
    createdAt: jetzt,
  );

  group('DocumentService.companyWithSender', () {
    test('ohne Absender kommt die Firma unverändert zurück', () {
      final f = firma();

      final ergebnis = DocumentService.companyWithSender(f, null);

      expect(identical(ergebnis, f), isTrue);
    });

    test('mit Absender werden nur Name, Straße, PLZ und Ort ersetzt', () {
      final ergebnis = DocumentService.companyWithSender(firma(), absender());

      expect(ergebnis.name, 'Zweigstelle Nord');
      expect(ergebnis.street, 'Dorfweg 3');
      expect(ergebnis.zipcode, '26123');
      expect(ergebnis.city, 'Nordstadt');
    });

    test('Konto, Steuernummer, Netz und Kontakt bleiben die der Firma', () {
      final ergebnis = DocumentService.companyWithSender(firma(), absender());

      expect(ergebnis.id, 'firma-1');
      expect(ergebnis.taxId, '12/345/67890');
      expect(ergebnis.iban, 'DE00 0000 0000 0000 0000 00');
      expect(ergebnis.bic, 'MUSTDEFF');
      expect(ergebnis.bank, 'Musterbank');
      expect(ergebnis.accountHolder, 'Muster Konto');
      expect(ergebnis.paypal, 'paypal@example.com');
      expect(ergebnis.phone, '01234 56789');
      expect(ergebnis.email, 'post@example.com');
      expect(ergebnis.website, 'https://example.com');
      expect(ergebnis.invoiceNumberPattern, 'RE-{YEAR}-{SEQ:3}');
    });
  });

  group('DocumentService.printedCompany', () {
    late Database db;

    setUp(() async {
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, singleInstance: false),
      );
      await dienst.createSchemaForTests(db);
      dienst.databaseForTests = db;
      await dienst.insertSender(absender());
    });

    tearDown(() async {
      dienst.databaseForTests = null;
      await db.close();
    });

    test('mit senderId == null kommt die Firma unverändert zurück', () async {
      final f = firma();

      final ergebnis = await DocumentService().printedCompany(null, f);

      expect(identical(ergebnis, f), isTrue);
    });

    test('mit firma == null kommt null zurück', () async {
      final ergebnis = await DocumentService().printedCompany('s-1', null);

      expect(ergebnis, isNull);
    });

    test(
      'lädt den Absender aus der Datenbank und wendet die Regel an',
      () async {
        final ergebnis = await DocumentService().printedCompany('s-1', firma());

        expect(ergebnis!.name, 'Zweigstelle Nord');
        expect(ergebnis.city, 'Nordstadt');
        expect(ergebnis.iban, 'DE00 0000 0000 0000 0000 00');
      },
    );

    test('ein Absender, der nicht mehr in der Liste steht, lässt die Firma '
        'unverändert', () async {
      final f = firma();

      final ergebnis = await DocumentService().printedCompany('gelöscht', f);

      expect(ergebnis!.name, 'Betrieb Hauptsitz');
      expect(ergebnis.street, 'Hauptstraße 1');
    });
  });
}
