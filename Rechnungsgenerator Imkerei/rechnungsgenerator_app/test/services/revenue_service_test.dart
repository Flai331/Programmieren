import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/revenue_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Auswertung – und der Fehler, der sie vier Builds lang gezeigt hat.
///
/// Die alte Statistik-Seite rechnete selbst, in `_loadDetailedStatistics`,
/// und schrieb `'paidAmount': overdueAmount`: Die grüne Zahl über „Bezahlt"
/// war die Summe der **überfälligen** Rechnungen. Dazu kamen drei fest
/// eingebaute „Top Kunden" („Kunde 1 – €1.234,56") und ein Monatsumsatz,
/// der gerechnet und nie angezeigt wurde.
///
/// Gerechnet wird seither hier, ohne Datenbank und ohne Bildschirm – und
/// jede Zahl steht unten in einem Satz, der sie festnagelt.
void main() {
  /// Eine Rechnung über [total], fällig [paymentTerms] Tage nach [datum].
  InvoiceModel beleg(
    String id, {
    required DateTime datum,
    required double total,
    String status = 'draft',
    String typ = 'invoice',
    String kunde = 'kunde-1',
    int zahlungsziel = 14,
    DateTime? eingetippt,
  }) =>
      InvoiceModel(
        id: id,
        invoiceNumber: id,
        companyId: 'firma-1',
        customerId: kunde,
        date: datum,
        paymentTerms: zahlungsziel,
        taxRate: 7,
        subtotal: total,
        vat: 0,
        total: total,
        status: status,
        documentType: typ,
        createdAt: eingetippt ?? datum,
      );

  CashEntryModel einnahme(
    String id, {
    required DateTime datum,
    required double betrag,
    String quelle = CashSources.cash,
  }) =>
      CashEntryModel(
        id: id,
        date: datum,
        amount: betrag,
        source: quelle,
        createdAt: datum,
      );

  /// Der Stichtag, gegen den „überfällig" gemessen wird – fest, damit der
  /// Test nicht irgendwann von selbst umkippt.
  final jetzt = DateTime(2026, 11, 1);

  YearRevenue rechne({
    int jahr = 2026,
    List<InvoiceModel> belege = const [],
    List<CashEntryModel> einnahmen = const [],
    Map<String, String> kunden = const {},
  }) =>
      RevenueService.of(
        year: jahr,
        invoices: belege,
        entries: einnahmen,
        customers: kunden,
        now: jetzt,
      );

  // ── Der Fehler von heute ────────────────────────────────────────

  group('Bezahlt ist bezahlt', () {
    test('„Bezahlt" zählt die bezahlten, nicht die überfälligen', () {
      // Genau der Fehler der alten Seite: `'paidAmount': overdueAmount`.
      final j = rechne(belege: [
        beleg('r1', datum: DateTime(2026, 2, 1), total: 100, status: 'paid'),
        beleg('r2', datum: DateTime(2026, 3, 1), total: 40, status: 'sent'),
      ]);

      expect(j.paid, 100);
      expect(j.open, 40);
      expect(j.overdue, 40, reason: 'der 15. März liegt vor dem Stichtag');
    });

    test('Eine bezahlte Rechnung ist nie überfällig', () {
      // Bezahlt und das Zahlungsziel lange vorbei: Sie darf in keiner der
      // beiden Zahlen auftauchen, die „noch offen" heißen.
      final j = rechne(belege: [
        beleg('r1', datum: DateTime(2026, 1, 1), total: 100, status: 'paid'),
      ]);

      expect(j.paid, 100);
      expect(j.open, 0);
      expect(j.overdue, 0);
    });

    test('Überfällig steckt in offen und steht nicht daneben', () {
      final j = rechne(belege: [
        beleg('r1', datum: DateTime(2026, 2, 1), total: 100, status: 'paid'),
        beleg('r2', datum: DateTime(2026, 3, 1), total: 40, status: 'sent'),
        // Noch nicht fällig: offen, aber nicht überfällig.
        beleg('r3', datum: DateTime(2026, 10, 30), total: 25, status: 'sent'),
      ]);

      expect(j.paid + j.open, j.invoiced,
          reason: 'bezahlt und offen ergeben zusammen die Rechnungen');
      expect(j.open, 65);
      expect(j.overdue, 40);
      expect(j.overdue, lessThanOrEqualTo(j.open));
    });
  });

  // ── Was zählt und was nicht ─────────────────────────────────────

  group('Was als Umsatz zählt', () {
    test('Ein Angebot ist kein Umsatz', () {
      // Solange niemand zusagt, ist ein Angebot ein Vorschlag.
      final j = rechne(belege: [
        beleg('a1', datum: DateTime(2026, 5, 1), total: 500, typ: 'quote'),
        beleg('r1', datum: DateTime(2026, 5, 2), total: 100),
      ]);

      expect(j.invoiced, 100);
      expect(j.total, 100);
      expect(j.top, hasLength(1), reason: 'das Angebot bringt keinen Kunden');
    });

    test('Ein alter Bestell-Beleg ist kein Umsatz', () {
      // Die Bestell-Belege stehen in derselben Tabelle wie die Rechnungen.
      // Die Mutation, die das fangen soll: „ist kein Angebot" statt „ist
      // Rechnung" – dann zählte eine Bestellung plötzlich als Umsatz.
      final j = rechne(belege: [
        beleg('b1', datum: DateTime(2026, 5, 1), total: 300, typ: 'order'),
      ]);

      expect(j.invoiced, 0);
      expect(j.isEmpty, isTrue);
    });

    test('Die Einnahmen zählen mit – und bleiben trennbar', () {
      final j = rechne(
        belege: [beleg('r1', datum: DateTime(2026, 5, 2), total: 100)],
        einnahmen: [
          einnahme('e1', datum: DateTime(2026, 5, 4), betrag: 182.5),
          einnahme('e2',
              datum: DateTime(2026, 6, 1),
              betrag: 20,
              quelle: CashSources.paypal),
        ],
      );

      expect(j.invoiced, 100);
      expect(j.cash, 202.5);
      expect(j.total, 302.5);
      // Die Kasse hat keinen Zahlungsstand: Das Geld ist da.
      expect(j.paid, 0);
      expect(j.open, 100);
    });

    test('Ein anderes Jahr bleibt draußen', () {
      final j = rechne(belege: [
        beleg('r1', datum: DateTime(2025, 12, 28), total: 100),
        beleg('r2', datum: DateTime(2026, 1, 3), total: 40),
      ], einnahmen: [
        einnahme('e1', datum: DateTime(2025, 11, 1), betrag: 50),
        einnahme('e2', datum: DateTime(2026, 2, 1), betrag: 60),
      ]);

      expect(j.invoiced, 40);
      expect(j.cash, 60);
    });

    test('Gezählt wird nach dem Datum des Belegs, nicht nach dem Eintippen',
        () {
      // Eine Rechnung vom 28. Dezember, am 3. Januar geschrieben, gehört
      // ins alte Jahr. Die alte Seite gruppierte nach `createdAt`.
      final r = beleg('r1',
          datum: DateTime(2025, 12, 28),
          total: 100,
          eingetippt: DateTime(2026, 1, 3));

      expect(rechne(jahr: 2026, belege: [r]).invoiced, 0);
      expect(rechne(jahr: 2025, belege: [r]).invoiced, 100);
    });
  });

  // ── Die Monate ──────────────────────────────────────────────────

  group('Je Monat', () {
    test('Alle zwölf stehen da, auch die leeren', () {
      final j = rechne(
          belege: [beleg('r1', datum: DateTime(2026, 3, 15), total: 100)]);

      expect(j.months, hasLength(12));
      expect(j.months.map((m) => m.label).first, 'Jan');
      expect(j.months.map((m) => m.label).last, 'Dez');
      expect(j.months[2].invoiced, 100, reason: 'März ist der dritte');
      expect(j.months[0].isEmpty, isTrue);
    });

    test('Der Balken ist zweigeteilt, nicht addiert', () {
      // Die Mutation, die das fangen soll: nur die Rechnungen im Monat.
      final j = rechne(
        belege: [beleg('r1', datum: DateTime(2026, 7, 4), total: 100)],
        einnahmen: [einnahme('e1', datum: DateTime(2026, 7, 6), betrag: 60)],
      );

      final juli = j.months[6];
      expect(juli.invoiced, 100);
      expect(juli.cash, 60);
      expect(juli.total, 160);
      expect(juli.isEmpty, isFalse);
    });

    test('Der größte Monat ist der Maßstab', () {
      final j = rechne(belege: [
        beleg('r1', datum: DateTime(2026, 3, 1), total: 100),
        beleg('r2', datum: DateTime(2026, 8, 1), total: 250),
      ]);

      expect(j.peak, 250);
    });

    test('Ohne alles ist der Maßstab null und nichts kippt um', () {
      final j = rechne();
      expect(j.peak, 0);
      expect(j.total, 0);
      expect(j.isEmpty, isTrue);
      expect(j.months, hasLength(12));
    });
  });

  // ── Top Kunden ──────────────────────────────────────────────────

  group('Top Kunden', () {
    test('Die Namen kommen aus den Daten, nicht aus dem Quelltext', () {
      // Die alte Seite zeigte drei fest eingebaute Zeilen: „Kunde 1 –
      // €1.234,56". Das stand so auf seinem Gerät.
      final j = rechne(
        belege: [
          beleg('r1', datum: DateTime(2026, 2, 1), total: 100, kunde: 'k1'),
          beleg('r2', datum: DateTime(2026, 3, 1), total: 400, kunde: 'k2'),
          beleg('r3', datum: DateTime(2026, 4, 1), total: 50, kunde: 'k1'),
        ],
        kunden: {'k1': 'Hofladen Meyer', 'k2': 'Café Sonne'},
      );

      expect(j.top.map((k) => k.name), ['Café Sonne', 'Hofladen Meyer']);
      expect(j.top.first.total, 400);
      expect(j.top.first.invoices, 1);
      expect(j.top.last.total, 150);
      expect(j.top.last.invoicesLabel, '2 Rechnungen');
      expect(j.top.first.invoicesLabel, '1 Rechnung');
      expect(j.top.map((k) => k.name), isNot(contains('Kunde 1')));
    });

    test('Mehr als fünf werden nicht gezeigt', () {
      final j = rechne(belege: [
        for (var i = 1; i <= 7; i++)
          beleg('r$i',
              datum: DateTime(2026, i, 1),
              total: i * 10,
              kunde: 'k$i'),
      ], kunden: {
        for (var i = 1; i <= 7; i++) 'k$i': 'Kunde $i',
      });

      expect(j.top, hasLength(5));
      expect(j.top.first.total, 70, reason: 'der größte oben');
      expect(j.top.last.total, 30);
    });

    test('Ein gelöschter Kunde heißt nicht leer', () {
      final j = rechne(
          belege: [beleg('r1', datum: DateTime(2026, 2, 1), total: 100)],
          kunden: const {});
      expect(j.top.single.name, 'Unbekannter Kunde');
    });

    test('Eine Einnahme aus der Kasse bringt keinen Kunden mit', () {
      // Zu einer Kassen-Einnahme gehört keiner – und eine Zeile ohne Namen
      // wäre in dieser Liste eine Behauptung.
      final j = rechne(
          einnahmen: [einnahme('e1', datum: DateTime(2026, 7, 4), betrag: 80)]);
      expect(j.top, isEmpty);
      expect(j.cash, 80);
    });
  });

  // ── Die Jahre ───────────────────────────────────────────────────

  group('Welche Jahre es gibt', () {
    test('Das jüngste zuerst, und das laufende ist immer dabei', () {
      final jahre = RevenueService.years(
        invoices: [beleg('r1', datum: DateTime(2024, 5, 1), total: 10)],
        entries: [einnahme('e1', datum: DateTime(2025, 5, 1), betrag: 10)],
        now: DateTime(2026, 11, 1),
      );

      expect(jahre, [2026, 2025, 2024]);
    });

    test('Ohne alles steht das laufende Jahr da', () {
      // Eine Auswertung, die mit dem Vorjahr aufmacht, sieht aus wie eine,
      // die nichts weiß.
      expect(
        RevenueService.years(
            invoices: const [], entries: const [], now: DateTime(2026, 3, 1)),
        [2026],
      );
    });

    test('Ein Angebot öffnet kein Jahr', () {
      final jahre = RevenueService.years(
        invoices: [
          beleg('a1', datum: DateTime(2019, 5, 1), total: 10, typ: 'quote')
        ],
        entries: const [],
        now: DateTime(2026, 11, 1),
      );
      expect(jahre, [2026]);
    });
  });

  // ── Die Kachel am Start-Bildschirm ──────────────────────────────

  group('Über alle Jahre', () {
    test('Rechnungen und Einnahmen, Angebote nicht', () {
      // Dieselbe Zahl, die auf der Umsatz-Kachel steht: Stünde sie dort
      // noch einmal von Hand, zeigten die beiden Seiten verschiedene.
      final summe = RevenueService.allTime(
        invoices: [
          beleg('r1', datum: DateTime(2025, 5, 1), total: 100),
          beleg('r2', datum: DateTime(2026, 5, 1), total: 40),
          beleg('a1', datum: DateTime(2026, 5, 2), total: 900, typ: 'quote'),
          beleg('b1', datum: DateTime(2026, 5, 3), total: 300, typ: 'order'),
        ],
        entries: [
          einnahme('e1', datum: DateTime(2024, 7, 4), betrag: 10),
          einnahme('e2', datum: DateTime(2026, 7, 4), betrag: 2.5),
        ],
      );

      expect(summe, 152.5);
    });
  });
}
