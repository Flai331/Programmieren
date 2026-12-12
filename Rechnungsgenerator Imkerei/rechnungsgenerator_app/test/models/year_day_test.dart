import 'package:beebrain/models/year_day.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Tag im Jahr ohne Jahreszahl. Hier hängt beides dran: der Stichtag
/// eines Gangs im Saisonplan und die Blütezeit im Blühkalender. Geht hier
/// eine Rechnung schief, verschiebt sich beides.
void main() {
  group('dayOfYear', () {
    test('der 1. Januar ist der erste Tag', () {
      expect(const YearDay(month: 1, day: 1).dayOfYear, 1);
    });

    test('der 31. Dezember ist der 365.', () {
      expect(const YearDay(month: 12, day: 31).dayOfYear, 365);
    });

    test('der 1. März ist der 60. — gerechnet ohne Schalttag', () {
      // 31 Tage Januar + 28 Tage Februar + 1 = 60. Würde in einem
      // Schaltjahr gerechnet, wäre es der 61. und zwei Jahre wären um
      // einen Tag verschoben, ohne dass draußen etwas anders war.
      expect(const YearDay(month: 3, day: 1).dayOfYear, 60);
    });

    test('der 29. Februar zählt wie der 28.', () {
      expect(const YearDay(month: 2, day: 29).dayOfYear,
          const YearDay(month: 2, day: 28).dayOfYear);
    });
  });

  group('fromDayOfYear', () {
    test('ist die Umkehrung von dayOfYear', () {
      for (final tag in [1, 60, 100, 200, 365]) {
        expect(YearDay.fromDayOfYear(tag).dayOfYear, tag);
      }
    });

    test('der 366. läuft auf den 1. Januar um', () {
      expect(YearDay.fromDayOfYear(366), const YearDay(month: 1, day: 1));
    });

    test('der 0. läuft auf den 31. Dezember zurück', () {
      expect(YearDay.fromDayOfYear(0), const YearDay(month: 12, day: 31));
    });

    test('ein Wert weit über dem Jahr landet nicht im Leeren', () {
      expect(YearDay.fromDayOfYear(800).dayOfYear, inInclusiveRange(1, 365));
      expect(YearDay.fromDayOfYear(-40).dayOfYear, inInclusiveRange(1, 365));
    });
  });

  group('isIn', () {
    const von = YearDay(month: 6, day: 1);
    const bis = YearDay(month: 6, day: 10);

    test('ein Tag mitten im Zeitraum liegt drin', () {
      expect(const YearDay(month: 6, day: 5).isIn(von, bis), isTrue);
    });

    test('beide Grenzen gehören dazu', () {
      expect(von.isIn(von, bis), isTrue);
      expect(bis.isIn(von, bis), isTrue);
    });

    test('ein Tag davor oder danach liegt draußen', () {
      expect(const YearDay(month: 5, day: 31).isIn(von, bis), isFalse);
      expect(const YearDay(month: 6, day: 11).isIn(von, bis), isFalse);
    });

    group('über den Jahreswechsel — die Haselnuss blüht von Dezember '
        'bis Februar', () {
      const winterVon = YearDay(month: 12, day: 20);
      const winterBis = YearDay(month: 2, day: 20);

      test('der Januar liegt drin', () {
        expect(
            const YearDay(month: 1, day: 10).isIn(winterVon, winterBis),
            isTrue);
      });

      test('beide Grenzen gehören dazu', () {
        expect(winterVon.isIn(winterVon, winterBis), isTrue);
        expect(winterBis.isIn(winterVon, winterBis), isTrue);
      });

      test('der Sommer liegt draußen', () {
        expect(
            const YearDay(month: 7, day: 1).isIn(winterVon, winterBis),
            isFalse);
      });

      test('der Tag nach dem Ende liegt draußen', () {
        expect(
            const YearDay(month: 2, day: 21).isIn(winterVon, winterBis),
            isFalse);
      });
    });
  });

  group('daysUntil', () {
    test('derselbe Tag sind null Tage', () {
      const tag = YearDay(month: 5, day: 5);
      expect(tag.daysUntil(tag), 0);
    });

    test('zählt vorwärts', () {
      expect(
          const YearDay(month: 6, day: 1)
              .daysUntil(const YearDay(month: 6, day: 11)),
          10);
    });

    test('zählt auch über den Jahreswechsel vorwärts', () {
      expect(
          const YearDay(month: 12, day: 25)
              .daysUntil(const YearDay(month: 1, day: 1)),
          7);
    });

    test('rückwärts gibt es nicht — der Rest des Jahres wird gezählt', () {
      expect(
          const YearDay(month: 6, day: 11)
              .daysUntil(const YearDay(month: 6, day: 1)),
          355);
    });

    test('bleibt immer zwischen 0 und 364', () {
      const anker = YearDay(month: 3, day: 15);
      for (var t = 1; t <= 365; t++) {
        final abstand = anker.daysUntil(YearDay.fromDayOfYear(t));
        expect(abstand, inInclusiveRange(0, 364));
      }
    });
  });

  group('inYear', () {
    test('gibt das Datum im gewünschten Jahr', () {
      expect(const YearDay(month: 3, day: 15).inYear(2026),
          DateTime(2026, 3, 15));
    });

    test('ein Tag, den der Monat nicht hat, rutscht auf dessen Ende', () {
      // Der 31. Februar darf nicht in den März rutschen.
      expect(const YearDay(month: 2, day: 31).inYear(2026),
          DateTime(2026, 2, 28));
    });

    test('im Schaltjahr hat der Februar 29 Tage', () {
      expect(const YearDay(month: 2, day: 31).inYear(2028),
          DateTime(2028, 2, 29));
    });

    test('der Dezember rutscht nicht ins nächste Jahr', () {
      expect(const YearDay(month: 12, day: 31).inYear(2026),
          DateTime(2026, 12, 31));
    });
  });

  group('parse', () {
    test('liest einen gespeicherten Tag', () {
      expect(YearDay.parse('3-15'), const YearDay(month: 3, day: 15));
    });

    test('liest zurück, was stored geschrieben hat', () {
      const tag = YearDay(month: 11, day: 7);
      expect(YearDay.parse(tag.stored), tag);
    });

    test('null, leer und Unleserliches geben null', () {
      expect(YearDay.parse(null), isNull);
      expect(YearDay.parse(''), isNull);
      expect(YearDay.parse('   '), isNull);
      expect(YearDay.parse('Frühling'), isNull);
      expect(YearDay.parse('3'), isNull);
      expect(YearDay.parse('3-15-1'), isNull);
    });

    test('ein unmöglicher Monat oder Tag gibt null', () {
      expect(YearDay.parse('13-1'), isNull);
      expect(YearDay.parse('0-1'), isNull);
      expect(YearDay.parse('3-0'), isNull);
      expect(YearDay.parse('3-32'), isNull);
    });
  });

  test('label schreibt den Monat aus', () {
    expect(const YearDay(month: 3, day: 15).label, '15. März');
  });

  test('zwei gleiche Tage sind gleich und haben denselben hashCode', () {
    const a = YearDay(month: 7, day: 4);
    const b = YearDay(month: 7, day: 4);
    const c = YearDay(month: 4, day: 7);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(c));
  });

  test('of nimmt die Jahreszahl weg', () {
    expect(YearDay.of(DateTime(2026, 5, 5, 14, 30)),
        const YearDay(month: 5, day: 5));
  });
}
