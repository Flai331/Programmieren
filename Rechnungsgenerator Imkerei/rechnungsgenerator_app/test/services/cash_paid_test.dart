import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/document_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Haken „bar bezahlt" an einer Rechnung.
///
/// Zwei Richtungen: Der Haken setzt den Stand auf „bezahlt" (über
/// [DocumentService.withCashPaid]), und ein Stand, der nicht mehr „bezahlt"
/// ist, nimmt den Haken wieder weg (in
/// [DatabaseService.updateInvoiceStatus]). Dazwischen darf nichts stehen,
/// das wie „Bar bezahlt" aussieht und in der Liste „Entwurf" heißt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = DatabaseService();
  final jetzt = DateTime(2026, 12, 11, 9);

  InvoiceModel beleg({
    String status = 'sent',
    bool cashPaid = false,
    String typ = 'invoice',
  }) => InvoiceModel(
    id: 'r-1',
    invoiceNumber: 'RE-2026-001',
    companyId: 'firma-1',
    customerId: 'kunde-1',
    date: jetzt,
    paymentTerms: 14,
    taxRate: 7,
    subtotal: 100,
    vat: 7,
    total: 107,
    createdAt: jetzt,
    status: status,
    cashPaid: cashPaid,
    documentType: typ,
  );

  group('DocumentService.withCashPaid', () {
    test('Haken setzen setzt den Stand auf „paid"', () {
      final ergebnis = DocumentService.withCashPaid(beleg(), true);

      expect(ergebnis.cashPaid, isTrue);
      expect(ergebnis.status, 'paid');
    });

    test('Haken setzen auf einer bezahlten Rechnung bleibt bezahlt', () {
      final ergebnis = DocumentService.withCashPaid(
        beleg(status: 'paid'),
        true,
      );

      expect(ergebnis.cashPaid, isTrue);
      expect(ergebnis.status, 'paid');
    });

    test(
      'Haken wegnehmen lässt den Stand, wie er war – „sent" bleibt „sent"',
      () {
        final ergebnis = DocumentService.withCashPaid(
          beleg(status: 'sent', cashPaid: true),
          false,
        );

        expect(ergebnis.cashPaid, isFalse);
        expect(ergebnis.status, 'sent');
      },
    );

    test('Haken wegnehmen von „paid" lässt „paid" stehen', () {
      final ergebnis = DocumentService.withCashPaid(
        beleg(status: 'paid', cashPaid: true),
        false,
      );

      expect(ergebnis.cashPaid, isFalse);
      expect(ergebnis.status, 'paid');
    });

    test('Die übrigen Felder der Rechnung bleiben unangetastet', () {
      final ergebnis = DocumentService.withCashPaid(beleg(), true);

      expect(ergebnis.id, 'r-1');
      expect(ergebnis.invoiceNumber, 'RE-2026-001');
      expect(ergebnis.total, 107);
    });

    test('an einem Angebot greift der Haken nicht', () {
      // Sonst behauptete das Angebot nach dem Umwandeln, es sei schon
      // bezahlt – und der Stand „Angebot offen" wäre weg.
      final ergebnis = DocumentService.withCashPaid(
        beleg(status: 'draft', typ: 'quote'),
        true,
      );

      expect(ergebnis.cashPaid, isFalse);
      expect(ergebnis.status, 'draft');
    });

    test('an einer Bestellung greift der Haken nicht', () {
      final ergebnis = DocumentService.withCashPaid(
        beleg(status: 'open', typ: 'order'),
        true,
      );

      expect(ergebnis.cashPaid, isFalse);
      expect(ergebnis.status, 'open');
    });
  });

  group('Was auf dem Beleg steht', () {
    test('Rechnung ohne Barhaken: Bankverbindung und Frist', () {
      expect(
        DocumentService.showsBankInfo(istRechnung: true, barBezahlt: false),
        isTrue,
      );
      expect(
        DocumentService.showsCashNote(istRechnung: true, barBezahlt: false),
        isFalse,
      );
      expect(DocumentService.showsDueDate(barBezahlt: false), isTrue);
    });

    test('Rechnung mit Barhaken: der Dank statt des Kontos, keine Frist', () {
      expect(
        DocumentService.showsBankInfo(istRechnung: true, barBezahlt: true),
        isFalse,
      );
      expect(
        DocumentService.showsCashNote(istRechnung: true, barBezahlt: true),
        isTrue,
      );
      expect(DocumentService.showsDueDate(barBezahlt: true), isFalse);
    });

    test('Angebot und Bestellung zeigen weder Konto noch Dank', () {
      expect(
        DocumentService.showsBankInfo(istRechnung: false, barBezahlt: false),
        isFalse,
      );
      expect(
        DocumentService.showsCashNote(istRechnung: false, barBezahlt: false),
        isFalse,
      );
      // Auch dann nicht, wenn irgendwo doch ein Haken stünde.
      expect(
        DocumentService.showsBankInfo(istRechnung: false, barBezahlt: true),
        isFalse,
      );
      expect(
        DocumentService.showsCashNote(istRechnung: false, barBezahlt: true),
        isFalse,
      );
    });

    test('Konto und Dank sind nie beide da und nie beide weg (Rechnung)', () {
      for (final bar in [true, false]) {
        final konto = DocumentService.showsBankInfo(
          istRechnung: true,
          barBezahlt: bar,
        );
        final dank = DocumentService.showsCashNote(
          istRechnung: true,
          barBezahlt: bar,
        );
        expect(konto != dank, isTrue, reason: 'bar bezahlt: $bar');
      }
    });
  });

  group('Gegenregel in der Datenbank', () {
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

    test('updateInvoiceStatus auf „sent" nimmt den Barhaken weg', () async {
      await dienst.insertInvoice(DocumentService.withCashPaid(beleg(), true));
      expect((await dienst.getInvoice('r-1'))!.cashPaid, isTrue);

      await dienst.updateInvoiceStatus('r-1', 'sent');

      final nachher = (await dienst.getInvoice('r-1'))!;
      expect(nachher.status, 'sent');
      expect(nachher.cashPaid, isFalse);
    });

    test('updateInvoiceStatus auf „paid" lässt den Barhaken stehen', () async {
      await dienst.insertInvoice(DocumentService.withCashPaid(beleg(), true));

      await dienst.updateInvoiceStatus('r-1', 'paid');

      final nachher = (await dienst.getInvoice('r-1'))!;
      expect(nachher.status, 'paid');
      expect(nachher.cashPaid, isTrue);
    });

    test('Der Haken wird in der Zeile als 0 und 1 gespeichert', () async {
      await dienst.insertInvoice(DocumentService.withCashPaid(beleg(), true));
      final zeile = (await db.query(
        'invoices',
        where: 'id = ?',
        whereArgs: ['r-1'],
      )).single;
      expect(zeile['cash_paid'], 1);

      await dienst.updateInvoiceStatus('r-1', 'draft');

      final zeileNachher = (await db.query(
        'invoices',
        where: 'id = ?',
        whereArgs: ['r-1'],
      )).single;
      expect(zeileNachher['cash_paid'], 0);
    });
  });
}
