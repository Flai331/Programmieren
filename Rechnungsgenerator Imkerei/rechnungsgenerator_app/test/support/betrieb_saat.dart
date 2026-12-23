import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/utils/bucket_code.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// Säht einen Betrieb, wie er im Sommer aussieht.
///
/// Ein Imkereibetrieb Anfang Juli 2026: drei Stände, vierzehn Völker, Honig
/// aus der Ernte, offene und überfällige Rechnungen, ein paar Bestellungen,
/// Lagerbestand mit Mindestmengen und Futter.
///
/// Zwei Stellen leben davon, und darum steht sie einmal hier: der
/// Bildermacher in `tool/bildermacher/` malt darauf die Bildschirmbilder,
/// und `test/screens/alle_bildschirme_test.dart` baut darauf jeden
/// Bildschirm auf. Zwei Saaten liefen auseinander — dann zeigte das Bild
/// etwas anderes, als der Test geprüft hat.
///
/// Die echte App bleibt unberührt: Gesät wird nur in der Testdatenbank.
///
/// Die Reihenfolge folgt den Fremdschlüsseln im Kopf: erst Stände und Orte,
/// dann Völker, dann alles, was an Völkern, Honig und Kunden hängt.
Future<void> saeBetrieb(Database db, DatabaseService datenbank) async {
  const uuid = Uuid();
  final jahr = 2026;

  DateTime tag(int monat, int tag, [int stunde = 9]) =>
      DateTime(jahr, monat, tag, stunde);

  // ---------------------------------------------------------------- Firma
  const firmaId = 'firma-01';
  await datenbank.insertCompany(CompanyModel(
    id: firmaId,
    name: 'Imkerei Sonnenhang',
    email: 'info@imkerei-sonnenhang.example',
    street: 'Am Sonnenhang 12',
    city: 'Lindenbach',
    zipcode: '36100',
    phone: '06621 4001234',
    taxId: '12/345/67890',
    website: 'www.imkerei-sonnenhang.example',
    accountHolder: 'Imkerei Sonnenhang',
    iban: 'DE12 5001 0517 0648 4898 90',
    bic: 'INGDDEFFXXX',
    bank: 'Musterbank',
    createdAt: tag(1, 2),
  ));
  await datenbank.insertDesignSettings(DesignSettingsModel(
    id: 'design-01',
    companyId: firmaId,
    tableHeaderColor: '#e0a526',
    createdAt: tag(1, 2),
  ));
  await datenbank.insertSender(SenderModel(
    id: 'absender-01',
    name: 'Imkerei Sonnenhang',
    street: 'Am Sonnenhang 12',
    zipcode: '36100',
    city: 'Lindenbach',
    createdAt: tag(1, 2),
  ));
  await datenbank.insertSender(SenderModel(
    id: 'absender-02',
    name: 'Hofladen Sonnenhang',
    street: 'Dorfstraße 3',
    zipcode: '36100',
    city: 'Lindenbach',
    createdAt: tag(3, 14),
  ));

  // ----------------------------------------------------- Stände und Orte
  final staende = <String, String>{
    'stand-hausgarten': 'Hausgarten',
    'stand-raps': 'Rapsfeld Nord',
    'stand-wald': 'Waldrand',
  };
  var standReihe = 0;
  for (final eintrag in staende.entries) {
    await db.insert(
        'apiaries',
        ApiaryModel(
          id: eintrag.key,
          name: eintrag.value,
          address: eintrag.value == 'Hausgarten'
              ? 'Am Sonnenhang 12, Lindenbach'
              : 'Feldweg hinter Lindenbach',
          note: eintrag.value == 'Waldrand'
              ? 'Schattig, Linden und Akazie in Reichweite'
              : null,
          sortOrder: standReihe++,
          createdAt: tag(3, 1),
        ).toMap());
  }

  final orte = <PlaceModel>[
    PlaceModel(
        id: 'ort-keller',
        name: 'Keller',
        stores: true,
        sortOrder: 0,
        createdAt: tag(1, 2)),
    PlaceModel(
        id: 'ort-schuppen',
        name: 'Schuppen',
        stores: true,
        sortOrder: 1,
        createdAt: tag(1, 2)),
    PlaceModel(
        id: 'ort-honiglager',
        name: 'Honiglager',
        stores: true,
        sortOrder: 2,
        createdAt: tag(1, 2)),
  ];
  for (final ort in orte) {
    await db.insert('places', ort.toMap());
  }

  // ------------------------------------------------------------- Völker
  // (Nummer, Art, Stand, Aufstellungsort, Stand-Name für `location`)
  final voelker = <_Volk>[
    _Volk(1, HiveKinds.production, 'Hausgarten', 'Reihe 1 · Platz 1'),
    _Volk(2, HiveKinds.production, 'Hausgarten', 'Reihe 1 · Platz 2'),
    _Volk(3, HiveKinds.production, 'Hausgarten', 'Reihe 1 · Platz 3'),
    _Volk(4, HiveKinds.nucleus, 'Hausgarten', 'Reihe 2 · Platz 1'),
    _Volk(5, HiveKinds.miniplus, 'Hausgarten', 'Reihe 2 · Platz 2'),
    _Volk(6, HiveKinds.production, 'Rapsfeld Nord', 'Platz 1'),
    _Volk(7, HiveKinds.production, 'Rapsfeld Nord', 'Platz 2'),
    _Volk(8, HiveKinds.swarm, 'Rapsfeld Nord', 'Platz 3'),
    _Volk(9, HiveKinds.nucleus, 'Rapsfeld Nord', 'Platz 4'),
    _Volk(10, HiveKinds.production, 'Rapsfeld Nord', 'Platz 5'),
    _Volk(11, HiveKinds.production, 'Waldrand', 'Reihe A · Platz 1'),
    _Volk(12, HiveKinds.miniplus, 'Waldrand', 'Reihe A · Platz 2'),
    _Volk(13, HiveKinds.swarm, 'Waldrand', 'Reihe B · Platz 1'),
    _Volk(14, HiveKinds.production, 'Waldrand', 'Reihe B · Platz 2'),
  ];
  for (final v in voelker) {
    await datenbank.insertHive(HiveModel(
      id: 'volk-${v.nummer.toString().padLeft(2, '0')}',
      number: v.nummer,
      name: null,
      kind: v.art,
      qrId: 'BB-${v.nummer.toString().padLeft(3, '0')}',
      queenYear: v.nummer % 3 == 0 ? 2024 : 2025,
      queenOrigin: v.nummer % 2 == 0 ? 'Zucht Hof' : 'Kauf',
      location: v.stand,
      position: v.platz,
      notes: v.nummer == 8 ? 'Schwarm im Mai eingefangen' : null,
      createdAt: tag(3, 20),
    ));
  }

  String volkId(int nummer) => 'volk-${nummer.toString().padLeft(2, '0')}';

  // ----------------------------------------------- Maßnahmen an den Völkern
  // Durchsichten, Fütterung, Wiegen und Behandlung der letzten Wochen.
  Future<void> aktion(HiveActionModel a) async {
    await datenbank.insertHiveAction(a);
  }

  for (final v in voelker) {
    final id = volkId(v.nummer);
    // Frühjahrsdurchsicht Anfang Mai.
    await aktion(HiveActionModel(
      id: uuid.v4(),
      hiveId: id,
      date: tag(5, 4),
      type: HiveActionTypes.inspection,
      broodFrames: 6 + v.nummer % 3,
      beeFrames: 7 + v.nummer % 3,
      temper: 4,
      queenSeen: true,
      swarmCells: v.nummer == 8,
      note: v.nummer == 8 ? 'Weiselzellen, Schwarmstimmung' : null,
      createdAt: tag(5, 4),
    ));
    // Durchsicht Mitte Juni.
    await aktion(HiveActionModel(
      id: uuid.v4(),
      hiveId: id,
      date: tag(6, 15),
      type: HiveActionTypes.inspection,
      broodFrames: 8 + v.nummer % 2,
      beeFrames: 9 + v.nummer % 2,
      temper: 5,
      queenSeen: v.nummer != 13,
      note: v.nummer == 13 ? 'Königin nicht gesehen, Eier vorhanden' : null,
      createdAt: tag(6, 15),
    ));
    // Wiegen am 1. Juli, für den Futterbedarf.
    await aktion(HiveActionModel(
      id: uuid.v4(),
      hiveId: id,
      date: tag(7, 1),
      type: HiveActionTypes.weighing,
      amount: 28.0 + v.nummer * 0.7,
      unit: 'kg',
      createdAt: tag(7, 1),
    ));
    // Fütterung nach dem Wiegen bei den schwächeren Völkern.
    if (v.nummer % 3 != 1) {
      await aktion(HiveActionModel(
        id: uuid.v4(),
        hiveId: id,
        date: tag(7, 2),
        type: HiveActionTypes.feeding,
        amount: 2.0,
        unit: 'kg',
        createdAt: tag(7, 2),
      ));
    }
  }

  // Varroabehandlung im Juli an allen Wirtschaftsvölkern, Ableger zuerst.
  for (final v in voelker.where((v) => v.art != HiveKinds.swarm)) {
    await aktion(HiveActionModel(
      id: uuid.v4(),
      hiveId: volkId(v.nummer),
      date: tag(7, 6),
      type: HiveActionTypes.varroa,
      treatment: 'Oxalsäure',
      createdAt: tag(7, 6),
    ));
  }

  // Honigernte im Rapsfeld-Stand und am Waldrand.
  for (final nummer in const [6, 7, 10, 11, 14]) {
    await aktion(HiveActionModel(
      id: uuid.v4(),
      hiveId: volkId(nummer),
      date: tag(6, 22),
      type: HiveActionTypes.harvest,
      framesTaken: 5 + nummer % 3,
      createdAt: tag(6, 22),
    ));
  }

  // ------------------------------------------------------------- Honig
  // Eimer: (Sorte, Nummer, Ernte-Tag, Füllung kg, Eimergröße, Zustand, Ort)
  final eimer = <_Eimer>[
    _Eimer('SO', 1, tag(6, 25), 22.5, 25, HoneyStates.extracted, 'Keller', 1),
    _Eimer('SO', 2, tag(6, 25), 0, 25, HoneyStates.empty, 'Keller', 2),
    _Eimer('RA', 3, tag(6, 2), 14.0, 25, HoneyStates.stirred, 'Honiglager', 1),
    _Eimer('RA', 4, tag(6, 2), 24.0, 25, HoneyStates.readyToBottle,
        'Honiglager', 2),
    _Eimer('LI', 5, tag(7, 1), 18.5, 25, HoneyStates.extracted, 'Honiglager',
        3),
    _Eimer('AK', 6, tag(6, 12), 9.0, 15, HoneyStates.seeded, 'Honiglager', 4),
    _Eimer('WA', 7, tag(7, 3), 25.0, 25, HoneyStates.extracted, 'Schuppen', 1),
    _Eimer('SO', 8, tag(7, 4), 12.0, 25, HoneyStates.extracted, 'Keller', 3),
  ];
  for (final e in eimer) {
    final nummer = e.nummer;
    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'eimer-${nummer.toString().padLeft(2, '0')}',
      code: BucketCode.format(e.sorte, nummer, jahr),
      number: nummer,
      variety: e.sorte,
      varietyName: HoneyVarieties.labelOf(e.sorte),
      origin: HoneyOrigins.extracted,
      originName: 'Eigene Ernte',
      harvestDate: e.ernte,
      bucketSizeKg: e.groesse,
      filledKg: e.kg,
      waterContent: 17.6,
      state: e.zustand,
      location: e.ort,
      placeNumber: e.platz,
      note: e.nummer == 3 ? 'Rührt sich schon an' : null,
      createdAt: e.ernte,
    ));
  }

  // Abgefüllte Gläser aus dem Sommerhonig: ein Eimer ist schon angebrochen.
  await datenbank.insertHoneyEvent(HoneyBucketEventModel(
    id: uuid.v4(),
    bucketId: 'eimer-01',
    date: tag(7, 5),
    kind: HoneyEventKinds.withdrawal,
    removedKg: 2.5,
    jarCount: 5,
    note: 'Fünf Gläser à 500 g',
    createdAt: tag(7, 5),
  ));
  await datenbank.insertHoneyEvent(HoneyBucketEventModel(
    id: uuid.v4(),
    bucketId: 'eimer-02',
    date: tag(7, 4),
    kind: HoneyEventKinds.bottling,
    removedKg: 25,
    jarCount: 50,
    note: 'Ganz abgefüllt',
    createdAt: tag(7, 4),
  ));

  // ------------------------------------------------------------ Kunden
  final kunden = <CustomerModel>[
    CustomerModel(
      id: 'kunde-01',
      customerNumber: 1001,
      name: 'Familie Berger',
      street: 'Lindenstraße 8',
      city: 'Lindenbach',
      zipcode: '36100',
      phone: '06621 7788',
      email: 'berger@example.com',
      createdAt: tag(1, 10),
    ),
    CustomerModel(
      id: 'kunde-02',
      customerNumber: 1002,
      name: 'Hofladen Am Markt',
      street: 'Marktplatz 2',
      city: 'Fulda',
      zipcode: '36037',
      email: 'einkauf@hofladen-markt.example.com',
      createdAt: tag(2, 3),
    ),
    CustomerModel(
      id: 'kunde-03',
      customerNumber: 1003,
      name: 'Dr. Karin Weidner',
      street: 'Bergweg 14',
      city: 'Hünfeld',
      zipcode: '36088',
      phone: '06652 3345',
      createdAt: tag(2, 20),
    ),
    CustomerModel(
      id: 'kunde-04',
      customerNumber: 1004,
      name: 'Gasthaus Zur Linde',
      street: 'Hauptstraße 40',
      city: 'Lindenbach',
      zipcode: '36100',
      phone: '06621 9012',
      email: 'kueche@zur-linde.example.com',
      createdAt: tag(3, 1),
    ),
    CustomerModel(
      id: 'kunde-05',
      customerNumber: 1005,
      name: 'Thomas Ehrlich',
      street: 'Feldweg 5',
      city: 'Lindenbach',
      zipcode: '36100',
      createdAt: tag(4, 9),
    ),
    CustomerModel(
      id: 'kunde-06',
      customerNumber: 1006,
      name: 'Bäckerei Kraus',
      street: 'Bahnhofstraße 21',
      city: 'Fulda',
      zipcode: '36037',
      phone: '0661 55667',
      email: 'info@baeckerei-kraus.example.com',
      createdAt: tag(4, 22),
    ),
  ];
  for (final k in kunden) {
    await datenbank.insertCustomer(k);
  }

  // ----------------------------------------------- Artikel (Preise brutto)
  final artikel = <InvoiceItemModel>[
    InvoiceItemModel(
      id: 'artikel-honig-500',
      invoiceId: 'katalog',
      description: 'Blütenhonig 500 g',
      quantity: 1,
      unit: 'Glas',
      price: 8.50,
      taxRate: 7,
      createdAt: tag(1, 2),
    ),
    InvoiceItemModel(
      id: 'artikel-honig-250',
      invoiceId: 'katalog',
      description: 'Blütenhonig 250 g',
      quantity: 1,
      unit: 'Glas',
      price: 4.80,
      taxRate: 7,
      createdAt: tag(1, 2),
    ),
    InvoiceItemModel(
      id: 'artikel-met',
      invoiceId: 'katalog',
      description: 'Met 0,5 l',
      quantity: 1,
      unit: 'Flasche',
      price: 13.90,
      taxRate: 7,
      createdAt: tag(1, 2),
    ),
    InvoiceItemModel(
      id: 'artikel-kerze',
      invoiceId: 'katalog',
      description: 'Wachskerze, handgezogen',
      quantity: 1,
      unit: 'Stk',
      price: 6.50,
      taxRate: 19,
      createdAt: tag(1, 2),
    ),
  ];
  for (final a in artikel) {
    await datenbank.insertArticle(a);
  }

  // ------------------------------------------------- Rechnungswesen
  // Gesamtbetrag brutto aus den Positionen; Netto und MwSt daraus abgeleitet.
  Future<void> beleg({
    required String id,
    required String nummer,
    required String kunde,
    required DateTime datum,
    required String art,
    required String status,
    required List<(String, double, double)> posten,
    int zahlungsziel = 14,
    String? senderId,
    String? quelle,
  }) async {
    final brutto = posten.fold<double>(0, (s, p) => s + p.$2 * p.$3);
    const satz = 7.0;
    final netto = brutto / (1 + satz / 100);
    await datenbank.insertInvoice(InvoiceModel(
      id: id,
      invoiceNumber: nummer,
      companyId: firmaId,
      customerId: kunde,
      date: datum,
      paymentTerms: zahlungsziel,
      taxRate: satz,
      subtotal: double.parse(netto.toStringAsFixed(2)),
      vat: double.parse((brutto - netto).toStringAsFixed(2)),
      total: double.parse(brutto.toStringAsFixed(2)),
      createdAt: datum,
      status: status,
      documentType: art,
      senderId: senderId,
      sourceId: quelle,
      deliveryDate: art == 'order' ? datum.add(const Duration(days: 3)) : null,
    ));
    var reihe = 0;
    for (final p in posten) {
      await datenbank.insertInvoiceItem(InvoiceItemModel(
        id: '$id-p${reihe++}',
        invoiceId: id,
        description: p.$1,
        quantity: p.$2,
        unit: p.$1.contains('Glas') ? 'Glas' : 'Stk',
        price: p.$3,
        taxRate: satz,
        createdAt: datum,
      ));
    }
  }

  // Rechnungen: bezahlt, gestellt, überfällig, Entwurf.
  await beleg(
    id: 'rechnung-01',
    nummer: 'RE-2026-001',
    kunde: 'kunde-01',
    datum: tag(5, 12),
    art: 'invoice',
    status: 'paid',
    senderId: 'absender-01',
    posten: [('Blütenhonig 500 g', 4, 8.50), ('Blütenhonig 250 g', 2, 4.80)],
  );
  await beleg(
    id: 'rechnung-02',
    nummer: 'RE-2026-002',
    kunde: 'kunde-02',
    datum: tag(5, 28),
    art: 'invoice',
    status: 'sent',
    senderId: 'absender-02',
    posten: [('Blütenhonig 500 g', 24, 8.50)],
  );
  await beleg(
    id: 'rechnung-03',
    nummer: 'RE-2026-003',
    kunde: 'kunde-04',
    datum: tag(6, 8),
    art: 'invoice',
    status: 'sent',
    senderId: 'absender-01',
    posten: [
      ('Blütenhonig 500 g', 10, 8.50),
      ('Met 0,5 l', 6, 13.90),
    ],
  );
  await beleg(
    id: 'rechnung-04',
    nummer: 'RE-2026-004',
    kunde: 'kunde-03',
    datum: tag(6, 18),
    art: 'invoice',
    status: 'paid',
    senderId: 'absender-01',
    posten: [('Blütenhonig 250 g', 6, 4.80), ('Wachskerze, handgezogen', 2, 6.50)],
  );
  await beleg(
    id: 'rechnung-05',
    nummer: 'RE-2026-005',
    kunde: 'kunde-05',
    datum: tag(6, 30),
    art: 'invoice',
    status: 'draft',
    senderId: 'absender-01',
    posten: [('Blütenhonig 500 g', 2, 8.50)],
  );
  await beleg(
    id: 'rechnung-06',
    nummer: 'RE-2026-006',
    kunde: 'kunde-06',
    datum: tag(4, 20),
    art: 'invoice',
    status: 'sent',
    senderId: 'absender-01',
    zahlungsziel: 10,
    posten: [('Blütenhonig 500 g', 12, 8.50)],
  );

  // Angebote.
  await beleg(
    id: 'angebot-01',
    nummer: 'AN-2026-001',
    kunde: 'kunde-04',
    datum: tag(6, 20),
    art: 'quote',
    status: 'sent',
    senderId: 'absender-01',
    posten: [('Blütenhonig 500 g', 30, 8.00), ('Met 0,5 l', 12, 13.00)],
  );
  await beleg(
    id: 'angebot-02',
    nummer: 'AN-2026-002',
    kunde: 'kunde-02',
    datum: tag(7, 2),
    art: 'quote',
    status: 'draft',
    senderId: 'absender-02',
    posten: [('Blütenhonig 250 g', 60, 4.50)],
  );

  // Mahnung zur überfälligen Rechnung.
  await datenbank.insertReminder(PaymentReminderModel(
    id: 'mahnung-01',
    invoiceId: 'rechnung-02',
    stage: DunningStage.reminder,
    sentAt: tag(6, 20),
    route: DunningRoute.mail,
    note: 'Freundlich nachgefragt',
    createdAt: tag(6, 20),
  ));

  // ------------------------------------------------------- Bestellungen
  final bestellungen = <OrderModel>[
    OrderModel(
      id: 'bestellung-01',
      customerId: 'kunde-02',
      wantedBy: tag(7, 10),
      plannedDate: tag(7, 8),
      note: 'Bitte bis Freitag',
      createdAt: tag(6, 28),
    ),
    OrderModel(
      id: 'bestellung-02',
      customerId: 'kunde-04',
      wantedBy: tag(7, 15),
      plannedDate: tag(7, 13),
      doneAt: tag(7, 12),
      createdAt: tag(6, 25),
    ),
    OrderModel(
      id: 'bestellung-03',
      customerId: 'kunde-06',
      wantedBy: tag(6, 30),
      plannedDate: tag(6, 29),
      doneAt: tag(6, 29),
      deliveredAt: tag(6, 30),
      createdAt: tag(6, 15),
    ),
    OrderModel(
      id: 'bestellung-04',
      customerId: 'kunde-01',
      plannedDate: tag(7, 20),
      note: 'Geschenkgläser zum Sommerfest',
      createdAt: tag(7, 3),
    ),
  ];
  for (final b in bestellungen) {
    await datenbank.insertOrder(b);
  }
  for (final p in const [
    ('bestellung-01', 'SO', 500, 12),
    ('bestellung-02', 'RA', 500, 24),
    ('bestellung-02', 'SO', 250, 12),
    ('bestellung-03', 'LI', 500, 6),
    ('bestellung-04', 'AK', 250, 4),
  ]) {
    await db.insert(
        'order_items',
        OrderItemModel(
          id: uuid.v4(),
          orderId: p.$1,
          variety: p.$2,
          jarSizeG: p.$3,
          jars: p.$4,
          createdAt: tag(6, 28),
        ).toMap());
  }

  // -------------------------------------------------------------- Lager
  final lager = <StockItemModel>[
    StockItemModel(
      id: 'lager-glas-500',
      name: 'Glas 500 g',
      category: StockCategories.jars,
      unit: 'Stk',
      minQuantity: 120,
      pricePerUnit: 0.32,
      jarSizeG: 500,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-glas-250',
      name: 'Glas 250 g',
      category: StockCategories.jars,
      unit: 'Stk',
      minQuantity: 60,
      pricePerUnit: 0.24,
      jarSizeG: 250,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-deckel',
      name: 'Deckel TO 82',
      category: StockCategories.seals,
      unit: 'Stk',
      minQuantity: 150,
      pricePerUnit: 0.09,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-etiketten',
      name: 'Etiketten Blütenhonig',
      category: StockCategories.labels,
      unit: 'Stk',
      minQuantity: 200,
      pricePerUnit: 0.05,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-ramen',
      name: 'Rähmchen Zander',
      category: StockCategories.hiveParts,
      unit: 'Stk',
      minQuantity: 40,
      pricePerUnit: 1.10,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-mittelwaende',
      name: 'Mittelwände Zander',
      category: StockCategories.foundation,
      unit: 'Stk',
      minQuantity: 30,
      pricePerUnit: 2.40,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-futter',
      name: 'Futtersirup',
      category: StockCategories.feed,
      unit: 'kg',
      minQuantity: 40,
      pricePerUnit: 1.35,
      createdAt: tag(1, 5),
    ),
    StockItemModel(
      id: 'lager-oxal',
      name: 'Oxalsäure',
      category: StockCategories.treatment,
      unit: 'Stk',
      minQuantity: 5,
      pricePerUnit: 6.80,
      createdAt: tag(1, 5),
    ),
  ];
  for (final posten in lager) {
    await datenbank.insertStockItem(posten);
  }

  // Lagerorte: wo was steht, mit eigener Mindestmenge pro Ort.
  for (final z in const [
    ('lager-glas-500', 'Keller', 1, 120.0),
    ('lager-glas-250', 'Keller', 2, 60.0),
    ('lager-deckel', 'Keller', 3, 150.0),
    ('lager-etiketten', 'Schuppen', 1, 200.0),
    ('lager-ramen', 'Schuppen', 2, 40.0),
    ('lager-mittelwaende', 'Schuppen', 3, 30.0),
    ('lager-futter', 'Schuppen', 4, 40.0),
    ('lager-oxal', 'Schuppen', 5, 5.0),
  ]) {
    await datenbank.insertStockItemPlace(StockItemPlaceModel(
      id: uuid.v4(),
      itemId: z.$1,
      place: z.$2,
      placeNumber: z.$3,
      minQuantity: z.$4,
      createdAt: tag(1, 5),
    ));
  }

  // Bestand ergibt sich aus den Buchungen: Zugänge und Verbrauch.
  Future<void> buchung(String artikel, DateTime wann, double menge,
      String grund, String ort) async {
    await datenbank.insertStockMovement(StockMovementModel(
      id: uuid.v4(),
      itemId: artikel,
      date: wann,
      quantity: menge,
      reason: grund,
      place: ort,
      createdAt: wann,
    ));
  }

  await buchung('lager-glas-500', tag(1, 5), 400, StockReasons.purchase,
      'Keller');
  await buchung('lager-glas-500', tag(6, 20), 96, StockReasons.consumption,
      'Keller');
  await buchung('lager-glas-250', tag(1, 5), 200, StockReasons.purchase,
      'Keller');
  await buchung('lager-glas-250', tag(6, 20), 118, StockReasons.consumption,
      'Keller');
  await buchung('lager-deckel', tag(1, 5), 400, StockReasons.purchase,
      'Keller');
  await buchung('lager-deckel', tag(6, 20), 230, StockReasons.consumption,
      'Keller');
  await buchung('lager-etiketten', tag(1, 5), 500, StockReasons.purchase,
      'Schuppen');
  await buchung('lager-etiketten', tag(6, 20), 260, StockReasons.consumption,
      'Schuppen');
  await buchung('lager-ramen', tag(2, 10), 60, StockReasons.purchase,
      'Schuppen');
  await buchung('lager-ramen', tag(5, 20), 6, StockReasons.loss, 'Schuppen');
  await buchung('lager-mittelwaende', tag(2, 10), 40, StockReasons.purchase,
      'Schuppen');
  await buchung('lager-mittelwaende', tag(4, 12), 10, StockReasons.consumption,
      'Schuppen');
  await buchung('lager-futter', tag(3, 5), 200, StockReasons.purchase,
      'Schuppen');
  await buchung('lager-futter', tag(7, 2), 28, StockReasons.consumption,
      'Schuppen');
  await buchung('lager-oxal', tag(3, 5), 10, StockReasons.purchase,
      'Schuppen');
  await buchung('lager-oxal', tag(7, 6), 6, StockReasons.consumption,
      'Schuppen');

  // Reparaturen: ein offener Schaden an den Rähmchen, ein erledigter.
  await datenbank.insertRepair(RepairModel(
    id: 'reparatur-01',
    itemId: 'lager-ramen',
    quantity: 4,
    place: 'Schuppen',
    problem: 'Rähmchen mit gebrochenem Ohr, Draht locker',
    reportedAt: tag(6, 24),
    dueAt: tag(7, 8),
    note: 'Vor dem Schleudern richten',
    createdAt: tag(6, 24),
  ));
  await datenbank.insertRepair(RepairModel(
    id: 'reparatur-02',
    itemId: 'lager-mittelwaende',
    quantity: 2,
    place: 'Schuppen',
    problem: 'Mittelwand zu weich, hängt durch',
    reportedAt: tag(5, 2),
    fixedAt: tag(5, 9),
    createdAt: tag(5, 2),
  ));

  // ------------------------------------------------------ Einkäufe
  await datenbank.insertPurchase(PurchaseModel(
    id: 'einkauf-01',
    supplier: 'Imkereibedarf Schulze',
    invoiceNumber: 'IB-88213',
    date: tag(1, 5),
    totalGross: 486.20,
    vatRate: 19,
    paid: true,
    note: 'Gläser, Deckel, Etiketten',
    createdAt: tag(1, 5),
  ));
  await datenbank.insertPurchase(PurchaseModel(
    id: 'einkauf-02',
    supplier: 'Wachs & Mittelwand Fulda',
    invoiceNumber: 'WM-2041',
    date: tag(2, 10),
    totalGross: 212.40,
    vatRate: 19,
    paid: false,
    createdAt: tag(2, 10),
  ));

  // ------------------------------------------------------ Blühzeiten
  final bluehzeiten = <BloomSpan>[
    BloomSpan(
      id: 'bluete-raps',
      plant: 'Raps',
      location: 'Rapsfeld Nord',
      from: const YearDay(month: 4, day: 12),
      to: const YearDay(month: 5, day: 8),
      createdAt: tag(3, 1),
    ),
    BloomSpan(
      id: 'bluete-akazie',
      plant: 'Akazie',
      location: 'Waldrand',
      from: const YearDay(month: 5, day: 20),
      to: const YearDay(month: 6, day: 12),
      createdAt: tag(3, 1),
    ),
    BloomSpan(
      id: 'bluete-linde',
      plant: 'Linde',
      location: 'Hausgarten',
      from: const YearDay(month: 6, day: 10),
      to: const YearDay(month: 6, day: 30),
      createdAt: tag(3, 1),
    ),
  ];
  for (final z in bluehzeiten) {
    await datenbank.insertBloomSpan(z);
  }
  await datenbank.insertBloomSighting(BloomSighting(
    id: 'sichtung-01',
    plant: 'Linde',
    location: 'Waldrand',
    kind: BloomSighting.begins,
    seenOn: tag(6, 11),
    note: 'Erste Blüten am Waldrand',
    createdAt: tag(6, 11),
  ));

  // ----------------------------------------------------------- Briefe
  await datenbank.insertLetter(LetterModel(
    id: 'brief-01',
    companyId: firmaId,
    senderId: 'absender-01',
    customerId: 'kunde-03',
    letterDate: tag(6, 20),
    location: 'Lindenbach',
    subject: 'Ihre Sommerbestellung',
    salutation: 'Sehr geehrte Frau Dr. Weidner,',
    body: 'vielen Dank für Ihre Bestellung. Der Blütenhonig ist abgefüllt '
        'und wird in der nächsten Woche geliefert.',
    closing: 'Mit freundlichen Grüßen',
    signerName: 'K. Sonnenhang',
    recipientName: 'Dr. Karin Weidner',
    recipientStreet: 'Bergweg 14',
    recipientCity: 'Hünfeld',
    status: 'sent',
    createdAt: tag(6, 20),
  ));
  await datenbank.insertLetter(LetterModel(
    id: 'brief-02',
    companyId: firmaId,
    senderId: 'absender-01',
    customerId: 'kunde-02',
    letterDate: tag(7, 2),
    location: 'Lindenbach',
    subject: 'Erinnerung an die Rechnung RE-2026-002',
    salutation: 'Sehr geehrte Damen und Herren,',
    body: 'die Rechnung RE-2026-002 ist inzwischen fällig. Bitte '
        'überweisen Sie den Betrag bis zum Ende der Woche.',
    closing: 'Mit freundlichen Grüßen',
    signerName: 'K. Sonnenhang',
    recipientName: 'Hofladen Am Markt',
    recipientStreet: 'Marktplatz 2',
    recipientCity: 'Fulda',
    status: 'draft',
    createdAt: tag(7, 2),
  ));
}

/// Ein Volk für die Aussaat: Nummer, Art, Stand und Aufstellungsort.
class _Volk {
  const _Volk(this.nummer, this.art, this.stand, this.platz);

  final int nummer;
  final String art;
  final String stand;
  final String platz;
}

/// Ein Honigeimer für die Aussaat.
class _Eimer {
  const _Eimer(this.sorte, this.nummer, this.ernte, this.kg, this.groesse,
      this.zustand, this.ort, this.platz);

  final String sorte;
  final int nummer;
  final DateTime ernte;
  final double kg;
  final double groesse;
  final String zustand;
  final String ort;
  final int platz;
}
