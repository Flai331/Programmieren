import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/order_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Ausgeliefert, aber keine Rechnung" – der dritte Stand des Merkzettels.
///
/// Der Punkt dieses Stands ist, dass er **nichts beendet**: Die Ware ist
/// raus, die Rechnung fehlt, und der Merkzettel bleibt offen, bis eine da
/// ist. Zwei Tests hier halten genau das fest – sie schlagen an, wenn
/// jemand „ausgeliefert" später für ein Ende hält.
///
/// Das Rechnen darin ist rein: keine Datenbank, kein Bildschirm, und
/// „heute" wird übergeben, damit jeder Rand prüfbar ist. Nur die letzte
/// Gruppe fasst die Datenbank an – dort wird geschrieben.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  OrderModel zettel(
    String id, {
    DateTime? wunsch,
    DateTime? geliefert,
    DateTime? erledigt,
    DateTime? angelegt,
  }) =>
      OrderModel(
        id: id,
        customerId: 'kunde-1',
        wantedBy: wunsch,
        doneAt: erledigt,
        deliveredAt: geliefert,
        createdAt: angelegt ?? DateTime(2026, 11, 20, 9),
      );

  InvoiceModel rechnung(String id, {String? quelle, String typ = 'invoice'}) =>
      InvoiceModel(
        id: id,
        invoiceNumber: 'RE-2026-$id',
        companyId: 'firma-1',
        customerId: 'kunde-1',
        date: DateTime(2026, 12, 1),
        paymentTerms: 14,
        taxRate: 7,
        subtotal: 100,
        vat: 7,
        total: 107,
        documentType: typ,
        sourceId: quelle,
        createdAt: DateTime(2026, 12, 1),
      );

  final heute = DateTime(2026, 12, 1, 10);

  setUp(OrderInvoiceDeadline.useDefaults);
  tearDown(OrderInvoiceDeadline.useDefaults);

  group('Ausgeliefert ist kein Ende', () {
    test('der ausgelieferte Merkzettel bleibt offen', () {
      final b = zettel('b1', geliefert: DateTime(2026, 11, 28));
      expect(OrderService.isSettled(b, const []), isFalse);
      expect(OrderService.open([b], const []).map((o) => o.id), ['b1']);
      expect(OrderService.settled([b], const []), isEmpty);
    });

    test('die Rechnung darauf nimmt ihn heraus und beendet das Nagen', () {
      final b = zettel('b1', geliefert: DateTime(2026, 11, 28));
      final re = [rechnung('r1', quelle: 'b1')];
      expect(OrderService.isSettled(b, re), isTrue);
      expect(OrderService.open([b], re), isEmpty);
      expect(OrderService.needsInvoice(b, re), isFalse);
    });

    test('von Hand abgehakt ist er trotz Lieferung vom Tisch', () {
      // „erledigt" heißt „kein Beleg nötig" – das ist dann keine fehlende
      // Rechnung mehr, sondern eine, die es nie geben sollte.
      final b = zettel('b1',
          geliefert: DateTime(2026, 11, 28), erledigt: DateTime(2026, 11, 28));
      expect(OrderService.isSettled(b, const []), isTrue);
      expect(OrderService.needsInvoice(b, const []), isFalse);
    });
  });

  group('needsInvoice: nur wenn wirklich eine fehlt', () {
    test('geliefert, nicht abgehakt, keine Rechnung → ja', () {
      final b = zettel('b1', geliefert: DateTime(2026, 11, 28));
      expect(OrderService.needsInvoice(b, const []), isTrue);
    });

    test('gar nicht geliefert → nein', () {
      final b = zettel('b1', wunsch: DateTime(2026, 11, 20));
      expect(OrderService.needsInvoice(b, const []), isFalse);
    });

    test('ein Angebot aus derselben Quelle rechnet nichts ab', () {
      // Dieselbe Regel wie bei isInvoiced: der Dokumenttyp zählt mit.
      final b = zettel('b1', geliefert: DateTime(2026, 11, 28));
      final nurAngebot = [rechnung('a1', quelle: 'b1', typ: 'quote')];
      expect(OrderService.needsInvoice(b, nurAngebot), isTrue);
    });

    test('eine Rechnung auf einen anderen Merkzettel zählt nicht', () {
      final b = zettel('b1', geliefert: DateTime(2026, 11, 28));
      expect(
          OrderService.needsInvoice(b, [rechnung('r1', quelle: 'b9')]), isTrue);
    });
  });

  group('Wie lange fehlt sie schon', () {
    test('ohne Lieferung gibt es keine Zahl', () {
      expect(OrderService.invoiceWaitDays(zettel('b1'), heute), isNull);
    });

    test('heute ausgeliefert sind null Tage', () {
      final b = zettel('b1', geliefert: DateTime(2026, 12, 1, 8));
      expect(OrderService.invoiceWaitDays(b, heute), 0);
    });

    test('gestern Abend geliefert ist ein Tag, nicht ein halber', () {
      // In ganzen Tagen gerechnet wie bei den Terminen: gestern 23 Uhr
      // liegt zehn Stunden zurück und ist trotzdem „seit einem Tag".
      final b = zettel('b1', geliefert: DateTime(2026, 11, 30, 23));
      expect(OrderService.invoiceWaitDays(b, heute), 1);
    });

    test('vor sechs Tagen sind sechs Tage', () {
      final b = zettel('b1', geliefert: DateTime(2026, 11, 25, 16));
      expect(OrderService.invoiceWaitDays(b, heute), 6);
    });
  });

  group('Die Frist', () {
    test('ab genau fünf Tagen drängt es, bei vier noch nicht', () {
      expect(OrderInvoiceDeadline.days, 5);
      expect(OrderService.invoiceOverdue(4), isFalse);
      expect(OrderService.invoiceOverdue(5), isTrue);
      expect(OrderService.invoiceOverdue(6), isTrue);
    });

    test('eine eigene Frist verschiebt die Grenze mit', () {
      OrderInvoiceDeadline.apply(14);
      expect(OrderService.invoiceOverdue(13), isFalse);
      expect(OrderService.invoiceOverdue(14), isTrue);
    });

    test('Unbrauchbares fällt auf die Vorgabe zurück', () {
      // Eine Frist von null Tagen wäre keine, eine von zehn Jahren auch
      // nicht – und `null` heißt „nie eingestellt".
      for (final unsinn in <double?>[null, 0, -3, 9999, double.nan]) {
        OrderInvoiceDeadline.apply(unsinn);
        expect(OrderInvoiceDeadline.days, OrderInvoiceDeadline.defaultDays,
            reason: 'aus $unsinn darf keine Frist werden');
      }
    });

    test('Nachkommastellen werden gerundet, nicht abgeschnitten', () {
      OrderInvoiceDeadline.apply(6.6);
      expect(OrderInvoiceDeadline.days, 7);
    });
  });

  group('Was in der Liste steht', () {
    test('dueOf sagt „ausgeliefert" und drängt nicht', () {
      final b = zettel('b1', geliefert: DateTime(2026, 11, 28));
      final stand = OrderService.dueOf(b, heute);
      expect(stand, OrderDue.delivered);
      expect(stand.label, 'ausgeliefert');
      expect(stand.isUrgent, isFalse);
    });

    test('ein vergangener Wunschtermin heißt nach der Lieferung nicht mehr '
        '„überfällig"', () {
      // Der Fehler, der dabei mit verschwindet: Geliefert ist geliefert,
      // auch wenn der zugesagte Tag längst vorbei ist. Was jetzt aussteht,
      // ist die Rechnung – und das steht in der eigenen Zeile.
      final b = zettel('b1',
          wunsch: DateTime(2026, 11, 10), geliefert: DateTime(2026, 11, 28));
      expect(OrderService.dueOf(b, heute), OrderDue.delivered);
      expect(OrderService.dueOf(zettel('b2', wunsch: DateTime(2026, 11, 10)),
              heute),
          OrderDue.overdue);
    });

    test('der Satz nennt die Tage', () {
      expect(OrderService.invoiceWaitLabel(0),
          'Rechnung fehlt – heute ausgeliefert');
      expect(OrderService.invoiceWaitLabel(1), 'Rechnung fehlt seit einem Tag');
      expect(OrderService.invoiceWaitLabel(6), 'Rechnung fehlt seit 6 Tagen');
    });
  });

  group('Die Reihenfolge', () {
    test('die ältere Lieferung steht vor der jüngeren', () {
      final alt = zettel('alt', geliefert: DateTime(2026, 11, 20));
      final neu = zettel('neu', geliefert: DateTime(2026, 11, 29));
      expect(OrderService.sorted([neu, alt]).map((o) => o.id), ['alt', 'neu']);
    });

    test('nach der Lieferung zählt der Liefertag, nicht der Wunschtermin', () {
      // Der Wunschtermin des gelieferten Zettels liegt weit vorn – er hat
      // sich aber erledigt. Vorn steht, was noch zu tun ist.
      final geliefert = zettel('geliefert',
          wunsch: DateTime(2026, 11, 1), geliefert: DateTime(2026, 11, 29));
      final offen = zettel('offen', wunsch: DateTime(2026, 11, 10));
      expect(OrderService.sorted([geliefert, offen]).map((o) => o.id),
          ['offen', 'geliefert']);
    });

    test('ohne jedes Datum bleibt er hinten', () {
      final ohne = zettel('ohne');
      final geliefert = zettel('geliefert', geliefert: DateTime(2026, 11, 29));
      expect(OrderService.sorted([ohne, geliefert]).map((o) => o.id),
          ['geliefert', 'ohne']);
    });
  });

  group('Mit der Datenbank', () {
    final datenbank = DatabaseService();
    final dienst = OrderService();

    Future<void> frisch() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 16));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;

      await datenbank.insertCompany(CompanyModel(
        id: 'firma-1',
        name: 'Imkerei Otte',
        email: '',
        street: 'Weg 1',
        city: 'Dorf',
        zipcode: '12345',
        phone: '',
        createdAt: DateTime(2026, 1, 1),
      ));
      await datenbank.insertCustomer(CustomerModel(
        id: 'kunde-1',
        name: 'Hofladen Meyer',
        street: 'Straße 2',
        zipcode: '54321',
        city: 'Stadt',
        createdAt: DateTime(2026, 1, 1),
      ));
    }

    test('setDelivered schreibt den Tag – und nimmt ihn wieder zurück',
        () async {
      await frisch();
      final b = await dienst.create(
        customerId: 'kunde-1',
        wantedBy: DateTime(2026, 12, 6),
        items: const [],
      );

      final geliefert = await dienst.setDelivered(b, true);
      expect(geliefert.isDelivered, isTrue);
      // Nicht nur im zurückgegebenen Modell, sondern in der Tabelle: ein
      // Datum, das nur im Speicher steht, ist beim nächsten Start weg.
      expect((await datenbank.getOrder(b.id))!.isDelivered, isTrue);
      expect((await datenbank.getOrder(b.id))!.isDone, isFalse);

      await dienst.setDelivered(geliefert, false);
      final zurueck = await datenbank.getOrder(b.id);
      expect(zurueck!.isDelivered, isFalse);
      expect(zurueck.wantedBy, DateTime(2026, 12, 6),
          reason: 'das Zurücknehmen darf den Termin nicht mitnehmen');
    });

    test('die Rechnung daraus trägt den wirklichen Liefertag', () async {
      await frisch();
      final b = await dienst.create(
        customerId: 'kunde-1',
        wantedBy: DateTime(2026, 12, 6),
        plannedDate: DateTime(2026, 12, 4),
        items: const [],
      );
      // Geliefert wurde früher als geplant – das ist der Alltagsfall.
      final geliefert =
          await dienst.setDelivered(b.copyWith(), true);

      final ergebnis = await dienst.toInvoice(geliefert);

      final tag = ergebnis.invoice.deliveryDate!;
      expect(DateTime(tag.year, tag.month, tag.day),
          DateTime(DateTime.now().year, DateTime.now().month,
              DateTime.now().day),
          reason: 'der wirkliche Liefertag geht dem geplanten vor');
      expect(ergebnis.invoice.sourceId, b.id);
    });

    test('ohne Lieferung bleibt es beim geplanten Termin', () async {
      await frisch();
      final b = await dienst.create(
        customerId: 'kunde-1',
        wantedBy: DateTime(2026, 12, 6),
        plannedDate: DateTime(2026, 12, 4),
        items: const [],
      );

      final ergebnis = await dienst.toInvoice(b);
      expect(ergebnis.invoice.deliveryDate, DateTime(2026, 12, 4));
    });
  });
}
