import '../models/models.dart';

/// Eine Rechnung, die nicht bezahlt ist, mit allem, was dazu schon
/// hinausgegangen ist.
///
/// **Nichts davon ist gespeichert.** Der Stand einer Rechnung ergibt sich aus
/// ihrem Fälligkeitstag und den verschickten Stufen – eine Spalte
/// „überfällig" könnte der Wirklichkeit widersprechen, sobald der Imker die
/// Rechnung auf „bezahlt" setzt.
class DunningCase {
  final InvoiceModel invoice;

  /// Tage seit dem Fälligkeitstag, in ganzen Tagen. Mindestens 1 – am
  /// Fälligkeitstag selbst ist nichts überfällig.
  final int daysOverdue;

  /// Was zu dieser Rechnung schon hinausgegangen ist, die höchste Stufe
  /// zuerst – so steht es im Verlauf. Gerechnet wird nicht mit der
  /// Reihenfolge, siehe [lastStage].
  final List<PaymentReminderModel> sent;

  const DunningCase({
    required this.invoice,
    required this.daysOverdue,
    required this.sent,
  });

  /// Die höchste Stufe, die schon hinausgegangen ist – null, wenn noch
  /// nichts.
  ///
  /// Die **höchste** und nicht die jüngste: Eine von Hand nachgetragene
  /// Zahlungserinnerung kann von vorletzter Woche sein und wäre dann die
  /// jüngste Zeile, obwohl die erste Mahnung länger draußen ist. Von einer
  /// Mahnung auf eine Erinnerung zurückzufallen wäre falsch.
  ///
  /// Selbst gesucht und nicht `sent.first`: Sonst hinge die Stufe daran, dass
  /// jemand vorher richtig sortiert hat.
  DunningStage? get lastStage {
    DunningStage? hoechste;
    for (final mahnung in sent) {
      if (hoechste == null || mahnung.stage.level > hoechste.level) {
        hoechste = mahnung.stage;
      }
    }
    return hoechste;
  }

  /// Wann die letzte Stufe hinausgegangen ist – null, wenn noch keine.
  DateTime? get lastSentAt {
    DateTime? spaetestes;
    for (final mahnung in sent) {
      if (spaetestes == null || mahnung.sentAt.isAfter(spaetestes)) {
        spaetestes = mahnung.sentAt;
      }
    }
    return spaetestes;
  }

  /// Die Stufe, die als nächste ansteht – null, wenn nach der zweiten
  /// Mahnung nichts mehr kommt.
  DunningStage? get nextStage =>
      lastStage == null ? DunningStage.reminder : lastStage!.next;

  /// Der Tag, an dem die nächste Stufe fällig ist – null, wenn keine mehr
  /// kommt.
  ///
  /// Die erste rechnet von der Fälligkeit der Rechnung, jede weitere von der
  /// vorigen Mahnung: siehe [DunningSchedule].
  DateTime? get nextDueAt {
    if (nextStage == null) return null;
    final letzte = lastSentAt;
    if (letzte == null) {
      return _tag(invoice.dueDate)
          .add(Duration(days: DunningSchedule.graceDays));
    }
    return _tag(letzte).add(Duration(days: DunningSchedule.stepDays));
  }

  /// „überfällig seit 12 Tagen" – für die Rechnungsliste.
  ///
  /// Hier und nicht im Bildschirm, weil Liste und Beleg denselben Satz
  /// sagen müssen.
  String get overdueLabel => daysOverdue == 1
      ? 'überfällig seit einem Tag'
      : 'überfällig seit $daysOverdue Tagen';

  /// „1. Mahnung verschickt" / „noch nichts verschickt".
  String get stageLabel {
    final stufe = lastStage;
    return stufe == null
        ? 'noch nichts verschickt'
        : '${stufe.label} verschickt';
  }
}

/// Auf den Tag heruntergeschnitten – Uhrzeiten spielen beim Mahnen keine
/// Rolle.
DateTime _tag(DateTime wann) => DateTime(wann.year, wann.month, wann.day);

/// Wer gemahnt werden muss, und mit welchem Text.
///
/// Rein gerechnet, ohne Datenbank: Die Bildschirme laden die Rechnungen und
/// die verschickten Stufen und geben sie hier herein – wie
/// [RevenueService]. So ist die Regel ohne Datenbank prüfbar.
class DunningService {
  DunningService._();

  /// Zählt eine Rechnung überhaupt mit?
  ///
  /// Nur echte Rechnungen: Ein Angebot hat kein Zahlungsziel, eine
  /// Bestellung erst eine Rechnung. Und nur gestellte – ein Entwurf ist
  /// nicht hinausgegangen, eine bezahlte ist erledigt.
  static bool countsAsOpen(InvoiceModel invoice) =>
      invoice.documentType == 'invoice' &&
      invoice.normalizedStatus == 'sent';

  /// Tage seit der Fälligkeit, in ganzen Tagen – 0 oder weniger, solange
  /// die Rechnung noch Zeit hat.
  ///
  /// In ganzen Tagen und nicht in Stunden: Eine Rechnung, die heute um
  /// 23:00 fällig war, ist morgen einen Tag überfällig, nicht erst
  /// übermorgen.
  static int overdueDays(InvoiceModel invoice, DateTime now) {
    final faellig = _tag(invoice.dueDate);
    final heute = _tag(now);
    return heute.difference(faellig).inDays;
  }

  /// Alle überfälligen Rechnungen, die mit den meisten Tagen zuerst.
  ///
  /// Die Mahnungen werden **einmal** nach Rechnung sortiert und nicht je
  /// Zeile aus der Datenbank geholt.
  static List<DunningCase> overdue({
    required List<InvoiceModel> invoices,
    required List<PaymentReminderModel> reminders,
    DateTime? now,
  }) {
    final jetzt = now ?? DateTime.now();
    final jeRechnung = <String, List<PaymentReminderModel>>{};
    for (final mahnung in reminders) {
      jeRechnung.putIfAbsent(mahnung.invoiceId, () => []).add(mahnung);
    }

    final faelle = <DunningCase>[];
    for (final rechnung in invoices) {
      if (!countsAsOpen(rechnung)) continue;
      final tage = overdueDays(rechnung, jetzt);
      if (tage < 1) continue;
      final stufen = [...?jeRechnung[rechnung.id]]
        ..sort((a, b) => b.stage.level.compareTo(a.stage.level));
      faelle.add(DunningCase(
        invoice: rechnung,
        daysOverdue: tage,
        sent: stufen,
      ));
    }
    faelle.sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue));
    return faelle;
  }

  /// Den Text einer Stufe für diesen Fall – Vorlage plus Platzhalter.
  ///
  /// Einmal geschrieben für die Vorschau im Dialog und für die Mail, die
  /// hinausgeht: zweimal ersetzen hieße, irgendwann zwei verschiedene Texte
  /// zu haben.
  static String textFor(
    DunningCase fall,
    DunningStage stage, {
    required String customer,
  }) =>
      DunningTemplates.fill(
        DunningTemplates.of(stage),
        invoiceNumber: fall.invoice.invoiceNumber,
        date: fall.invoice.date,
        total: fall.invoice.total,
        dueDate: fall.invoice.dueDate,
        daysOverdue: fall.daysOverdue,
        customer: customer,
      );
}
