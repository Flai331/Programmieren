import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deutsche Schreibweise auf dem Beleg.
///
/// Bis Build 89 standen die Beträge im Rechnungs-PDF und in der Vorschau des
/// Editors als `1234.56 €` da: Punkt statt Komma, kein Tausenderpunkt. Auf
/// einer Rechnung, die an einen Kunden geht. Diese Tests halten fest, was
/// dastehen muss.
void main() {
  group('Beträge', () {
    test('Komma statt Punkt', () {
      expect(AppUtils.formatCurrency(8.5), contains(','));
      expect(AppUtils.formatCurrency(8.5), isNot(contains('8.5')));
    });

    test('immer zwei Nachkommastellen', () {
      expect(AppUtils.formatCurrency(8.5), contains('8,50'));
      expect(AppUtils.formatCurrency(12), contains('12,00'));
    });

    test('Tausender werden getrennt', () {
      final text = AppUtils.formatCurrency(1234.56);
      expect(text, contains('1.234,56'));
    });

    test('das Eurozeichen steht dabei', () {
      expect(AppUtils.formatCurrency(1), contains('€'));
    });

    test('null Euro ist nicht leer', () {
      expect(AppUtils.formatCurrency(0), contains('0,00'));
    });

    test('ein Minusbetrag bleibt negativ', () {
      expect(AppUtils.formatCurrency(-5), contains('-'));
      expect(AppUtils.formatCurrency(-5), contains('5,00'));
    });
  });

  group('Mengen und Steuersätze', () {
    test('ganze Zahlen ohne Nachkomma', () {
      expect(AppUtils.formatNumber(2), '2');
      expect(AppUtils.formatNumber(19), '19');
    });

    test('halbe Mengen mit Komma', () {
      expect(AppUtils.formatNumber(2.5), '2,5');
      expect(AppUtils.formatNumber(7.5), '7,5');
    });

    test('kein Punkt als Dezimaltrennzeichen', () {
      expect(AppUtils.formatNumber(2.5), isNot(contains('.')));
    });
  });

  group('Zahl aus einer Eingabe lesen', () {
    test('deutsche und englische Schreibweise werden beide verstanden', () {
      expect(AppUtils.parseNumber('12,5'), 12.5);
      expect(AppUtils.parseNumber('12.5'), 12.5);
    });

    test('leere Eingabe gibt nichts', () {
      expect(AppUtils.parseNumber(''), isNull);
      expect(AppUtils.parseNumber('   '), isNull);
    });

    test('was keine Zahl ist, gibt nichts', () {
      expect(AppUtils.parseNumber('zwei'), isNull);
    });

    test('hin und zurück bleibt dieselbe Zahl', () {
      expect(AppUtils.parseNumber(AppUtils.formatNumber(2.5)), 2.5);
    });
  });

  group('Datum', () {
    test('Tag.Monat.Jahr mit führenden Nullen', () {
      expect(AppUtils.formatDate(DateTime(2026, 3, 7)), '07.03.2026');
    });

    test('hin und zurück bleibt derselbe Tag', () {
      final tag = DateTime(2026, 12, 21);
      expect(AppUtils.parseDate(AppUtils.formatDate(tag)), tag);
    });

    test('was kein Datum ist, gibt nichts', () {
      expect(AppUtils.parseDate('irgendwas'), isNull);
    });
  });

  group('Zeile verschieben', () {
    test('nach hinten', () {
      expect(AppUtils.moveItem(['a', 'b', 'c'], 0, 2), ['b', 'c', 'a']);
    });

    test('nach vorn', () {
      expect(AppUtils.moveItem(['a', 'b', 'c'], 2, 0), ['c', 'a', 'b']);
    });

    test('um eine Stelle', () {
      expect(AppUtils.moveItem(['a', 'b', 'c'], 0, 1), ['b', 'a', 'c']);
    });

    test('an dieselbe Stelle ändert nichts', () {
      expect(AppUtils.moveItem(['a', 'b', 'c'], 1, 1), ['a', 'b', 'c']);
    });

    test('die ursprüngliche Liste bleibt unangetastet', () {
      final vorher = ['a', 'b', 'c'];
      AppUtils.moveItem(vorher, 0, 2);
      expect(vorher, ['a', 'b', 'c']);
    });

    test('eine Stelle, die es nicht gibt, ändert nichts', () {
      expect(AppUtils.moveItem(['a', 'b'], 5, 0), ['a', 'b']);
      expect(AppUtils.moveItem(['a', 'b'], -1, 0), ['a', 'b']);
    });

    test('ein Ziel hinter dem Ende hängt hinten an', () {
      expect(AppUtils.moveItem(['a', 'b', 'c'], 0, 9), ['b', 'c', 'a']);
    });

    test('eine leere Liste bleibt leer', () {
      expect(AppUtils.moveItem(<String>[], 0, 0), isEmpty);
    });
  });
}
