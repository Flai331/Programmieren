import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/invoice_forecast_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Prognose der Rechnungen: Häufigkeit aus den letzten 365 Tagen und
/// der Ausblick auf die nächsten zwölf Monate aus den Vorjahren.
///
/// Der Stichtag ist fest (`now:`), damit der Test nicht mit dem Kalender
/// kippt.
void main() {
  final jetzt = DateTime(2026, 12, 11, 12);

  InvoiceModel beleg(
    String id, {
    required DateTime datum,
    required double total,
    String typ = 'invoice',
  }) => InvoiceModel(
    id: id,
    invoiceNumber: id,
    companyId: 'firma-1',
    customerId: 'kunde-1',
    date: datum,
    paymentTerms: 14,
    taxRate: 7,
    subtotal: total,
    vat: 0,
    total: total,
    documentType: typ,
    createdAt: datum,
  );

  group('Häufigkeit', () {
    test('drei Rechnungen über 60 Tage ergeben hasRate und alle 30 Tage', () {
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 9, 1), total: 100),
        beleg('b', datum: DateTime(2026, 10, 1), total: 100),
        beleg('c', datum: DateTime(2026, 10, 31), total: 100),
      ], now: jetzt);

      expect(f.recentCount, 3);
      expect(f.spanDays, 60);
      expect(f.hasRate, isTrue);
      // Zwei Lücken von je 30 Tagen, nicht drei von 20.
      expect(f.everyDays, 30.0);
    });

    test('zwei Rechnungen reichen nicht: hasRate false, everyDays null', () {
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 6, 1), total: 100),
        beleg('b', datum: DateTime(2026, 10, 1), total: 100),
      ], now: jetzt);

      expect(f.recentCount, 2);
      expect(f.hasRate, isFalse);
      expect(f.everyDays, isNull);
    });

    test('drei Rechnungen über weniger als 30 Tage: hasRate false', () {
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 11, 1), total: 100),
        beleg('b', datum: DateTime(2026, 11, 10), total: 100),
        beleg('c', datum: DateTime(2026, 11, 20), total: 100),
      ], now: jetzt);

      expect(f.spanDays, 19);
      expect(f.hasRate, isFalse);
      expect(f.everyDays, isNull);
    });

    test('ohne Rechnungen: alles null, keine Division durch Null', () {
      final f = InvoiceForecastService.of(const [], now: jetzt);

      expect(f.recentCount, 0);
      expect(f.spanDays, 0);
      expect(f.hasRate, isFalse);
      expect(f.everyDays, isNull);
      expect(f.averageAmount, isNull);
    });

    test('averageAmount ist die Summe geteilt durch die Anzahl', () {
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 8, 1), total: 100),
        beleg('b', datum: DateTime(2026, 9, 1), total: 200),
        beleg('c', datum: DateTime(2026, 10, 1), total: 300),
      ], now: jetzt);

      expect(f.recentTotal, 600);
      expect(f.averageAmount, 200.0);
    });

    test('mit zwei Rechnungen ist averageAmount trotzdem der Schnitt', () {
      // Absichtlich: Ein Schnitt braucht keine Häufigkeit. `hasRate` hängt an
      // drei Rechnungen über einen Monat, weil erst daraus ein Abstand wird –
      // was eine Rechnung im Schnitt bringt, steht schon bei zwei fest.
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 6, 1), total: 100),
        beleg('b', datum: DateTime(2026, 10, 1), total: 300),
      ], now: jetzt);

      expect(f.hasRate, isFalse);
      expect(f.averageAmount, 200.0);
    });

    test('nur Rechnungen zählen, Angebote nicht', () {
      final f = InvoiceForecastService.of([
        beleg('r-1', datum: DateTime(2026, 8, 1), total: 100),
        beleg('r-2', datum: DateTime(2026, 9, 1), total: 100),
        beleg('a-1', datum: DateTime(2026, 9, 15), total: 500, typ: 'quote'),
        beleg('a-2', datum: DateTime(2026, 10, 1), total: 500, typ: 'quote'),
      ], now: jetzt);

      expect(f.recentCount, 2);
      expect(f.recentTotal, 200);
    });

    test(
      'eine Rechnung von vor zwei Jahren zählt nicht im 365-Tage-Fenster',
      () {
        final f = InvoiceForecastService.of([
          beleg('alt', datum: DateTime(2024, 12, 1), total: 999),
          beleg('a', datum: DateTime(2026, 9, 1), total: 100),
          beleg('b', datum: DateTime(2026, 10, 1), total: 100),
        ], now: jetzt);

        expect(f.recentCount, 2);
        expect(f.recentTotal, 200);
      },
    );
  });

  group('Ausblick auf zwölf Monate', () {
    test(
      'liefert genau zwölf Monate ab dem nächsten, Jan 2027 bei Dez 2026',
      () {
        final f = InvoiceForecastService.of(const [], now: jetzt);

        expect(f.months, hasLength(12));
        expect(f.months.first.year, 2027);
        expect(f.months.first.month, 1);
        expect(f.months.first.label, 'Jan');
        expect(f.months.last.year, 2027);
        expect(f.months.last.month, 12);
      },
    );

    test(
      'Mai aus zwei Vorjahren mit je einer Rechnung: count 1.0, years 2',
      () {
        final f = InvoiceForecastService.of([
          beleg('m24', datum: DateTime(2024, 5, 10), total: 100),
          beleg('m25', datum: DateTime(2025, 5, 12), total: 300),
        ], now: jetzt);

        final mai = f.months.firstWhere((m) => m.month == 5);
        expect(mai.year, 2027);
        expect(mai.count, 1.0);
        expect(mai.total, 200.0);
        expect(mai.years, 2);
        expect(mai.hasBasis, isTrue);
      },
    );

    test('Juni mit nur einer Rechnung in zwei Jahren zählt halb', () {
      final f = InvoiceForecastService.of([
        beleg('j25', datum: DateTime(2025, 6, 3), total: 50),
        beleg('m24', datum: DateTime(2024, 5, 10), total: 100),
      ], now: jetzt);

      final juni = f.months.firstWhere((m) => m.month == 6);
      expect(juni.count, 0.5);
      expect(juni.total, 25.0);
    });

    test('ein Monat ohne Vorjahresdaten hat count null und hasBasis false', () {
      // Nur Rechnungen im laufenden Jahr 2026, Stichtag Juni 2026: die Monate
      // Juli bis Dezember 2026 haben kein abgeschlossenes Vorjahr.
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 3, 4), total: 100),
      ], now: DateTime(2026, 6, 15, 12));

      final juli = f.months.firstWhere((m) => m.month == 7);
      expect(juli.year, 2026);
      expect(juli.count, isNull);
      expect(juli.total, isNull);
      expect(juli.years, 0);
      expect(juli.hasBasis, isFalse);

      // Jan 2027 hat das Jahr 2026 als Vorjahr – dort gibt es eine Grundlage.
      final januar = f.months.firstWhere((m) => m.month == 1);
      expect(januar.hasBasis, isTrue);
      expect(januar.years, 1);
    });

    test(
      'expectedCount und expectedTotal summieren nur Monate mit Grundlage',
      () {
        final f = InvoiceForecastService.of([
          beleg('m24', datum: DateTime(2024, 5, 10), total: 100),
          beleg('m25', datum: DateTime(2025, 5, 12), total: 300),
          beleg('j25', datum: DateTime(2025, 6, 3), total: 50),
        ], now: jetzt);

        // Mai 1.0 (200 €) + Juni 0.5 (25 €). Alle anderen Monate haben Grundlage
        // mit Null, tragen also nichts bei.
        expect(f.expectedCount, 1.5);
        expect(f.expectedTotal, 225.0);
        expect(f.monthsWithoutBasis, 0);
      },
    );

    test('ganz ohne Rechnungen: keine Grundlage, expectedCount null', () {
      final f = InvoiceForecastService.of(const [], now: jetzt);

      expect(f.months.every((m) => !m.hasBasis), isTrue);
      expect(f.expectedCount, isNull);
      expect(f.expectedTotal, isNull);
      expect(f.monthsWithoutBasis, 12);
    });

    test('monthsWithoutBasis zählt die Monate ohne Grundlage', () {
      // Stichtag Juni 2026, eine Rechnung im März 2026: Juli bis Dezember
      // 2026 haben kein Vorjahr, Januar bis Juni 2027 schon.
      final f = InvoiceForecastService.of([
        beleg('a', datum: DateTime(2026, 3, 4), total: 100),
      ], now: DateTime(2026, 6, 15, 12));

      expect(f.monthsWithoutBasis, 6);
      expect(f.withBasis, hasLength(6));
      // Nur März 2027 hat eine Rechnung im Vorjahr; die anderen sind Null.
      expect(f.expectedCount, 1.0);
    });
  });
}
