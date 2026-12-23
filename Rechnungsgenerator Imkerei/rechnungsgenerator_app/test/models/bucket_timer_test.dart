import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';

/// Die Uhr am Eimer – reine Rechnung, ohne Datenbank.
///
/// Gespeichert werden Start, Abstand, Anzahl und Ende. Alles, was sich
/// daraus ergibt – Fälligkeiten, der nächste Schritt, der Satz am Eimer –,
/// steht hier und ist ohne Gerät prüfbar.
void main() {
  final start = DateTime(2026, 11, 24, 10);

  /// Ein Intervall vom Melitherm: alle 30 Minuten, 7 Mal.
  BucketTimerModel intervall({String id = 'u1'}) => BucketTimerModel(
        id: id,
        bucketId: 'b1',
        label: 'Melitherm',
        startedAt: start,
        intervalMinutes: 30,
        repeats: 7,
        createdAt: start,
      );

  /// Eine einmalige Maßnahme: nach 6 Stunden drehen.
  BucketTimerModel massnahme() => BucketTimerModel(
        id: 'u2',
        bucketId: 'b1',
        label: 'Eimer drehen',
        startedAt: start,
        intervalMinutes: 360,
        repeats: 1,
        createdAt: start,
      );

  group('Fälligkeiten', () {
    test('ein Intervall wird alle 30 Minuten fällig, siebenmal', () {
      expect(intervall().dueTimes, [
        DateTime(2026, 11, 24, 10, 30),
        DateTime(2026, 11, 24, 11),
        DateTime(2026, 11, 24, 11, 30),
        DateTime(2026, 11, 24, 12),
        DateTime(2026, 11, 24, 12, 30),
        DateTime(2026, 11, 24, 13),
        DateTime(2026, 11, 24, 13, 30),
      ]);
    });

    test('die letzte Fälligkeit ist 13:30', () {
      expect(intervall().lastDueAt, DateTime(2026, 11, 24, 13, 30));
    });

    test('um 11:05 ist Schritt 3 der nächste offene', () {
      final jetzt = DateTime(2026, 11, 24, 11, 5);
      expect(intervall().nextStep(jetzt), 3);
      expect(intervall().isFinished(jetzt), isFalse);
      // Wie viele schon vorbei sind, steht im nächsten offenen Schritt: Vor
      // Schritt 3 liegen zwei. Bis Build 93 rechnete `passedSteps` dasselbe
      // ein zweites Mal aus, gefragt hat es in der App nie jemand.
    });

    test('vor der ersten Zeit ist Schritt 1 offen, nichts vorbei', () {
      final jetzt = DateTime(2026, 11, 24, 9);
      expect(intervall().nextStep(jetzt), 1);
      expect(intervall().isFinished(jetzt), isFalse);
    });

    test('nach der letzten Zeit ist nichts mehr offen', () {
      final jetzt = DateTime(2026, 11, 24, 13, 45);
      expect(intervall().nextStep(jetzt), isNull);
      expect(intervall().isFinished(jetzt), isTrue);
    });

    test('auf die Minute der letzten Zeit ist die Uhr schon durch', () {
      // `isAfter` ist streng: Eine Fälligkeit, die genau jetzt ist, zählt
      // nicht mehr als offen.
      final jetzt = DateTime(2026, 11, 24, 13, 30);
      expect(intervall().nextStep(jetzt), isNull);
      expect(intervall().isFinished(jetzt), isTrue);
    });

    test('eine einmalige Maßnahme ist nach 6 h, fällig um 16:00', () {
      final u = massnahme();
      expect(u.readableSchedule, 'nach 6 h');
      expect(u.dueTimes, [DateTime(2026, 11, 24, 16)]);
      expect(u.lastDueAt, DateTime(2026, 11, 24, 16));
      expect(u.nextStep(DateTime(2026, 11, 24, 12)), 1);
    });
  });

  group('Weckzeiten (Kennungen)', () {
    test('alarmKinds hat so viele Einträge wie repeats, alle verschieden', () {
      final kennungen = intervall().alarmKinds;
      expect(kennungen, hasLength(7));
      expect(kennungen.toSet(), hasLength(7));
    });

    test('alarmKindOf trägt Kennung und Schritt', () {
      expect(intervall().alarmKindOf(3), 'uhr:u1#3');
    });

    test('eine einmalige Maßnahme hat genau eine Kennung', () {
      expect(massnahme().alarmKinds, ['uhr:u2#1']);
    });

    test('Kennungen zweier Uhren kollidieren nicht', () {
      final andere = intervall(id: 'u9').alarmKinds.toSet();
      expect(intervall().alarmKinds.toSet().intersection(andere), isEmpty);
    });
  });

  group('Der Satz am Eimer', () {
    final am1105 = DateTime(2026, 11, 24, 11, 5);

    test('Intervall: „alle 30 min, 7 ×“ und „noch 25 min (3 von 7)“', () {
      expect(intervall().readableSchedule, 'alle 30 min, 7 ×');
      expect(intervall().readableNext(am1105), 'noch 25 min (3 von 7)');
    });

    test('unter einer Minute Rest steht „fällig“', () {
      // Gemessen am Code: `inMinutes < 1` – eine halbe Minute ist „fällig".
      expect(intervall().readableNext(DateTime(2026, 11, 24, 11, 29, 30)),
          'fällig (3 von 7)');
    });

    test('genau eine Minute Rest steht noch als „noch 1 min“', () {
      // Die Grenze liegt bei unter einer Minute, nicht bei einer Minute:
      // Bei 11:29 sind es noch volle 60 Sekunden bis 11:30.
      expect(intervall().readableNext(DateTime(2026, 11, 24, 11, 29)),
          'noch 1 min (3 von 7)');
    });

    test('nach allen Zeiten steht „durch“', () {
      expect(intervall().readableNext(DateTime(2026, 11, 24, 13, 45)), 'durch');
    });

    test('eine einmalige Maßnahme nennt die Stunden ohne Schrittzahl', () {
      final u = massnahme();
      expect(u.readableNext(DateTime(2026, 11, 24, 12)), 'noch 4 h');
      expect(u.readableNext(DateTime(2026, 11, 24, 16, 30)), 'durch');
    });

    test('Dauern: 30 min, 6 h, 1 h 30 min', () {
      expect(BucketTimerModel.readableMinutes(30), '30 min');
      expect(BucketTimerModel.readableMinutes(360), '6 h');
      expect(BucketTimerModel.readableMinutes(90), '1 h 30 min');
    });
  });

  group('Speichern', () {
    test('toMap und fromMap ergeben dieselbe Zeile – ohne Ende', () {
      final u = intervall();
      final zurueck = BucketTimerModel.fromMap(u.toMap());

      expect(zurueck.toMap(), u.toMap());
      expect(zurueck.doneAt, isNull);
      expect(zurueck.toMap()['done_at'], isNull);
      expect(zurueck.startedAt, start);
      expect(zurueck.intervalMinutes, 30);
      expect(zurueck.repeats, 7);
    });

    test('toMap und fromMap ergeben dieselbe Zeile – mit Ende', () {
      final ende = DateTime(2026, 11, 24, 12, 15);
      final u = intervall().copyWith(doneAt: ende);
      final zurueck = BucketTimerModel.fromMap(u.toMap());

      expect(zurueck.toMap(), u.toMap());
      expect(zurueck.doneAt, ende);
    });

    test('isRunning ist falsch, sobald doneAt steht', () {
      final u = intervall();
      expect(u.isRunning, isTrue);
      expect(u.copyWith(doneAt: DateTime(2026, 11, 24, 12)).isRunning, isFalse);
    });
  });
}
