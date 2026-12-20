import '../models/repair_model.dart';
import '../models/stock_item_model.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';
import 'warmer_alarms.dart';

/// Meldet am Termin, den der Imker für eine Reparatur gesetzt hat.
///
/// Die Weckzeit setzt dieselbe Stelle wie beim Wärmeschrank
/// ([WarmerAlarms.scheduleAt]) – nur unter dem Meldekanal
/// [AlarmChannel.repairs], damit über der Meldung „Reparaturen" steht und
/// nicht „Wärmeschrank". Die Kennung rechnet die Kotlin-Seite aus der
/// Kennung des Schadens **und** [kind], also hält jeder Schaden seine
/// eigene Meldung.
///
/// **Ein Termin, eine Weckzeit, einmal.** Anders als der Stichtag eines
/// Gangs kommt ein Reparaturtermin nicht jedes Jahr wieder: Die kaputte
/// Beute wird einmal geflickt, und dann ist die Zeile erledigt. Darum setzt
/// [reregister] die Weckzeiten der offenen Schäden neu und nimmt die der
/// erledigten ab – es gibt nichts „Nächstes" auszurechnen.
class RepairAlarms {
  static final RepairAlarms _instance = RepairAlarms._internal();
  RepairAlarms._internal();
  factory RepairAlarms() => _instance;

  final _db = DatabaseService();

  /// Die Art, unter der die Weckzeit eines Schadens hängt.
  static const String kind = 'reparatur';

  /// Zu welcher Stunde die Meldung kommt – morgens um acht, wie beim
  /// Stichtag der Saisongänge.
  ///
  /// Repariert wird, wenn Zeit ist, nicht um halb drei; eine Meldung um
  /// Mitternacht wäre am Morgen schon weggewischt. Und keine Uhrzeit zum
  /// Einstellen, solange niemand eine andere braucht – ein Feld, das nur
  /// eine Zahl verschiebt, ist eine Stelle mehr zum Falschmachen.
  static const int hour = 8;

  /// Der Zeitpunkt der Meldung für diesen Termin – null ohne Termin.
  ///
  /// **Genau dieser Tag**, nicht die nächste Wiederkehr: Ein Termin, der
  /// vorbei ist, ist vorbei, und eine Weckzeit in der Vergangenheit setzt
  /// [WarmerAlarms.scheduleAt] ohnehin nicht. Wer den verstrichenen Termin
  /// sehen will, findet ihn im Lager am Schaden – dort steht „Termin seit 4
  /// Tagen verstrichen".
  static DateTime? dueAtOf(DateTime? tag) {
    if (tag == null) return null;
    final tagesanfang = AppUtils.dayStart(tag);
    return DateTime(tagesanfang.year, tagesanfang.month, tagesanfang.day, hour);
  }

  /// Der Titel: der Posten, denn danach sucht er im Lager.
  static String titleFor(RepairModel schaden, StockItemModel? posten) {
    final name = posten?.displayName ?? '';
    return name.isEmpty ? 'Reparatur fällig' : '$name: Reparatur fällig';
  }

  /// Der Text: was kaputt ist, wieviel und wo.
  ///
  /// **Kein „heute"**: Die Meldung kommt ungenau (Doze, siehe
  /// `WarmerAlarms.kt`), und nach Mitternacht wäre „heute" falsch.
  static String textFor(RepairModel schaden, StockItemModel? posten) {
    final menge = posten == null
        ? AppUtils.formatNumber(schaden.quantity)
        : AppUtils.formatQuantity(schaden.quantity, posten.unit);
    final ort = (schaden.place ?? '').trim();
    final wo = ort.isEmpty ? '' : ' · $ort';
    return '$menge: ${schaden.problem}$wo';
  }

  /// Die Weckzeit eines Schadens setzen – oder nichts tun, wenn kein Termin
  /// steht oder der Schaden erledigt ist.
  Future<bool> scheduleFor(RepairModel schaden, StockItemModel? posten,
      {DateTime? now}) async {
    if (!schaden.hasDue) return false;
    final wann = dueAtOf(schaden.dueAt);
    if (wann == null) return false;
    return WarmerAlarms().scheduleAt(
      bucketId: schaden.id,
      kind: kind,
      dueAt: wann,
      title: titleFor(schaden, posten),
      text: textFor(schaden, posten),
      alarmChannel: AlarmChannel.repairs,
      now: now,
    );
  }

  /// Die Weckzeit eines Schadens abnehmen – wenn der Termin weggenommen,
  /// der Schaden erledigt oder die Zeile gelöscht wurde.
  Future<void> cancelFor(String repairId) =>
      WarmerAlarms().cancel(repairId, kinds: const [kind]);

  /// Den gespeicherten Termin übernehmen: Weckzeit setzen – oder abnehmen,
  /// wenn keiner mehr steht.
  ///
  /// Die eine Stelle, die der Bildschirm nach jeder Änderung ruft. Ohne das
  /// vorherige Abnehmen bliebe nach dem Erledigen die Weckzeit von vorhin
  /// stehen, und die meldete sich für eine geflickte Beute.
  ///
  /// Gibt zurück, ob danach eine Weckzeit steht.
  Future<bool> applyDue(RepairModel schaden, StockItemModel? posten,
      {DateTime? now}) async {
    await cancelFor(schaden.id);
    return scheduleFor(schaden, posten, now: now);
  }

  /// Alle Weckzeiten abnehmen, die gerade für Reparaturen stehen.
  ///
  /// Das Gegenstück zu [reregister] und aus demselben Grund nötig wie bei
  /// [WarmerAlarms.cancelAll]: Wird der Bestand gelöscht oder durch eine
  /// Sicherung ersetzt, gehören die stehenden Weckzeiten zu Schäden, die es
  /// danach nicht mehr gibt. Eine Meldung über eine kaputte Beute, die die
  /// App nicht kennt, ist schlimmer als keine Meldung.
  ///
  /// [cancelFor] braucht die Kennung, und die ist hinterher nicht mehr zu
  /// holen — also wird **vor** dem Löschen abgenommen. Gibt zurück, für wie
  /// viele Schäden abgenommen wurde.
  Future<int> cancelAll() async {
    try {
      final schaeden = await _db.getRepairs();
      for (final s in schaeden) {
        await cancelFor(s.id);
      }
      if (schaeden.isNotEmpty) {
        FeedbackService.log('🔧 Reparaturen: Weckzeiten von '
            '${schaeden.length} Schäden abgenommen');
      }
      return schaeden.length;
    } catch (e) {
      FeedbackService.log('⚠️ Reparatur-Weckzeiten nicht abgenommen: $e');
      return 0;
    }
  }

  /// Alle Weckzeiten für Reparaturtermine neu setzen.
  ///
  /// Nötig aus demselben Grund wie [WarmerAlarms.reregister]: Ein Neustart
  /// des Handys löscht die Weckzeiten, die Termine stehen aber in der
  /// Datenbank.
  ///
  /// Abgenommen wird dabei **jeder** Schaden zuerst, auch der erledigte:
  /// Eine geflickte Beute hätte sonst noch ihre Weckzeit von gestern
  /// stehen, und die meldete sich.
  ///
  /// Gibt zurück, für wie viele Schäden eine Weckzeit steht.
  Future<int> reregister({DateTime? now}) async {
    try {
      final schaeden = await _db.getRepairs();
      if (schaeden.isEmpty) return 0;
      final posten = {
        for (final p in await _db.getAllStockItems()) p.id: p,
      };
      var gesetzt = 0;
      for (final s in schaeden) {
        if (await applyDue(s, posten[s.itemId], now: now)) gesetzt++;
      }
      if (gesetzt > 0) {
        FeedbackService.log(
            '🔧 Reparaturen: $gesetzt Termin-Weckzeiten gesetzt');
      }
      return gesetzt;
    } catch (e) {
      FeedbackService.log('⚠️ Reparatur-Weckzeiten nicht gesetzt: $e');
      return 0;
    }
  }
}
