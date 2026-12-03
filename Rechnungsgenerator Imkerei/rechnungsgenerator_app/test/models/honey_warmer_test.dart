import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';

/// Die Wärmeschrank-Uhr. Gespeichert wird nur, wann der Eimer hineinkam;
/// alles andere ist Rechnung – und genau die steht hier.
void main() {
  final rein = DateTime(2026, 11, 24, 9, 0);

  HoneyWarmer uhr({required bool schonMalDrin}) => HoneyWarmer(
        startedAt: rein,
        requiredHours: HoneyWarmer.hoursFor(wasInBefore: schonMalDrin),
      );

  group('Wie lange der Eimer braucht', () {
    test('beim ersten Mal 48 Stunden', () {
      expect(HoneyWarmer.hoursFor(wasInBefore: false), 48);
      expect(uhr(schonMalDrin: false).dueAt, DateTime(2026, 11, 26, 9, 0));
    });

    test('war er schon einmal drin, genügen 24', () {
      // Durchgewärmt braucht er weniger – das ist der ganze Grund für die
      // Unterscheidung.
      expect(HoneyWarmer.hoursFor(wasInBefore: true), 24);
      expect(uhr(schonMalDrin: true).dueAt, DateTime(2026, 11, 25, 9, 0));
    });

    test('der zweite Durchgang ist kürzer als der erste', () {
      expect(HoneyWarmer.repeatHours, lessThan(HoneyWarmer.firstHours));
    });
  });

  group('Stand der Uhr', () {
    final u = uhr(schonMalDrin: false); // fertig am 26.11. um 9:00

    test('nennt die verstrichene Zeit', () {
      expect(u.elapsed(DateTime(2026, 11, 24, 23, 0)).inHours, 14);
    });

    test('nennt die Restzeit', () {
      expect(u.remaining(DateTime(2026, 11, 24, 23, 0)).inHours, 34);
    });

    test('ist vor der Zeit nicht fällig', () {
      expect(u.isDue(DateTime(2026, 11, 26, 8, 59)), isFalse);
    });

    test('ist auf die Minute genau fällig', () {
      expect(u.isDue(DateTime(2026, 11, 26, 9, 0)), isTrue);
    });

    test('bleibt danach fällig', () {
      expect(u.isDue(DateTime(2026, 12, 1)), isTrue);
      expect(u.remaining(DateTime(2026, 12, 1)).isNegative, isTrue);
    });
  });

  group('Was am Eimer steht', () {
    final u = uhr(schonMalDrin: false); // fertig am 26.11. um 9:00

    test('Stunden, solange es Stunden sind', () {
      expect(u.readableRemaining(DateTime(2026, 11, 24, 23, 0)), 'noch 34 h');
      expect(u.readableRemaining(DateTime(2026, 11, 26, 7, 30)), 'noch 1 h');
    });

    test('Minuten in der letzten Stunde', () {
      expect(u.readableRemaining(DateTime(2026, 11, 26, 8, 15)), 'noch 45 min');
      expect(u.readableRemaining(DateTime(2026, 11, 26, 8, 59)), 'noch 1 min');
    });

    test('„fällig", sobald die Zeit um ist', () {
      // Genau bei null nicht „noch 0 min" – das wäre eine Zumutung.
      expect(u.readableRemaining(DateTime(2026, 11, 26, 9, 0)), 'fällig');
      expect(u.readableRemaining(DateTime(2026, 11, 26, 9, 30)), 'fällig');
    });

    test('nennt die Überfälligkeit in Stunden', () {
      expect(u.readableRemaining(DateTime(2026, 11, 26, 12, 0)),
          'seit 3 h fällig');
      expect(u.readableRemaining(DateTime(2026, 11, 27, 9, 0)),
          'seit 24 h fällig');
    });
  });

  group('Die Uhr aus dem Verlauf', () {
    // Der Verlauf kommt aus der Datenbank nach Datum absteigend – die
    // Rechnung darf sich darauf nicht verlassen, also steht hier bewusst
    // beides durcheinander.
    HoneyBucketEventModel ereignis(String kind, DateTime wann) =>
        HoneyBucketEventModel(
          id: '$kind-${wann.millisecondsSinceEpoch}',
          bucketId: 'b1',
          date: wann,
          kind: kind,
          createdAt: wann,
        );

    final ein1 = ereignis(HoneyEventKinds.warmerIn, DateTime(2026, 11, 20, 8));
    final aus1 = ereignis(HoneyEventKinds.warmerOut, DateTime(2026, 11, 22, 8));
    final ein2 = ereignis(HoneyEventKinds.warmerIn, DateTime(2026, 11, 24, 9));
    final aus2 = ereignis(HoneyEventKinds.warmerOut, DateTime(2026, 11, 25, 9));
    final anderes =
        ereignis(HoneyEventKinds.state, DateTime(2026, 11, 23, 12));

    tearDown(HoneyWarmer.useDefaults);

    test('ohne Zeilen läuft keine Uhr', () {
      expect(HoneyWarmer.fromEvents(const []), isNull);
      expect(HoneyWarmer.fromEvents([anderes]), isNull);
    });

    test('ein Hineinstellen startet 48 Stunden', () {
      final uhr = HoneyWarmer.fromEvents([anderes, ein1]);
      expect(uhr, isNotNull);
      expect(uhr!.startedAt, ein1.date);
      expect(uhr.requiredHours, HoneyWarmer.defaultFirstHours);
      expect(uhr.dueAt, DateTime(2026, 11, 22, 8));
    });

    test('nach dem Herausnehmen läuft keine', () {
      expect(HoneyWarmer.fromEvents([aus1, ein1]), isNull);
      expect(HoneyWarmer.fromEvents([aus2, ein2, aus1, ein1]), isNull);
    });

    test('der zweite Durchgang braucht nur 24 Stunden', () {
      // Genau das ist die Entscheidung dahinter: 48 beim ersten Mal, 24
      // wenn der Eimer schon einmal drin war.
      final uhr = HoneyWarmer.fromEvents([ein2, aus1, ein1]);
      expect(uhr, isNotNull);
      expect(uhr!.startedAt, ein2.date);
      expect(uhr.requiredHours, HoneyWarmer.defaultRepeatHours);
      expect(uhr.dueAt, DateTime(2026, 11, 25, 9));
    });

    /// Wie [ereignis], aber mit einer Notiz – so steht „36 h" im Verlauf.
    HoneyBucketEventModel mitNotiz(String kind, DateTime wann, String notiz) =>
        HoneyBucketEventModel(
          id: '$kind-${wann.millisecondsSinceEpoch}-$notiz',
          bucketId: 'b1',
          date: wann,
          kind: kind,
          note: notiz,
          createdAt: wann,
        );

    test('die Stunden aus der Notiz gehen vor der Regel', () {
      // Die Regel gäbe beim ersten Mal 48. Steht „36 h" in der Notiz, gilt
      // 36 – die Notiz ist die Angabe, mit der die Uhr gestartet wurde.
      final ein36 = mitNotiz(
          HoneyEventKinds.warmerIn, DateTime(2026, 11, 24, 9), '36 h');
      final uhr = HoneyWarmer.fromEvents([ein36]);
      expect(uhr, isNotNull);
      expect(uhr!.requiredHours, 36, reason: 'nicht 48, wie die Regel sagt');
      expect(uhr.dueAt, DateTime(2026, 11, 25, 21));
    });

    test('auch im zweiten Durchgang gewinnt die Notiz gegen die 24 der Regel',
        () {
      final ein12 = mitNotiz(
          HoneyEventKinds.warmerIn, DateTime(2026, 11, 24, 9), '12 h');
      final uhr = HoneyWarmer.fromEvents([ein12, aus1]);
      expect(uhr, isNotNull);
      expect(uhr!.requiredHours, 12, reason: 'nicht 24, wie die Regel sagt');
    });

    test('eine Notiz ohne brauchbare Stunden fällt auf die Regel zurück', () {
      // „0 h" ist keine Dauer: dann gilt, was die Regel sagt – beim ersten
      // Mal 48.
      final ein0 = mitNotiz(
          HoneyEventKinds.warmerIn, DateTime(2026, 11, 24, 9), '0 h');
      final uhr = HoneyWarmer.fromEvents([ein0]);
      expect(uhr, isNotNull);
      expect(uhr!.requiredHours, HoneyWarmer.defaultFirstHours);
    });

    test('die Reihenfolge der Zeilen ist gleichgültig', () {
      final vorwaerts = HoneyWarmer.fromEvents([ein1, aus1, anderes, ein2]);
      final rueckwaerts = HoneyWarmer.fromEvents([ein2, anderes, aus1, ein1]);
      expect(vorwaerts!.startedAt, rueckwaerts!.startedAt);
      expect(vorwaerts.requiredHours, rueckwaerts.requiredHours);
    });

    test('war er schon einmal drin?', () {
      expect(HoneyWarmer.wasInBeforeFrom(const []), isFalse);
      expect(HoneyWarmer.wasInBeforeFrom([ein1]), isFalse,
          reason: 'drin, aber noch nie durchgewärmt heraus');
      expect(HoneyWarmer.wasInBeforeFrom([ein1, aus1]), isTrue);
    });
  });

  group('Die Stundenzahlen sind einstellbar', () {
    tearDown(HoneyWarmer.useDefaults);

    test('von Haus aus 48 und 24', () {
      expect(HoneyWarmer.firstHours, 48);
      expect(HoneyWarmer.repeatHours, 24);
    });

    test('eigene Zahlen gelten überall', () {
      HoneyWarmer.apply(firstHours: 12, repeatHours: 6);
      expect(HoneyWarmer.firstHours, 12);
      expect(HoneyWarmer.repeatHours, 6);
      expect(HoneyWarmer.hoursFor(wasInBefore: false), 12);
      expect(HoneyWarmer.hoursFor(wasInBefore: true), 6);

      final uhr = HoneyWarmer.fromEvents([
        HoneyBucketEventModel(
          id: 'e1',
          bucketId: 'b1',
          date: DateTime(2026, 11, 26, 8),
          kind: HoneyEventKinds.warmerIn,
          createdAt: DateTime(2026, 11, 26, 8),
        ),
      ]);
      expect(uhr!.requiredHours, 12);
      expect(uhr.dueAt, DateTime(2026, 11, 26, 20));
    });

    test('Unbrauchbares fällt auf die Vorgabe zurück', () {
      // Eine Uhr mit null Stunden wäre keine.
      for (final wert in [0.0, -5.0, 9999.0, double.nan]) {
        HoneyWarmer.apply(firstHours: wert, repeatHours: wert);
        expect(HoneyWarmer.firstHours, HoneyWarmer.defaultFirstHours,
            reason: '$wert');
        expect(HoneyWarmer.repeatHours, HoneyWarmer.defaultRepeatHours,
            reason: '$wert');
      }
    });

    test('nichts eingestellt heißt Vorgabe', () {
      HoneyWarmer.apply();
      expect(HoneyWarmer.firstHours, HoneyWarmer.defaultFirstHours);
      expect(HoneyWarmer.repeatHours, HoneyWarmer.defaultRepeatHours);
    });

    test('krumme Zahlen werden gerundet', () {
      HoneyWarmer.apply(firstHours: 36.6, repeatHours: 18.2);
      expect(HoneyWarmer.firstHours, 37);
      expect(HoneyWarmer.repeatHours, 18);
    });
  });

  group('Die Höchstdauer', () {
    tearDown(HoneyWarmer.useDefaults);

    test('von Haus aus 72 Stunden', () {
      // Ideal sind 35–38 °C und nie über 40 °C; üblich ist ein Tag, bei
      // großen Eimern 36–48 h. 72 h lässt den großen Eimer in Ruhe und fängt
      // das Vergessen ab.
      expect(HoneyWarmer.maxHours, 72);
      expect(HoneyWarmer.defaultMaxHours, 72);
    });

    test('rechnet gegen das Hineinstellen, nicht gegen die Fertigzeit', () {
      // Der Unterschied, auf den es ankommt: „fertig" nach 48 h, „zu lange"
      // nach 72 h – beide ab dem Hineinstellen.
      final u = uhr(schonMalDrin: false);
      expect(u.dueAt, DateTime(2026, 11, 26, 9));
      expect(u.tooLongAt, DateTime(2026, 11, 27, 9));
    });

    test('die Grenze selbst zählt schon als zu lange', () {
      final u = uhr(schonMalDrin: false);
      expect(u.isTooLong(DateTime(2026, 11, 27, 8, 59)), isFalse);
      expect(u.isTooLong(DateTime(2026, 11, 27, 9)), isTrue);
      expect(u.isTooLong(DateTime(2026, 11, 28, 9)), isTrue);
    });

    test('fertig heißt noch lange nicht zu lange', () {
      final u = uhr(schonMalDrin: false);
      final einenTagSpaeter = DateTime(2026, 11, 26, 10);
      expect(u.isDue(einenTagSpaeter), isTrue);
      expect(u.isTooLong(einenTagSpaeter), isFalse,
          reason: 'sonst käme die Warnung mit dem „fertig" zusammen');
    });

    test('eine eigene Zahl gilt', () {
      HoneyWarmer.apply(maxHours: 36);
      expect(HoneyWarmer.maxHours, 36);
      expect(uhr(schonMalDrin: false).tooLongAt, DateTime(2026, 11, 25, 21));
    });

    test('unbrauchbares fällt auf 72 zurück', () {
      for (final wert in [0.0, -5.0, 501.0, double.nan]) {
        HoneyWarmer.apply(maxHours: wert);
        expect(HoneyWarmer.maxHours, HoneyWarmer.defaultMaxHours,
            reason: '$wert');
      }
      HoneyWarmer.apply();
      expect(HoneyWarmer.maxHours, HoneyWarmer.defaultMaxHours);
    });

    test('useDefaults setzt auch die Höchstdauer zurück', () {
      HoneyWarmer.apply(maxHours: 100);
      expect(HoneyWarmer.maxHours, 100);
      HoneyWarmer.useDefaults();
      expect(HoneyWarmer.maxHours, 72);
    });

    test('die Dauer im Satz: Tage, wo es Tage sind', () {
      // Diese Zahl steht in der Meldung, und die liest der Imker nicht am
      // Schrank.
      expect(HoneyWarmer.readableDuration(72), '3 Tagen');
      expect(HoneyWarmer.readableDuration(24), 'einem Tag');
      expect(HoneyWarmer.readableDuration(30), '30 Stunden');
      expect(HoneyWarmer.readableDuration(1), 'einer Stunde');
    });
  });

  group('Die Stunden aus der Notiz (hoursFromNote)', () {
    test('„36 h" ergibt 36', () {
      expect(HoneyWarmer.hoursFromNote('36 h'), 36);
    });

    test('die Grenzen 1 und 500 gelten', () {
      expect(HoneyWarmer.hoursFromNote('1 h'), 1);
      expect(HoneyWarmer.hoursFromNote('500 h'), 500);
    });

    test('außerhalb von 1 bis 500 ergibt es nichts', () {
      expect(HoneyWarmer.hoursFromNote('0 h'), isNull);
      expect(HoneyWarmer.hoursFromNote('501 h'), isNull);
    });

    test('ohne Zahl oder ohne Notiz ergibt es nichts', () {
      expect(HoneyWarmer.hoursFromNote(null), isNull);
      expect(HoneyWarmer.hoursFromNote('Keller'), isNull);
      expect(HoneyWarmer.hoursFromNote(''), isNull);
    });
  });
}
