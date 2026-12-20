import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Termin an einer Schadensmeldung – gerechnet, ohne Datenbank.
///
/// Drei Regeln, die sonst erst am Stand auffallen:
///
/// * Ein Termin an einem **erledigten** Schaden zählt nicht mehr. Was
///   geflickt ist, ist nicht mehr fällig.
/// * Am Termin selbst ist noch nichts verstrichen – gerechnet wird auf
///   ganze Tage, nicht auf Stunden.
/// * Der Termin bleibt stehen, wenn der Schaden abgehakt wird: Was einmal
///   gemeldet wurde, wird nicht umgeschrieben.
void main() {
  RepairModel schaden({
    DateTime? dueAt,
    DateTime? fixedAt,
    String id = 'r1',
    double quantity = 2,
    String? place,
  }) =>
      RepairModel(
        id: id,
        itemId: 'p1',
        quantity: quantity,
        place: place,
        problem: 'Loch in der Beute',
        reportedAt: DateTime(2026, 5, 1, 8),
        dueAt: dueAt,
        fixedAt: fixedAt,
        createdAt: DateTime(2026, 5, 1, 8),
      );

  group('Steht ein Termin an?', () {
    test('ohne Termin nicht', () {
      expect(schaden().hasDue, isFalse);
      expect(schaden().dueLine(DateTime(2026, 5, 10)), isNull);
    });

    test('mit Termin am offenen Schaden ja', () {
      expect(schaden(dueAt: DateTime(2026, 5, 20)).hasDue, isTrue);
    });

    test('ein erledigter Schaden ist nicht mehr fällig', () {
      final s = schaden(
        dueAt: DateTime(2026, 5, 20),
        fixedAt: DateTime(2026, 5, 10),
      );
      expect(s.hasDue, isFalse,
          reason: 'was geflickt ist, ist nicht mehr fällig – auch wenn der '
              'Termin erst nächste Woche gewesen wäre');
      expect(s.isOverdue(DateTime(2026, 6, 1)), isFalse);
      expect(s.dueLine(DateTime(2026, 6, 1)), isNull);
    });
  });

  group('Verstrichen oder nicht', () {
    test('vor dem Termin nicht', () {
      final s = schaden(dueAt: DateTime(2026, 5, 20));
      expect(s.isOverdue(DateTime(2026, 5, 19, 23, 59)), isFalse);
      expect(s.overdueDays(DateTime(2026, 5, 19)), isNull);
    });

    test('am Termin selbst noch nicht', () {
      final s = schaden(dueAt: DateTime(2026, 5, 20));
      expect(s.isOverdue(DateTime(2026, 5, 20, 23, 30)), isFalse,
          reason: 'am Termin hat er den ganzen Tag Zeit');
      expect(s.dueLine(DateTime(2026, 5, 20, 7)), 'Termin heute');
    });

    test('am Tag danach ja, mit der Zahl der Tage', () {
      final s = schaden(dueAt: DateTime(2026, 5, 20));
      expect(s.isOverdue(DateTime(2026, 5, 21, 0, 1)), isTrue);
      expect(s.overdueDays(DateTime(2026, 5, 21)), 1);
      expect(s.dueLine(DateTime(2026, 5, 21)), 'Termin seit 1 Tag verstrichen');
      expect(s.overdueDays(DateTime(2026, 5, 24)), 4);
      expect(
          s.dueLine(DateTime(2026, 5, 24)), 'Termin seit 4 Tagen verstrichen');
    });

    test('ein Termin in der Zukunft steht mit Datum da', () {
      expect(schaden(dueAt: DateTime(2026, 5, 20)).dueLine(DateTime(2026, 5, 2)),
          'Termin 20.05.2026');
    });

    test('die Uhrzeit im Termin ändert nichts', () {
      final abends = schaden(dueAt: DateTime(2026, 5, 20, 23, 55));
      expect(abends.isOverdue(DateTime(2026, 5, 20, 6)), isFalse);
      expect(abends.dueLine(DateTime(2026, 5, 20, 6)), 'Termin heute');
    });
  });

  group('Den Termin ändern', () {
    test('withDue setzt ihn auf den Tagesanfang', () {
      final s = schaden().withDue(DateTime(2026, 5, 20, 17, 42));
      expect(s.dueAt, DateTime(2026, 5, 20));
    });

    test('withDue(null) nimmt ihn weg', () {
      final s = schaden(dueAt: DateTime(2026, 5, 20)).withDue(null);
      expect(s.dueAt, isNull);
      expect(s.hasDue, isFalse);
    });

    test('alles andere bleibt, wie es gemeldet wurde', () {
      final s = schaden(quantity: 3, place: 'Keller')
          .withDue(DateTime(2026, 5, 20));
      expect(s.id, 'r1');
      expect(s.quantity, 3);
      expect(s.place, 'Keller');
      expect(s.problem, 'Loch in der Beute');
      expect(s.reportedAt, DateTime(2026, 5, 1, 8));
    });

    test('abhaken lässt den Termin stehen', () {
      final s = schaden(dueAt: DateTime(2026, 5, 20))
          .fixedOn(DateTime(2026, 5, 18, 12));
      expect(s.dueAt, DateTime(2026, 5, 20),
          reason: 'wann es fällig war, bleibt in der Zeile stehen');
      expect(s.hasDue, isFalse, reason: 'fällig ist es trotzdem nicht mehr');
    });
  });

  group('Der Termin durch die Datenbank', () {
    test('kommt hin und zurück', () {
      final karte = schaden(dueAt: DateTime(2026, 5, 20)).toMap();
      expect(karte['due_at'], DateTime(2026, 5, 20).toIso8601String());
      expect(RepairModel.fromMap(karte).dueAt, DateTime(2026, 5, 20));
    });

    test('eine Zeile ohne Termin bleibt ohne – auch aus v40', () {
      final karte = schaden().toMap()..remove('due_at');
      expect(RepairModel.fromMap(karte).dueAt, isNull,
          reason: 'vor v41 gab es die Spalte nicht');
    });
  });

  group('Die Listen', () {
    final heute = DateTime(2026, 5, 20);

    // Die Kennungen laufen dem Datum absichtlich entgegen: Hieße der
    // frühe Termin 'a', sähe man einer Sortierung nach Kennung statt nach
    // Datum nichts an – die Liste käme zufällig richtig heraus.
    test('due nimmt nur Offene mit Termin, den nächsten zuerst', () {
      final alle = [
        schaden(id: 'a-spaet', dueAt: DateTime(2026, 6, 1)),
        schaden(id: 'ohne'),
        schaden(id: 'z-frueh', dueAt: DateTime(2026, 5, 10)),
        schaden(
            id: 'erledigt',
            dueAt: DateTime(2026, 5, 2),
            fixedAt: DateTime(2026, 5, 3)),
      ];

      expect(RepairTally.due(alle).map((r) => r.id), ['z-frueh', 'a-spaet']);
    });

    test('zwei Schäden am selben Tag stehen nach Kennung', () {
      // Sonst stünde die Liste bei gleichem Termin mal so, mal so da.
      final alle = [
        schaden(id: 'b', dueAt: DateTime(2026, 5, 10)),
        schaden(id: 'a', dueAt: DateTime(2026, 5, 10)),
      ];

      expect(RepairTally.due(alle).map((r) => r.id), ['a', 'b']);
    });

    test('overdue nimmt nur die verstrichenen, den ältesten zuerst', () {
      final alle = [
        schaden(id: 'a-juenger', dueAt: DateTime(2026, 5, 18)),
        schaden(id: 'kommt', dueAt: DateTime(2026, 5, 25)),
        schaden(id: 'z-aelter', dueAt: DateTime(2026, 5, 2)),
        schaden(id: 'heute', dueAt: heute),
      ];

      expect(RepairTally.overdue(alle, heute).map((r) => r.id),
          ['z-aelter', 'a-juenger'],
          reason: 'der heutige Termin ist noch nicht verstrichen');
    });

    test('ohne Termine sind beide Listen leer', () {
      final alle = [schaden(id: 'x'), schaden(id: 'y')];
      expect(RepairTally.due(alle), isEmpty);
      expect(RepairTally.overdue(alle, heute), isEmpty);
    });
  });
}
