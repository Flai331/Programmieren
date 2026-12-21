import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/harvest_year_service.dart';
import 'package:beebrain/services/pdf_harvest_service.dart';
import 'package:beebrain/services/pdf_hive_service.dart';
import 'package:beebrain/services/pdf_letter_service.dart';
import 'package:beebrain/services/pdf_pack_list_service.dart';
import 'package:beebrain/services/pdf_service.dart';
import 'package:beebrain/services/pdf_travel_log_service.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

/// Rauchtest für alle sechs PDF-Dienste.
///
/// Die Fehlerklasse, die am Gerät teuer ist: „beim Drucken stürzt die App
/// ab". Jeder Dienst wird mit einem vollständigen Satz Daten aufgerufen, das
/// Dokument gespeichert, und die Bytes müssen mit `%PDF` beginnen. Fällt ein
/// Dienst schon beim Aufbau — ein fehlendes Feld, eine Schrift, die nicht
/// geladen werden kann — bricht der Test, bevor es jemand am Stand merkt.
///
/// Der Inhalt wird nicht geprüft; das Blatt sieht man am Ausdruck.
void main() {
  // Für rootBundle: die Schriften kommen aus dem Asset-Bündel.
  TestWidgetsFlutterBinding.ensureInitialized();

  const uuid = Uuid();
  final jetzt = DateTime(2026, 7, 1, 9, 30);

  /// Prüft, dass [bytes] ein echtes PDF sind: nicht leer, mit `%PDF` am
  /// Anfang.
  void erwarteGueltigesPdf(List<int> bytes) {
    expect(bytes, isNotEmpty, reason: 'Das PDF ist leer.');
    expect(bytes.length, greaterThan(4));
    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
  }

  // ── Testdaten ──────────────────────────────────────────────────

  final firma = CompanyModel(
    id: uuid.v4(),
    name: 'Testimkerei Musterhof',
    email: 'test@example.invalid',
    street: 'Musterweg 1',
    city: 'Musterstadt',
    zipcode: '12345',
    phone: '0000 000000',
    createdAt: jetzt,
  );

  final kunde = CustomerModel(
    id: uuid.v4(),
    name: 'Erika Beispiel',
    street: 'Beispielgasse 2',
    city: 'Beispielstadt',
    zipcode: '54321',
    createdAt: jetzt,
  );

  final gestaltung = DesignSettingsModel(
    id: uuid.v4(),
    companyId: firma.id,
    createdAt: jetzt,
  );

  InvoiceModel rechnung({String documentType = 'invoice'}) => InvoiceModel(
        id: uuid.v4(),
        invoiceNumber: 'TEST-2026-001',
        companyId: firma.id,
        customerId: kunde.id,
        date: jetzt,
        paymentTerms: 14,
        taxRate: 7,
        subtotal: 100,
        vat: 7,
        total: 107,
        createdAt: jetzt,
        documentType: documentType,
      );

  InvoiceItemModel posten(String invoiceId) => InvoiceItemModel(
        id: uuid.v4(),
        invoiceId: invoiceId,
        description: 'Testhonig 500 g',
        quantity: 2,
        unit: 'Stück',
        price: 50,
        taxRate: 7,
        createdAt: jetzt,
      );

  final volk = HiveModel(
    id: uuid.v4(),
    number: 1,
    qrId: 'TEST-QR-0001',
    location: 'Heidkamp',
    position: 'Reihe 2',
    createdAt: jetzt,
  );

  HiveActionModel ernte(String hiveId, double kilo) => HiveActionModel(
        id: uuid.v4(),
        hiveId: hiveId,
        date: jetzt,
        type: HiveActionTypes.harvest,
        amount: kilo,
        unit: 'kg',
        createdAt: jetzt,
      );

  final brief = LetterModel(
    id: uuid.v4(),
    companyId: firma.id,
    customerId: kunde.id,
    subject: 'Testbetreff',
    salutation: 'Sehr geehrte Damen und Herren,',
    body: 'Dies ist ein Testtext für den Briefdienst.',
    closing: 'Mit freundlichen Grüßen',
    signerName: 'Klaas Test',
    recipientName: 'Erika Beispiel',
    recipientStreet: 'Beispielgasse 2',
    recipientCity: '54321 Beispielstadt',
    createdAt: jetzt,
  );

  final packliste = [
    StockCoverage(
      entry: const PackListEntry(
        item: PackItem('Rauchgerät', unit: null),
      ),
    ),
    StockCoverage(
      entry: const PackListEntry(
        item: PackItem('Zucker', perHive: 1, unit: 'kg'),
        quantity: 3,
      ),
    ),
  ];

  final bewegung = MoveEntry(
    hive: volk,
    action: HiveActionModel(
      id: uuid.v4(),
      hiveId: volk.id,
      date: jetzt,
      type: HiveActionTypes.moved,
      createdAt: jetzt,
    ),
    from: const MovePlace(location: 'Zuhause', position: 'Reihe 1', number: 3),
    to: const MovePlace(location: 'Heidkamp', position: 'Reihe 2', number: 1),
  );

  final ernteJahr = HarvestYear(
    year: 2026,
    rows: [
      HarvestRow(hive: volk, harvests: [ernte(volk.id, 12.5)]),
    ],
    apiaries: const [
      HarvestApiaryRow(
        apiary: 'Heidkamp',
        kg: 12.5,
        hiveCount: 1,
        times: 1,
      ),
    ],
    unknownApiaryKg: 0,
    otherUnitCount: 0,
    withoutAmountCount: 0,
  );

  // ── Tests ──────────────────────────────────────────────────────

  group('Rechnungs-PDF', () {
    test('die Rechnung wird zu einem gültigen PDF', () async {
      final rech = rechnung();
      final doc = await PdfService().generateInvoicePdf(
        invoice: rech,
        company: firma,
        customer: kunde,
        items: [posten(rech.id)],
        designSettings: gestaltung,
      );
      erwarteGueltigesPdf(await doc.save());
    });

    test('das Angebot und die Bestellung werden zu gültigen PDFs', () async {
      for (final art in ['quote', 'order']) {
        final rech = rechnung(documentType: art);
        final doc = await PdfService().generateInvoicePdf(
          invoice: rech,
          company: firma,
          customer: kunde,
          items: [posten(rech.id)],
          designSettings: gestaltung,
        );
        erwarteGueltigesPdf(await doc.save());
      }
    });

    test('eine Rechnung ohne Posten wirft nicht', () async {
      final rech = rechnung();
      final doc = await PdfService().generateInvoicePdf(
        invoice: rech,
        company: firma,
        customer: kunde,
        items: const [],
        designSettings: gestaltung,
      );
      erwarteGueltigesPdf(await doc.save());
    });
  });

  group('Erntebilanz-PDF', () {
    test('die Erntebilanz wird zu einem gültigen PDF', () async {
      final doc = await PdfHarvestService().build(
        year: ernteJahr,
        company: firma,
        printedAt: jetzt,
      );
      erwarteGueltigesPdf(await doc.save());
    });

    test('ein Jahr ohne Ernte wirft nicht', () async {
      final doc = await PdfHarvestService().build(
        year: const HarvestYear(
          year: 2026,
          rows: [],
          apiaries: [],
          unknownApiaryKg: 0,
          otherUnitCount: 0,
          withoutAmountCount: 0,
        ),
        printedAt: jetzt,
      );
      erwarteGueltigesPdf(await doc.save());
    });
  });

  group('Stockkarte-PDF', () {
    test('die Stockkarte wird zu einem gültigen PDF', () async {
      final doc = await PdfHiveService().generateStockkartePdf(
        hive: volk,
        actions: [ernte(volk.id, 12.5)],
      );
      erwarteGueltigesPdf(await doc.save());
    });

    test('ein Volk ohne Verlauf wirft nicht', () async {
      final doc = await PdfHiveService().generateStockkartePdf(hive: volk);
      erwarteGueltigesPdf(await doc.save());
    });
  });

  group('Brief-PDF', () {
    test('der Brief wird zu einem gültigen PDF', () async {
      final doc = await PdfLetterService().generateLetterPdf(
        letter: brief,
        company: firma,
      );
      erwarteGueltigesPdf(await doc.save());
    });

    test('ein Brief ohne Firma wirft nicht', () async {
      final doc = await PdfLetterService().generateLetterPdf(
        letter: brief,
        company: null,
      );
      erwarteGueltigesPdf(await doc.save());
    });
  });

  group('Packlisten-PDF', () {
    test('die Packliste wird zu einem gültigen PDF', () async {
      final doc = await PdfPackListService().build(
        title: 'Frühjahrsdurchsicht',
        subtitle: 'Für 1 Volk',
        coverage: packliste,
        chores: const [],
        packed: const {},
        company: firma,
        printedAt: jetzt,
      );
      erwarteGueltigesPdf(await doc.save());
    });

    test('eine leere Packliste wirft nicht', () async {
      final doc = await PdfPackListService().build(
        title: 'Leer',
        subtitle: 'Nichts zu tun',
        coverage: const [],
        printedAt: jetzt,
      );
      erwarteGueltigesPdf(await doc.save());
    });
  });

  group('Wanderbuch-PDF', () {
    test('das Wanderbuch wird zu einem gültigen PDF', () async {
      final doc = await PdfTravelLogService().build(
        entries: [bewegung],
        company: firma,
        header: 'Registriernummer: ',
        filter: '2026 · Heidkamp',
        printedAt: jetzt,
      );
      erwarteGueltigesPdf(await doc.save());
    });

    test('ein leeres Wanderbuch wirft nicht', () async {
      final doc = await PdfTravelLogService().build(
        entries: const [],
        printedAt: jetzt,
      );
      erwarteGueltigesPdf(await doc.save());
    });
  });
}
