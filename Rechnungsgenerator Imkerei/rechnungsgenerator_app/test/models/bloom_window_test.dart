import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Kernregel des Blühkalenders: aus einem eingetragenen Zeitraum und
/// einzelnen Beobachtungen wird eine Blütezeit gerechnet. Nichts davon ist
/// gespeichert — geht die Rechnung schief, steht im Kalender eine erfundene
/// Zahl.
void main() {
  var zaehler = 0;
  BloomSpan zeitraum(
    String pflanze,
    String? stand,
    YearDay von,
    YearDay bis,
  ) {
    zaehler++;
    return BloomSpan(
      id: 'z$zaehler',
      plant: pflanze,
      location: stand,
      from: von,
      to: bis,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  BloomSighting beobachtung(
    String pflanze,
    String stand,
    DateTime tag, {
    bool beginn = true,
  }) {
    zaehler++;
    return BloomSighting(
      id: 'b$zaehler',
      plant: pflanze,
      location: stand,
      kind: beginn ? BloomSighting.begins : BloomSighting.ends,
      seenOn: tag,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  group('Mittelung auf dem Kreis', () {
    test('zwei Beobachtungen werden gemittelt', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Raps', 'Hausstand', DateTime(2025, 5, 1)),
        beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 11)),
      ]).single;
      expect(f.seenFrom, const YearDay(month: 5, day: 6));
      expect(f.beginCount, 2);
      expect(f.beginSpread, 10);
      expect(f.scattered, isFalse);
    });

    test('über den Jahreswechsel gemittelt kommt der Dezember, nicht '
        'der Juni', () {
      // Der Mittelwert aus dem 20. Dezember und dem 5. Januar wäre
      // rechnerisch der Juni — und draußen Unsinn.
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Haselnuss', 'Hausstand', DateTime(2025, 12, 20)),
        beobachtung('Haselnuss', 'Hausstand', DateTime(2026, 1, 5)),
      ]).single;
      expect(f.seenFrom, const YearDay(month: 12, day: 28));
      expect(f.beginSpread, 16);
      expect(f.scattered, isFalse);
    });

    test('der Anker ist die erste Beobachtung, die Reihenfolge ändert '
        'nichts', () {
      final vorwaerts = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Haselnuss', 'Hausstand', DateTime(2025, 12, 20)),
        beobachtung('Haselnuss', 'Hausstand', DateTime(2026, 1, 5)),
      ]).single;
      final rueckwaerts = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Haselnuss', 'Hausstand', DateTime(2026, 1, 5)),
        beobachtung('Haselnuss', 'Hausstand', DateTime(2025, 12, 20)),
      ]).single;
      expect(rueckwaerts.seenFrom, vorwaerts.seenFrom);
    });

    test('eine einzelne Beobachtung gilt für sich', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Linde', 'Hausstand', DateTime(2026, 6, 20)),
      ]).single;
      expect(f.seenFrom, const YearDay(month: 6, day: 20));
      expect(f.beginCount, 1);
      expect(f.beginSpread, 0);
    });

    test('mehr als 60 Tage auseinander wird nicht gemittelt', () {
      // Eine Blüte dauert keine zwei Monate: Da ist eine Zahl verrutscht,
      // und ein Tag genau dazwischen wäre erfunden.
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Raps', 'Hausstand', DateTime(2025, 3, 1)),
        beobachtung('Raps', 'Hausstand', DateTime(2026, 6, 1)),
      ]).single;
      expect(f.scattered, isTrue);
      expect(f.seenFrom, isNull);
      expect(f.beginSpread, 92);
      expect(f.beginCount, 2);
    });

    test('genau 60 Tage auseinander wird noch gemittelt', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Raps', 'Hausstand', DateTime(2026, 4, 1)),
        beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 31)),
      ]).single;
      expect(f.beginSpread, 60);
      expect(f.scattered, isFalse);
      expect(f.seenFrom, isNotNull);
    });

    test('Beginn und Ende werden getrennt gemittelt', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 1)),
        beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 20),
            beginn: false),
      ]).single;
      expect(f.seenFrom, const YearDay(month: 5, day: 1));
      expect(f.seenTo, const YearDay(month: 5, day: 20));
      expect(f.beginCount, 1);
      expect(f.endCount, 1);
    });

    test('streuen nur die Enden, ist das Fenster trotzdem auffällig', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 1)),
        beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 20),
            beginn: false),
        beobachtung('Raps', 'Hausstand', DateTime(2026, 9, 20),
            beginn: false),
      ]).single;
      expect(f.scattered, isTrue);
      expect(f.seenFrom, const YearDay(month: 5, day: 1));
      expect(f.seenTo, isNull);
    });
  });

  group('Beobachtung schlägt Handeingabe', () {
    test('gibt es eine Beobachtung, gilt sie und nicht der Eintrag', () {
      final f = BloomWindow.build(
        spans: [
          zeitraum('Raps', 'Hausstand', const YearDay(month: 4, day: 20),
              const YearDay(month: 5, day: 20)),
        ],
        sightings: [
          beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 1)),
        ],
      ).single;
      expect(f.from, const YearDay(month: 5, day: 1));
      expect(f.to, const YearDay(month: 5, day: 20), reason: 'das Ende ist '
          'nicht beobachtet, also gilt der Eintrag');
      expect(f.source, 'beobachtet, Eintrag als Grundlage');
      expect(f.own, isNotNull);
    });

    test('ist allein das Ende beobachtet, gilt es und der Beginn bleibt '
        'der Eintrag', () {
      // Das Gegenstück zum Test darüber: Auch beim Ende schlägt das, was er
      // draußen gesehen hat, die Zahl aus dem Blatt.
      final f = BloomWindow.build(
        spans: [
          zeitraum('Raps', 'Hausstand', const YearDay(month: 4, day: 20),
              const YearDay(month: 5, day: 20)),
        ],
        sightings: [
          beobachtung('Raps', 'Hausstand', DateTime(2026, 6, 2),
              beginn: false),
        ],
      ).single;
      expect(f.to, const YearDay(month: 6, day: 2),
          reason: 'das beobachtete Ende schlägt den Eintrag');
      expect(f.from, const YearDay(month: 4, day: 20),
          reason: 'der Beginn ist nicht beobachtet');
      expect(f.source, 'beobachtet, Eintrag als Grundlage');
    });

    test('ohne Beobachtung gilt der Eintrag', () {
      final f = BloomWindow.build(
        spans: [
          zeitraum('Raps', 'Hausstand', const YearDay(month: 4, day: 20),
              const YearDay(month: 5, day: 20)),
        ],
        sightings: const [],
      ).single;
      expect(f.from, const YearDay(month: 4, day: 20));
      expect(f.to, const YearDay(month: 5, day: 20));
      expect(f.source, 'von dir eingetragen');
      expect(f.sightingCount, 0);
    });

    test('ohne Eintrag gelten allein die Beobachtungen', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Linde', 'Hausstand', DateTime(2026, 6, 20)),
        beobachtung('Linde', 'Hausstand', DateTime(2026, 7, 10),
            beginn: false),
      ]).single;
      expect(f.own, isNull);
      expect(f.source, 'aus deinen Beobachtungen');
      expect(f.hasSpan, isTrue);
    });

    test('streuen die Beobachtungen, gilt der Eintrag und sagt es', () {
      final f = BloomWindow.build(
        spans: [
          zeitraum('Raps', 'Hausstand', const YearDay(month: 4, day: 20),
              const YearDay(month: 5, day: 20)),
        ],
        sightings: [
          beobachtung('Raps', 'Hausstand', DateTime(2025, 3, 1)),
          beobachtung('Raps', 'Hausstand', DateTime(2026, 6, 1)),
        ],
      ).single;
      expect(f.from, const YearDay(month: 4, day: 20));
      expect(f.source, contains('zu weit auseinander'));
    });

    test('ein beobachteter Beginn ohne Ende ist noch kein Zeitraum', () {
      final f = BloomWindow.build(spans: const [], sightings: [
        beobachtung('Linde', 'Hausstand', DateTime(2026, 6, 20)),
      ]).single;
      expect(f.hasSpan, isFalse);
      expect(f.statusOn(const YearDay(month: 6, day: 25)), isNull);
    });
  });

  group('statusOn', () {
    final f = BloomWindow.build(
      spans: [
        zeitraum('Raps', 'Hausstand', const YearDay(month: 6, day: 1),
            const YearDay(month: 6, day: 10)),
      ],
      sightings: const [],
    ).single;

    test('mitten in der Blüte: blüht seit …', () {
      final s = f.statusOn(const YearDay(month: 6, day: 5))!;
      expect(s.phase, BloomPhase.blooming);
      expect(s.days, 4);
      expect(s.label, 'blüht seit 4 Tagen');
      expect(s.isBlooming, isTrue);
    });

    test('am ersten Tag: blüht seit heute', () {
      final s = f.statusOn(const YearDay(month: 6, day: 1))!;
      expect(s.phase, BloomPhase.blooming);
      expect(s.label, 'blüht seit heute');
    });

    test('am letzten Tag blüht es noch', () {
      expect(f.statusOn(const YearDay(month: 6, day: 10))!.isBlooming,
          isTrue);
    });

    test('davor: blüht in …', () {
      final s = f.statusOn(const YearDay(month: 5, day: 21))!;
      expect(s.phase, BloomPhase.coming);
      expect(s.days, 11);
      expect(s.label, 'blüht in 11 Tagen');
    });

    test('einen Tag vorher heißt es „1 Tag" und nicht „1 Tagen"', () {
      expect(f.statusOn(const YearDay(month: 5, day: 31))!.label,
          'blüht in 1 Tag');
    });

    test('danach: verblüht seit …', () {
      final s = f.statusOn(const YearDay(month: 6, day: 30))!;
      expect(s.phase, BloomPhase.over);
      expect(s.days, 20);
      expect(s.label, 'verblüht seit 20 Tagen');
    });

    test('am Tag nach dem Ende ist es ein Tag und nicht null', () {
      // Null Tage gibt es nur in der Blüte: Am letzten Blühtag blüht es
      // noch, also fängt „verblüht" bei einem Tag an.
      final s = f.statusOn(const YearDay(month: 6, day: 11))!;
      expect(s.phase, BloomPhase.over);
      expect(s.days, 1);
      expect(s.label, 'verblüht seit 1 Tag');
    });

    test('bei Gleichstand gilt „kommt noch"', () {
      // Vom 5. Dezember sind es 178 Tage bis zum 1. Juni und 178 Tage seit
      // dem 10. Juni. Dann ist die Auskunft, die der Imker braucht, die
      // kommende Blüte.
      final s = f.statusOn(const YearDay(month: 12, day: 5))!;
      expect(s.phase, BloomPhase.coming);
      expect(s.days, 178);
    });

    test('ein Zeitraum über den Jahreswechsel blüht im Januar', () {
      final winter = BloomWindow.build(
        spans: [
          zeitraum('Haselnuss', 'Hausstand',
              const YearDay(month: 12, day: 20),
              const YearDay(month: 2, day: 20)),
        ],
        sightings: const [],
      ).single;
      expect(winter.statusOn(const YearDay(month: 1, day: 10))!.phase,
          BloomPhase.blooming);
      expect(winter.statusOn(const YearDay(month: 1, day: 10))!.days, 21);
      expect(winter.statusOn(const YearDay(month: 7, day: 1))!.phase,
          isNot(BloomPhase.blooming));
    });
  });

  group('build', () {
    test('je Pflanze und Stand ein Fenster', () {
      final fenster = BloomWindow.build(
        spans: [
          zeitraum('Raps', 'Hausstand', const YearDay(month: 5, day: 1),
              const YearDay(month: 5, day: 20)),
          zeitraum('Raps', 'Moorstand', const YearDay(month: 5, day: 10),
              const YearDay(month: 5, day: 30)),
        ],
        sightings: const [],
      );
      expect(fenster.length, 2);
      expect(fenster.map((f) => f.location), containsAll(
          ['Hausstand', 'Moorstand']));
    });

    test('ein Zeitraum ohne Stand ist die Grundlage für einen Stand, an '
        'dem beobachtet wurde', () {
      final fenster = BloomWindow.build(
        spans: [
          zeitraum('Linde', null, const YearDay(month: 6, day: 20),
              const YearDay(month: 7, day: 10)),
        ],
        sightings: [
          beobachtung('Linde', 'Hausstand', DateTime(2026, 6, 25)),
        ],
      );
      expect(fenster.length, 2, reason: 'das allgemeine Fenster bleibt '
          'daneben stehen');
      final amStand = fenster.firstWhere((f) => f.location == 'Hausstand');
      expect(amStand.own, isNotNull, reason: 'der allgemeine Zeitraum ist '
          'die Grundlage');
      expect(amStand.from, const YearDay(month: 6, day: 25),
          reason: 'die Beobachtung schlägt ihn');
      expect(amStand.to, const YearDay(month: 7, day: 10),
          reason: 'das Ende kommt aus dem allgemeinen Zeitraum');
    });

    test('gibt es einen eigenen Zeitraum, gilt dieser und nicht der '
        'allgemeine', () {
      final fenster = BloomWindow.build(
        spans: [
          zeitraum('Linde', null, const YearDay(month: 6, day: 20),
              const YearDay(month: 7, day: 10)),
          zeitraum('Linde', 'Moorstand', const YearDay(month: 7, day: 1),
              const YearDay(month: 7, day: 20)),
        ],
        sightings: const [],
      );
      final amStand = fenster.firstWhere((f) => f.location == 'Moorstand');
      expect(amStand.from, const YearDay(month: 7, day: 1));
      expect(amStand.to, const YearDay(month: 7, day: 20));
    });

    test('ein Zeitraum ohne Stand steht für sich, solange nichts '
        'beobachtet ist', () {
      final fenster = BloomWindow.build(
        spans: [
          zeitraum('Linde', null, const YearDay(month: 6, day: 20),
              const YearDay(month: 7, day: 10)),
        ],
        sightings: const [],
      );
      expect(fenster.single.location, isNull);
      expect(fenster.single.hasSpan, isTrue);
    });

    test('eine Beobachtung an einem anderen Stand zählt nicht mit', () {
      final fenster = BloomWindow.build(
        spans: const [],
        sightings: [
          beobachtung('Raps', 'Hausstand', DateTime(2026, 5, 1)),
          beobachtung('Raps', 'Moorstand', DateTime(2026, 5, 20)),
        ],
      );
      expect(fenster.length, 2);
      expect(
          fenster.firstWhere((f) => f.location == 'Hausstand').seenFrom,
          const YearDay(month: 5, day: 1));
      expect(
          fenster.firstWhere((f) => f.location == 'Moorstand').seenFrom,
          const YearDay(month: 5, day: 20));
    });

    test('sortiert nach dem Beginn im Jahr', () {
      final fenster = BloomWindow.build(
        spans: [
          zeitraum('Linde', 'Hausstand', const YearDay(month: 6, day: 20),
              const YearDay(month: 7, day: 10)),
          zeitraum('Haselnuss', 'Hausstand',
              const YearDay(month: 2, day: 1),
              const YearDay(month: 3, day: 1)),
          zeitraum('Raps', 'Hausstand', const YearDay(month: 5, day: 1),
              const YearDay(month: 5, day: 20)),
        ],
        sightings: const [],
      );
      expect(fenster.map((f) => f.plant).toList(),
          ['Haselnuss', 'Raps', 'Linde']);
    });

    test('bei gleichem Beginn sortiert der Pflanzenname', () {
      final fenster = BloomWindow.build(
        spans: [
          zeitraum('Weide', 'Hausstand', const YearDay(month: 5, day: 1),
              const YearDay(month: 5, day: 20)),
          zeitraum('Ahorn', 'Hausstand', const YearDay(month: 5, day: 1),
              const YearDay(month: 5, day: 20)),
        ],
        sightings: const [],
      );
      expect(fenster.map((f) => f.plant).toList(), ['Ahorn', 'Weide']);
    });

    test('nichts eingetragen heißt kein Fenster', () {
      expect(BloomWindow.build(spans: const [], sightings: const []),
          isEmpty);
    });
  });
}
