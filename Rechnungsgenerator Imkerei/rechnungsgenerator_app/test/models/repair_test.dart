import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Reparaturen – gerechnet, ohne Datenbank.
///
/// Ein kaputter Posten bleibt im Lager stehen; was offen ist, wird aus
/// Meldedatum und Erledigt-Datum gerechnet. Jede Regel steht unten in einem
/// Test, der sie festnagelt.
void main() {
  /// Ein Schaden am Posten [p1], gemeldet am 1.5.2026 – wenn nichts anderes
  /// steht.
  RepairModel schaden(
    String id, {
    String itemId = 'p1',
    double quantity = 2,
    String? place,
    DateTime? reportedAt,
    DateTime? fixedAt,
    String? note,
  }) =>
      RepairModel(
        id: id,
        itemId: itemId,
        quantity: quantity,
        place: place,
        problem: 'Loch in der Beute',
        reportedAt: reportedAt ?? DateTime(2026, 5, 1, 8, 0),
        fixedAt: fixedAt,
        note: note,
        createdAt: DateTime(2026, 5, 1, 8, 0),
      );

  // ── Offen oder erledigt ──────────────────────────────────────────────────

  group('Offen oder erledigt', () {
    test('ohne fixedAt ist ein Schaden offen', () {
      expect(schaden('r1').isOpen, isTrue);
    });

    test('mit fixedAt ist ein Schaden erledigt', () {
      final r = schaden('r1', fixedAt: DateTime(2026, 5, 3));

      expect(r.isOpen, isFalse);
    });
  });

  // ── Wie lange offen ──────────────────────────────────────────────────────

  group('Wie lange offen', () {
    final heute = DateTime(2026, 5, 13, 15, 0);

    test('am Meldetag selbst ist es 0 Tage', () {
      final r = schaden('r1', reportedAt: DateTime(2026, 5, 13, 8, 0));

      expect(r.openDays(heute), 0);
    });

    test('die Tage werden von Datum zu Datum gezählt', () {
      final r = schaden('r1', reportedAt: DateTime(2026, 5, 1, 23, 0));

      expect(r.openDays(heute), 12);
    });

    test('ein Meldedatum in der Zukunft ergibt 0, nie negativ', () {
      final r = schaden('r1', reportedAt: DateTime(2026, 5, 20));

      expect(r.openDays(heute), 0);
    });

    test('erledigt gibt es keine Tage: null', () {
      final r = schaden('r1', fixedAt: DateTime(2026, 5, 10));

      expect(r.openDays(heute), isNull);
    });
  });

  // ── Der Satz am Schaden ──────────────────────────────────────────────────

  group('Der Statussatz', () {
    final heute = DateTime(2026, 5, 13, 15, 0);

    test('am Meldetag steht „Heute gemeldet"', () {
      final r = schaden('r1', reportedAt: DateTime(2026, 5, 13, 8, 0));

      expect(r.statusLine(heute), 'Heute gemeldet');
    });

    test('ein Tag steht im Singular', () {
      final r = schaden('r1', reportedAt: DateTime(2026, 5, 12));

      expect(r.statusLine(heute), 'Seit 1 Tag offen');
    });

    test('mehrere Tage stehen im Plural', () {
      final r = schaden('r1', reportedAt: DateTime(2026, 5, 1));

      expect(r.statusLine(heute), 'Seit 12 Tagen offen');
    });

    test('erledigt steht das Datum der Erledigung da', () {
      final r = schaden('r1', fixedAt: DateTime(2026, 4, 3, 17, 30));

      expect(r.statusLine(heute), 'Erledigt am 03.04.2026');
    });
  });

  // ── Lesen und Schreiben ──────────────────────────────────────────────────

  group('Eine Reparaturzeile lesen und schreiben', () {
    Map<String, dynamic> zeile() => {
          'id': 'r1',
          'item_id': 'p1',
          'quantity': 2,
          'place': 'Keller',
          'problem': 'Loch in der Beute',
          'reported_at': '2026-05-01T08:00:00.000',
          'fixed_at': null,
          'note': null,
          'created_at': '2026-05-01T08:00:00.000',
        };

    test('eine negative Menge wird zum Betrag', () {
      final map = zeile()..['quantity'] = -2;

      expect(RepairModel.fromMap(map).quantity, 2);
    });

    test('fehlt item_id, bleibt der Posten leer', () {
      final map = zeile()..remove('item_id');

      expect(RepairModel.fromMap(map).itemId, '');
    });

    test('fixed_at null bleibt null: der Schaden ist offen', () {
      final r = RepairModel.fromMap(zeile());

      expect(r.fixedAt, isNull);
      expect(r.isOpen, isTrue);
    });

    test('toMap und fromMap ergeben wieder denselben Schaden', () {
      final original = schaden('r1',
          quantity: 1.5,
          place: 'Keller',
          reportedAt: DateTime(2026, 5, 1, 8, 15),
          fixedAt: DateTime(2026, 5, 4, 9, 0),
          note: 'Deckel verzogen');

      final zurueck = RepairModel.fromMap(original.toMap());

      expect(zurueck.id, 'r1');
      expect(zurueck.itemId, 'p1');
      expect(zurueck.quantity, 1.5);
      expect(zurueck.place, 'Keller');
      expect(zurueck.problem, 'Loch in der Beute');
      expect(zurueck.reportedAt, original.reportedAt);
      expect(zurueck.fixedAt, original.fixedAt);
      expect(zurueck.note, 'Deckel verzogen');
      expect(zurueck.createdAt, original.createdAt);
    });
  });

  // ── Abhaken ──────────────────────────────────────────────────────────────

  group('Einen Schaden abhaken', () {
    test('fixedOn setzt das Datum und macht den Schaden erledigt', () {
      final r = schaden('r1');

      final fertig = r.fixedOn(DateTime(2026, 5, 4, 9, 30));

      expect(fertig.isOpen, isFalse);
      expect(fertig.fixedAt, DateTime(2026, 5, 4, 9, 30));
    });

    test('alles andere bleibt, wie es gemeldet wurde', () {
      final r = schaden('r1',
          quantity: 1.5,
          place: 'Keller',
          reportedAt: DateTime(2026, 5, 1, 8, 15),
          note: 'Deckel verzogen');

      final fertig = r.fixedOn(DateTime(2026, 5, 4));

      expect(fertig.id, 'r1');
      expect(fertig.itemId, 'p1');
      expect(fertig.quantity, 1.5);
      expect(fertig.place, 'Keller');
      expect(fertig.problem, r.problem);
      expect(fertig.reportedAt, r.reportedAt);
      expect(fertig.note, 'Deckel verzogen');
      expect(fertig.createdAt, r.createdAt);
    });

    test('ein schon erledigter Schaden bekommt das neue Datum', () {
      final r = schaden('r1', fixedAt: DateTime(2026, 5, 3));

      expect(r.fixedOn(DateTime(2026, 5, 9)).fixedAt, DateTime(2026, 5, 9));
    });
  });

  // ── Die Summen ───────────────────────────────────────────────────────────

  group('Die Summen je Posten', () {
    test('openForItem summiert nur die offenen Mengen', () {
      final alle = [
        schaden('r1', quantity: 2),
        schaden('r2', quantity: 5, fixedAt: DateTime(2026, 5, 3)),
        schaden('r3', quantity: 3, place: 'Dachboden'),
      ];

      expect(RepairTally.openForItem(alle, 'p1'), 5);
    });

    test('openForItem zählt nur den genannten Posten', () {
      final alle = [
        schaden('r1', quantity: 2),
        schaden('r2', itemId: 'p2', quantity: 7),
      ];

      expect(RepairTally.openForItem(alle, 'p1'), 2);
      expect(RepairTally.openForItem(alle, 'p2'), 7);
      expect(RepairTally.openForItem(alle, 'p9'), 0);
    });

    test('openAtPlace: Ort in anderer Schreibweise zählt zusammen', () {
      final alle = [
        schaden('r1', quantity: 1, place: 'Keller'),
        schaden('r2', quantity: 2, place: 'keller '),
        schaden('r3', quantity: 4, place: '  Keller'),
      ];

      expect(RepairTally.openAtPlace(alle, 'p1', 'Keller'), 7);
      expect(RepairTally.openAtPlace(alle, 'p1', 'KELLER'), 7);
    });

    test('openAtPlace: null und leerer Text heißen „ohne Ort"', () {
      final alle = [
        schaden('r1', quantity: 8),
        schaden('r2', quantity: 16, place: ''),
        schaden('r3', quantity: 32, place: 'Keller'),
      ];

      expect(RepairTally.openAtPlace(alle, 'p1', null), 24);
      expect(RepairTally.openAtPlace(alle, 'p1', ''), 24);
    });

    test('openAtPlace: ohne Ort zählt nicht die Schäden mit Ort', () {
      final alle = [
        schaden('r1', quantity: 8),
        schaden('r2', quantity: 32, place: 'Keller'),
      ];

      expect(RepairTally.openAtPlace(alle, 'p1', null), 8);
    });

    test('openAtPlace: ein Ort zählt nicht die Schäden ohne Ort', () {
      final alle = [
        schaden('r1', quantity: 8),
        schaden('r2', quantity: 32, place: 'Keller'),
      ];

      expect(RepairTally.openAtPlace(alle, 'p1', 'Keller'), 32);
    });

    test('openAtPlace: erledigte Schäden zählen nicht', () {
      final alle = [
        schaden('r1', quantity: 64, place: 'Keller',
            fixedAt: DateTime(2026, 5, 2)),
        schaden('r2', quantity: 1, place: 'Keller'),
      ];

      expect(RepairTally.openAtPlace(alle, 'p1', 'Keller'), 1);
    });

    test('openAtPlace: ein unbekannter Ort ist 0', () {
      final alle = [schaden('r1', quantity: 2, place: 'Keller')];

      expect(RepairTally.openAtPlace(alle, 'p1', 'Garten'), 0);
    });
  });

  // ── Die Liste ────────────────────────────────────────────────────────────

  group('Die Liste der offenen Schäden', () {
    test('nur offene, und der älteste zuerst', () {
      final alle = [
        schaden('r2', reportedAt: DateTime(2026, 5, 10)),
        schaden('r1', reportedAt: DateTime(2026, 4, 20)),
        schaden('r3',
            reportedAt: DateTime(2026, 4, 1), fixedAt: DateTime(2026, 4, 5)),
      ];

      final offen = RepairTally.open(alle);

      expect(offen.map((r) => r.id), ['r1', 'r2']);
    });

    test('bei gleichem Datum entscheidet die Kennung', () {
      final tag = DateTime(2026, 5, 1);
      final alle = [
        schaden('r9', reportedAt: tag),
        schaden('r1', reportedAt: tag),
        schaden('r5', reportedAt: tag),
      ];

      final offen = RepairTally.open(alle);

      expect(offen.map((r) => r.id), ['r1', 'r5', 'r9']);
    });

    test('die Liste ist leer, wenn alles erledigt ist', () {
      final alle = [
        schaden('r1', fixedAt: DateTime(2026, 5, 3)),
      ];

      expect(RepairTally.open(alle), isEmpty);
    });
  });
}
