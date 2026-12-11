import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';
import 'dunning_service.dart';
import 'warmer_alarms.dart';

/// Meldet, wenn eine Rechnung überfällig wird.
///
/// Die Weckzeiten setzt dieselbe Stelle wie beim Wärmeschrank
/// ([WarmerAlarms.scheduleAt]) – nur unter dem Meldekanal
/// [AlarmChannel.payments], damit über der Meldung „Zahlungen" steht und
/// nicht „Wärmeschrank". Die Kennung rechnet die Kotlin-Seite aus
/// Rechnung **und** [kind], also hält jede Rechnung ihre eigene Meldung.
///
/// **Eine Weckzeit je Rechnung**, nicht eine je Stufe: Wann die zweite
/// Mahnung ansteht, hängt daran, wann die erste hinausgegangen ist – und das
/// weiß heute noch niemand. Nach jedem verschickten Schritt wird die
/// Weckzeit neu gesetzt.
class DunningAlarms {
  static final DunningAlarms _instance = DunningAlarms._internal();
  DunningAlarms._internal();
  factory DunningAlarms() => _instance;

  /// Die Art, unter der die Weckzeit einer Rechnung hängt.
  static const String kind = 'mahnung';

  /// Die Weckzeit einer Rechnung setzen – oder nichts tun, wenn nichts mehr
  /// ansteht.
  ///
  /// Der Text nennt **keine Tageszahl**: Die Meldung kommt ungenau (Doze),
  /// und „seit 7 Tagen" wäre am nächsten Morgen falsch. Das
  /// Fälligkeitsdatum stimmt dagegen immer.
  Future<bool> scheduleFor(DunningCase fall, {DateTime? now}) async {
    final stufe = fall.nextStage;
    final wann = fall.nextDueAt;
    if (stufe == null || wann == null) return false;
    return WarmerAlarms().scheduleAt(
      bucketId: fall.invoice.id,
      kind: kind,
      dueAt: wann,
      title: 'Rechnung ${fall.invoice.invoiceNumber} ist überfällig',
      text: 'Fällig war sie am '
          '${AppUtils.formatDate(fall.invoice.dueDate)}. '
          'Nächster Schritt: ${stufe.label}.',
      alarmChannel: AlarmChannel.payments,
      now: now,
    );
  }

  /// Die Weckzeit einer Rechnung abnehmen – wenn sie bezahlt, gelöscht oder
  /// wieder Entwurf ist.
  Future<void> cancelFor(String invoiceId) =>
      WarmerAlarms().cancel(invoiceId, kinds: const [kind]);

  /// Alle Weckzeiten für Rechnungen neu setzen.
  ///
  /// Nötig aus demselben Grund wie [WarmerAlarms.reregister]: Ein Neustart
  /// des Handys löscht die Weckzeiten, die Rechnungen stehen aber in der
  /// Datenbank. Und nötig nach jedem verschickten Schritt, weil sich dann
  /// der nächste Termin verschiebt.
  ///
  /// Abgenommen wird dabei **jede** Rechnung zuerst: Eine inzwischen
  /// bezahlte hätte sonst eine Weckzeit von vorletzter Woche stehen, und
  /// die meldete sich.
  ///
  /// Gibt zurück, für wie viele Rechnungen eine Weckzeit steht.
  Future<int> reregister({DatabaseService? db, DateTime? now}) async {
    try {
      final dienst = db ?? DatabaseService();
      final rechnungen = await dienst.getAllInvoices();
      final stufen = await dienst.getAllReminders();
      final offen = {
        for (final fall in DunningService.overdue(
          invoices: rechnungen,
          reminders: stufen,
          now: now,
        ))
          fall.invoice.id: fall,
      };

      var gesetzt = 0;
      for (final rechnung in rechnungen) {
        if (rechnung.documentType != 'invoice') continue;
        await cancelFor(rechnung.id);
        final fall = offen[rechnung.id];
        if (fall == null) continue;
        if (await scheduleFor(fall, now: now)) gesetzt++;
      }
      if (offen.isNotEmpty) {
        FeedbackService.log(
            '💶 Mahnungen: $gesetzt von ${offen.length} Weckzeiten gesetzt');
      }
      return gesetzt;
    } catch (e) {
      FeedbackService.log('⚠️ Mahn-Weckzeiten nicht gesetzt: $e');
      return 0;
    }
  }
}
