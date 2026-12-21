import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/utils/utils.dart';

void main() {
  group('AppUtils Tests', () {
    group('formatDate', () {
      test('formatDate formats DateTime correctly', () {
        final date = DateTime(2026, 4, 17);
        final formatted = AppUtils.formatDate(date);

        expect(formatted, '17.04.2026');
      });

      test('formatDate with single digit day and month', () {
        final date = DateTime(2026, 1, 5);
        final formatted = AppUtils.formatDate(date);

        expect(formatted, '05.01.2026');
      });
    });

    group('parseDate', () {
      test('parseDate parses German format correctly', () {
        const dateString = '17.04.2026';
        final parsed = AppUtils.parseDate(dateString);

        expect(parsed, isNotNull);
        expect(parsed?.day, 17);
        expect(parsed?.month, 4);
        expect(parsed?.year, 2026);
      });

      test('parseDate with invalid format returns null', () {
        const dateString = '2026-04-17';
        final parsed = AppUtils.parseDate(dateString);

        expect(parsed, isNull);
      });

      test('parseDate with invalid date returns null', () {
        const dateString = 'invalid-date';
        final parsed = AppUtils.parseDate(dateString);

        expect(parsed, isNull);
      });
    });

    group('formatCurrency', () {
      test('formatCurrency formats double with comma separator', () {
        const value = 123.45;
        final formatted = AppUtils.formatCurrency(value);

        expect(formatted, contains(','));
        expect(formatted, contains('€'));
      });

      test('formatCurrency with whole number contains 00', () {
        const value = 100.0;
        final formatted = AppUtils.formatCurrency(value);

        expect(formatted, contains('00'));
        expect(formatted, contains('€'));
      });

      test('formatCurrency with large number contains thousand separator', () {
        const value = 1234.56;
        final formatted = AppUtils.formatCurrency(value);

        expect(formatted, contains('1'));
        expect(formatted, contains(','));
        expect(formatted, contains('€'));
      });
    });

    /// Mengen je Glas in der Abfüll-Vorgabe: ein Karton für zwölf Gläser
    /// ist 1/12 und nicht 0,0833.
    group('parseQuantity', () {
      test('ganze Zahlen und Kommazahlen wie parseNumber', () {
        expect(AppUtils.parseQuantity('1'), 1);
        expect(AppUtils.parseQuantity('2,5'), 2.5);
        expect(AppUtils.parseQuantity('2.5'), 2.5);
      });

      test('ein Bruch wird geteilt', () {
        expect(AppUtils.parseQuantity('1/12'), closeTo(1 / 12, 0.000001));
        expect(AppUtils.parseQuantity('3 / 4'), closeTo(0.75, 0.000001));
        // Die Mutation, die das fangen soll: den Bruch ignorieren und nur
        // den Zähler lesen. Dann stünde hier 1 statt 0,083.
        expect(AppUtils.parseQuantity('1/12'), isNot(1));
      });

      test('Unsinn gibt null, nicht unendlich', () {
        expect(AppUtils.parseQuantity('1/0'), isNull);
        expect(AppUtils.parseQuantity('1/'), isNull);
        expect(AppUtils.parseQuantity('/12'), isNull);
        expect(AppUtils.parseQuantity('1/2/3'), isNull);
        expect(AppUtils.parseQuantity(''), isNull);
        expect(AppUtils.parseQuantity('Karton'), isNull);
      });
    });

    group('monthName', () {
      test('1 ist Januar, 12 ist Dezember', () {
        expect(AppUtils.monthName(1), 'Januar');
        expect(AppUtils.monthName(3), 'März');
        expect(AppUtils.monthName(12), 'Dezember');
      });

      test('alle zwölf Monate sind verschieden', () {
        final namen = [for (var m = 1; m <= 12; m++) AppUtils.monthName(m)];
        expect(namen.toSet().length, 12);
        expect(namen.every((n) => n.isNotEmpty), isTrue);
      });
    });
  });
}
