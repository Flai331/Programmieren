import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/dunning_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Mahnwesen – gerechnet, ohne Datenbank.
///
/// Was hier steht, sind die Regeln, nach denen die App mahnt: wer überfällig
/// ist, welche Stufe als nächste kommt, wann sie fällig ist, welche Fristen
/// der Imker einstellen kann und welche Texte hinausgehen. Jede Regel steht
/// unten in einem Satz, der sie festnagelt.
void main() {
  setUp(() {
    DunningSchedule.useDefaults();
    DunningTemplates.useDefaults();
  });

  /// Eine gestellte Rechnung über [total], fällig [zahlungsziel] Tage nach
  /// [datum]. Ohne Angabe ist sie gestellt, also offen.
  InvoiceModel rechnung(
    String id, {
    required DateTime datum,
    String status = 'sent',
    String typ = 'invoice',
    int zahlungsziel = 14,
    double total = 100,
  }) =>
      InvoiceModel(
        id: id,
        invoiceNumber: id,
        companyId: 'firma-1',
        customerId: 'kunde-1',
        date: datum,
        paymentTerms: zahlungsziel,
        taxRate: 7,
        subtotal: total,
        vat: 0,
        total: total,
        status: status,
        documentType: typ,
        createdAt: datum,
      );

  /// Eine verschickte Stufe zu der Rechnung [zu].
  PaymentReminderModel mahnung(
    String id, {
    required String zu,
    required DunningStage stufe,
    required DateTime verschickt,
    DunningRoute weg = DunningRoute.mail,
  }) =>
      PaymentReminderModel(
        id: id,
        invoiceId: zu,
        stage: stufe,
        sentAt: verschickt,
        route: weg,
        createdAt: verschickt,
      );

  /// Die Vorlage mit festen Werten ausfüllen – für alle Platzhalter-Tests.
  String fuellen(String vorlage) => DunningTemplates.fill(
        vorlage,
        invoiceNumber: '2026-014',
        date: DateTime(2026, 11, 1),
        total: 119,
        dueDate: DateTime(2026, 11, 15),
        daysOverdue: 12,
        customer: 'Hofladen Meyer',
      );

  // ── Wer überfällig ist ───────────────────────────────────────────────────

  group('Wer überfällig ist', () {
    test('eine gestellte Rechnung mit abgelaufenem Ziel ist überfällig', () {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));

      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: const [],
        now: DateTime(2026, 11, 20),
      );

      expect(faelle.map((f) => f.invoice.id), ['r1']);
    });

    test('eine bezahlte Rechnung ist nicht überfällig', () {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1), status: 'paid');

      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: const [],
        now: DateTime(2026, 12, 20),
      );

      expect(faelle, isEmpty);
    });

    test('ein Entwurf ist nicht überfällig', () {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1), status: 'draft');

      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: const [],
        now: DateTime(2026, 12, 20),
      );

      expect(faelle, isEmpty);
    });

    test('ein Angebot ist nicht überfällig, auch wenn das Datum alt ist', () {
      final a = rechnung('a1',
          datum: DateTime(2025, 1, 1), status: 'sent', typ: 'quote');

      final faelle = DunningService.overdue(
        invoices: [a],
        reminders: const [],
        now: DateTime(2026, 12, 20),
      );

      expect(faelle, isEmpty);
    });

    test('am Fälligkeitstag selbst ist nichts überfällig', () {
      // Fällig am 15.11. um 10:00. Am 15.11. ist sie noch nicht überfällig,
      // auch nicht am Abend.
      final r = rechnung('r1',
          datum: DateTime(2026, 11, 1, 10, 0), zahlungsziel: 14);

      for (final jetzt in [
        DateTime(2026, 11, 15, 8, 0),
        DateTime(2026, 11, 15, 23, 59),
      ]) {
        final faelle = DunningService.overdue(
          invoices: [r],
          reminders: const [],
          now: jetzt,
        );
        expect(faelle, isEmpty, reason: 'am $jetzt');
      }
    });

    test('einen Tag nach der Fälligkeit ist sie mit einem Tag dabei', () {
      final r = rechnung('r1',
          datum: DateTime(2026, 11, 1, 10, 0), zahlungsziel: 14);

      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: const [],
        now: DateTime(2026, 11, 16, 10, 0),
      );

      expect(faelle, hasLength(1));
      expect(faelle.single.daysOverdue, 1);
    });

    test('die Uhrzeit spielt keine Rolle: 23:00 gegen 00:30 ist ein Tag', () {
      // Fällig am 1.12. um 23:00, „jetzt" der 2.12. um 00:30.
      final r = rechnung('r1',
          datum: DateTime(2026, 11, 16, 23, 0), zahlungsziel: 15);

      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: const [],
        now: DateTime(2026, 12, 2, 0, 30),
      );

      expect(faelle.single.daysOverdue, 1);
    });

    test('sortiert: die Rechnung mit den meisten Tagen steht vorn', () {
      final r2 = rechnung('r2', datum: DateTime(2026, 11, 1));
      final r1 = rechnung('r1', datum: DateTime(2026, 10, 1));
      final r3 = rechnung('r3', datum: DateTime(2026, 9, 1));

      final faelle = DunningService.overdue(
        invoices: [r2, r1, r3],
        reminders: const [],
        now: DateTime(2026, 12, 1),
      );

      expect(faelle.map((f) => f.invoice.id), ['r3', 'r1', 'r2']);
    });
  });

  // ── Welche Stufe als nächste kommt ───────────────────────────────────────

  group('Welche Stufe als nächste kommt', () {
    final r = rechnung('r1', datum: DateTime(2026, 11, 1));

    test('ohne verschickte Stufe ist die nächste die Zahlungserinnerung', () {
      final fall = DunningCase(invoice: r, daysOverdue: 3, sent: const []);

      expect(fall.nextStage, DunningStage.reminder);
    });

    test('nach der Zahlungserinnerung kommt die 1. Mahnung', () {
      final fall = DunningCase(
        invoice: r,
        daysOverdue: 20,
        sent: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.reminder,
              verschickt: DateTime(2026, 11, 20)),
        ],
      );

      expect(fall.nextStage, DunningStage.first);
    });

    test('nach der 1. Mahnung kommt die 2. Mahnung', () {
      final fall = DunningCase(
        invoice: r,
        daysOverdue: 30,
        sent: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.first,
              verschickt: DateTime(2026, 11, 30)),
        ],
      );

      expect(fall.nextStage, DunningStage.second);
    });

    test('nach der 2. Mahnung kommt nichts mehr', () {
      final fall = DunningCase(
        invoice: r,
        daysOverdue: 50,
        sent: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.second,
              verschickt: DateTime(2026, 12, 10)),
        ],
      );

      expect(fall.nextStage, isNull);
    });

    test('lastStage ist die höchste Stufe, nicht die jüngste', () {
      // Die 1. Mahnung vom 1.12. ist die höchste; die nachgetragene
      // Zahlungserinnerung vom 5.12. ist die jüngste Zeile.
      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.first,
              verschickt: DateTime(2026, 12, 1)),
          mahnung('m2',
              zu: 'r1',
              stufe: DunningStage.reminder,
              verschickt: DateTime(2026, 12, 5)),
        ],
        now: DateTime(2026, 12, 10),
      );

      final fall = faelle.single;
      expect(fall.lastStage, DunningStage.first);
      expect(fall.nextStage, DunningStage.second,
          reason: 'die 2. Mahnung, nicht noch einmal die Erinnerung');
    });

    test('lastStage stimmt auch bei unsortierter Liste', () {
      // Nicht über overdue gebaut, sondern von Hand: die Stufe darf nicht
      // daran hängen, dass vorher jemand sortiert hat.
      final fall = DunningCase(
        invoice: r,
        daysOverdue: 40,
        sent: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.reminder,
              verschickt: DateTime(2026, 12, 5)),
          mahnung('m2',
              zu: 'r1',
              stufe: DunningStage.second,
              verschickt: DateTime(2026, 12, 1)),
        ],
      );

      expect(fall.lastStage, DunningStage.second);
      expect(fall.nextStage, isNull);
    });

    test('lastSentAt ist das späteste Datum', () {
      final faelle = DunningService.overdue(
        invoices: [r],
        reminders: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.first,
              verschickt: DateTime(2026, 12, 1)),
          mahnung('m2',
              zu: 'r1',
              stufe: DunningStage.reminder,
              verschickt: DateTime(2026, 12, 5)),
        ],
        now: DateTime(2026, 12, 10),
      );

      expect(faelle.single.lastSentAt, DateTime(2026, 12, 5));
    });
  });

  // ── Wann die nächste Stufe fällig ist ────────────────────────────────────

  group('Wann die nächste Stufe fällig ist', () {
    test('ohne verschickte Stufe: Fälligkeit plus Vorgabe-Frist, ohne Uhrzeit',
        () {
      // Fällig am 15.11. um 15:30. Die Frist zählt ab dem Tag, nicht ab der
      // Uhrzeit.
      final r = rechnung('r1',
          datum: DateTime(2026, 11, 1, 15, 30), zahlungsziel: 14);
      final fall = DunningCase(invoice: r, daysOverdue: 3, sent: const []);

      expect(fall.nextDueAt,
          DateTime(2026, 11, 15 + DunningSchedule.graceDays));
      expect(DunningSchedule.graceDays, DunningSchedule.defaultGraceDays);
    });

    test('mit verschickter Stufe: letztes Verschickdatum plus Abstand', () {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));
      final fall = DunningCase(
        invoice: r,
        daysOverdue: 25,
        sent: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.first,
              verschickt: DateTime(2026, 11, 20, 18, 45)),
        ],
      );

      expect(fall.nextDueAt, DateTime(2026, 11, 20 + DunningSchedule.stepDays));
      expect(DunningSchedule.stepDays, DunningSchedule.defaultStepDays);
    });

    test('nach der 2. Mahnung ist nichts mehr fällig', () {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));
      final fall = DunningCase(
        invoice: r,
        daysOverdue: 50,
        sent: [
          mahnung('m1',
              zu: 'r1',
              stufe: DunningStage.second,
              verschickt: DateTime(2026, 12, 10)),
        ],
      );

      expect(fall.nextDueAt, isNull);
    });
  });

  // ── Die Fristen einstellen ───────────────────────────────────────────────

  group('Die Fristen einstellen', () {
    test('null Tage Frist sind erlaubt', () {
      DunningSchedule.apply(graceDays: 0);

      expect(DunningSchedule.graceDays, 0);
    });

    test('null Tage Abstand sind nicht erlaubt: es gilt die Vorgabe', () {
      DunningSchedule.apply(stepDays: 0);

      expect(DunningSchedule.stepDays, DunningSchedule.defaultStepDays);
    });

    test('366 Tage fallen bei beiden Zahlen auf die Vorgabe zurück', () {
      DunningSchedule.apply(graceDays: 366, stepDays: 366);

      expect(DunningSchedule.graceDays, DunningSchedule.defaultGraceDays);
      expect(DunningSchedule.stepDays, DunningSchedule.defaultStepDays);
    });

    test('null und NaN fallen auf die Vorgabe zurück', () {
      DunningSchedule.apply(graceDays: 3, stepDays: 4);

      DunningSchedule.apply(graceDays: null, stepDays: null);
      expect(DunningSchedule.graceDays, DunningSchedule.defaultGraceDays);
      expect(DunningSchedule.stepDays, DunningSchedule.defaultStepDays);

      DunningSchedule.apply(graceDays: 3, stepDays: 4);

      DunningSchedule.apply(graceDays: double.nan, stepDays: double.nan);
      expect(DunningSchedule.graceDays, DunningSchedule.defaultGraceDays);
      expect(DunningSchedule.stepDays, DunningSchedule.defaultStepDays);
    });

    test('unendlich fällt auf die Vorgabe zurück, statt abzustürzen', () {
      DunningSchedule.apply(
        graceDays: double.infinity,
        stepDays: double.negativeInfinity,
      );

      expect(DunningSchedule.graceDays, DunningSchedule.defaultGraceDays);
      expect(DunningSchedule.stepDays, DunningSchedule.defaultStepDays);
    });

    test('ein Tippfehler bei der einen nimmt die andere nicht mit', () {
      DunningSchedule.apply(graceDays: 999, stepDays: 3);

      expect(DunningSchedule.graceDays, DunningSchedule.defaultGraceDays);
      expect(DunningSchedule.stepDays, 3);
    });

    test('Werte werden gerundet', () {
      DunningSchedule.apply(graceDays: 4.6);

      expect(DunningSchedule.graceDays, 5);
    });
  });

  // ── Die Sätze an der Karte ───────────────────────────────────────────────

  group('Die Sätze an der Karte', () {
    DunningCase fall(int tage, {List<PaymentReminderModel> stufen = const []}) =>
        DunningCase(
          invoice: rechnung('r1', datum: DateTime(2026, 11, 1)),
          daysOverdue: tage,
          sent: stufen,
        );

    test('ein Tag steht im Singular, zwei im Plural', () {
      expect(fall(1).overdueLabel, 'überfällig seit einem Tag');
      expect(fall(2).overdueLabel, 'überfällig seit 2 Tagen');
      expect(fall(21).overdueLabel, 'überfällig seit 21 Tagen');
    });

    test('ohne verschickte Stufe steht das auch so da', () {
      expect(fall(5).stageLabel, 'noch nichts verschickt');
    });

    test('mit Stufe steht die höchste da', () {
      final satz = fall(30, stufen: [
        mahnung('m1',
            zu: 'r1',
            stufe: DunningStage.first,
            verschickt: DateTime(2026, 12, 1)),
      ]).stageLabel;

      expect(satz, '1. Mahnung verschickt');
    });
  });

  // ── Die Vorlagen ─────────────────────────────────────────────────────────

  group('Die Vorlagen', () {
    test('ohne Zutun gibt of den Standardtext der Stufe', () {
      expect(DunningTemplates.of(DunningStage.reminder),
          DunningTemplates.standardReminder);
      expect(DunningTemplates.of(DunningStage.first),
          DunningTemplates.standardFirst);
      expect(DunningTemplates.of(DunningStage.second),
          DunningTemplates.standardSecond);
    });

    test('apply mit eigenem Text: of gibt diesen Text', () {
      DunningTemplates.apply({DunningStage.first: 'Eigener Text {nummer}'});

      expect(DunningTemplates.of(DunningStage.first), 'Eigener Text {nummer}');
    });

    test('ein leerer oder nur leerzeichenhaltiger Text gibt die Vorgabe', () {
      DunningTemplates.apply({DunningStage.second: ''});
      expect(DunningTemplates.of(DunningStage.second),
          DunningTemplates.standardSecond);

      DunningTemplates.apply({DunningStage.second: '   '});
      expect(DunningTemplates.of(DunningStage.second),
          DunningTemplates.standardSecond);
    });

    test('keyOf gibt je Stufe einen eigenen Namen', () {
      final namen = {
        DunningTemplates.keyOf(DunningStage.reminder),
        DunningTemplates.keyOf(DunningStage.first),
        DunningTemplates.keyOf(DunningStage.second),
      };

      expect(namen, hasLength(3));
    });

    test('der Betreff nennt Stufe und Rechnungsnummer', () {
      expect(
        DunningTemplates.subjectFor(DunningStage.first, '2026-014'),
        '1. Mahnung zur Rechnung 2026-014',
      );
    });

    test('fill ersetzt jeden Platzhalter einzeln', () {
      final erwartet = {
        '{nummer}': '2026-014',
        '{datum}': '01.11.2026',
        '{betrag}': AppUtils.formatCurrency(119),
        '{faellig}': '15.11.2026',
        '{tage}': '12',
        '{kunde}': 'Hofladen Meyer',
      };

      for (final platzhalter in DunningTemplates.placeholders) {
        expect(fuellen(platzhalter), erwartet[platzhalter],
            reason: 'Platzhalter $platzhalter');
      }
    });

    test('fill lässt in einem vollen Text keinen Platzhalter stehen', () {
      final text = fuellen(DunningTemplates.placeholders.join(' '));

      for (final platzhalter in DunningTemplates.placeholders) {
        expect(text, isNot(contains(platzhalter)));
      }
    });

    test('fill lässt eine unbekannte geschweifte Klammer stehen', () {
      expect(fuellen('Stand {preis} nach {tage} Tagen'),
          'Stand {preis} nach 12 Tagen');
    });

    test('jeder Platzhalter hat eine Hilfe, und umgekehrt', () {
      expect(
        DunningTemplates.placeholderHelp.keys.toSet(),
        DunningTemplates.placeholders.toSet(),
      );
    });

    test('die Standardtexte enthalten nur bekannte Platzhalter', () {
      final alle = RegExp(r'\{[a-zA-Z]+\}');
      for (final text in DunningTemplates.standard.values) {
        for (final treffer in alle.allMatches(text)) {
          expect(DunningTemplates.placeholders, contains(treffer.group(0)),
              reason: 'in dem Text steht ${treffer.group(0)}');
        }
      }
    });

    test('textFor gibt denselben Text wie fill mit der Vorlage der Stufe', () {
      DunningTemplates.apply({
        DunningStage.first: 'Hallo {kunde}, {nummer} ist {tage} Tage alt.',
      });
      final fall = DunningCase(
        invoice: rechnung('2026-014', datum: DateTime(2026, 11, 1)),
        daysOverdue: 12,
        sent: const [],
      );

      final text = DunningService.textFor(
        fall,
        DunningStage.first,
        customer: 'Hofladen Meyer',
      );

      expect(
        text,
        DunningTemplates.fill(
          DunningTemplates.of(DunningStage.first),
          invoiceNumber: '2026-014',
          date: DateTime(2026, 11, 1),
          total: 100,
          dueDate: DateTime(2026, 11, 15),
          daysOverdue: 12,
          customer: 'Hofladen Meyer',
        ),
      );
      expect(text, 'Hallo Hofladen Meyer, 2026-014 ist 12 Tage alt.');
    });
  });

  // ── Der Weg, auf dem es hinausging ───────────────────────────────────────

  group('Der Weg, auf dem es hinausging', () {
    test('ofCode findet mail, geteilt und hand', () {
      expect(DunningRoute.ofCode('mail'), DunningRoute.mail);
      expect(DunningRoute.ofCode('geteilt'), DunningRoute.shared);
      expect(DunningRoute.ofCode('hand'), DunningRoute.byHand);
    });

    test('unbekannt oder fehlend heißt von Hand', () {
      // Von Hand behauptet nicht, dass eine Mail hinausgegangen ist.
      expect(DunningRoute.ofCode(null), DunningRoute.byHand);
      expect(DunningRoute.ofCode('quatsch'), DunningRoute.byHand);
    });
  });

  // ── Eine Mahnzeile lesen und schreiben ───────────────────────────────────

  group('Eine Mahnzeile lesen und schreiben', () {
    test('toMap und fromMap ergeben wieder dieselbe Mahnung', () {
      final original = PaymentReminderModel(
        id: 'm1',
        invoiceId: 'r1',
        stage: DunningStage.first,
        sentAt: DateTime(2026, 11, 20, 9, 30, 15, 250),
        route: DunningRoute.shared,
        note: 'am Telefon zugesagt für Freitag',
        createdAt: DateTime(2026, 11, 20, 9, 31, 2, 7),
      );

      final zurueck = PaymentReminderModel.fromMap(original.toMap());

      expect(zurueck.id, 'm1');
      expect(zurueck.invoiceId, 'r1');
      expect(zurueck.stage, DunningStage.first);
      expect(zurueck.route, DunningRoute.shared);
      expect(zurueck.note, 'am Telefon zugesagt für Freitag');
      expect(zurueck.sentAt, original.sentAt);
      expect(zurueck.createdAt, original.createdAt);
    });

    test('fromMap wirft bei unbekannter Stufe', () {
      final zeile = {
        'id': 'm1',
        'invoice_id': 'r1',
        'stage': 9,
        'sent_at': '2026-11-20T09:30:00.000',
        'route': 'mail',
        'note': '',
        'created_at': '2026-11-20T09:30:00.000',
      };

      expect(() => PaymentReminderModel.fromMap(zeile),
          throwsA(isA<FormatException>()));
    });

    test('fromMap wirft ohne Datum', () {
      final ohneDatum = {
        'id': 'm1',
        'invoice_id': 'r1',
        'stage': 2,
        'sent_at': null,
        'route': 'mail',
      };
      final unsinn = {
        'id': 'm1',
        'invoice_id': 'r1',
        'stage': 2,
        'sent_at': 'Unsinn',
        'route': 'mail',
      };

      expect(() => PaymentReminderModel.fromMap(ohneDatum),
          throwsA(isA<FormatException>()));
      expect(() => PaymentReminderModel.fromMap(unsinn),
          throwsA(isA<FormatException>()));
    });

    test('ofLevel gibt null für 0, 4 und null – nie die erste Stufe', () {
      expect(DunningStage.ofLevel(0), isNull);
      expect(DunningStage.ofLevel(4), isNull);
      expect(DunningStage.ofLevel(null), isNull);
      expect(DunningStage.ofLevel(1), DunningStage.reminder);
    });

    test('fehlt createdAt, gilt das Verschickdatum', () {
      final zeile = {
        'id': 'm1',
        'invoice_id': 'r1',
        'stage': 2,
        'sent_at': '2026-11-20T09:30:00.000',
        'route': 'mail',
      };

      final mahnung = PaymentReminderModel.fromMap(zeile);

      expect(mahnung.createdAt, mahnung.sentAt);
    });
  });
}
