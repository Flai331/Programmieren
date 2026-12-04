import '../models/models.dart';
import '../utils/app_utils.dart';
import 'honey_service.dart';
import 'warmer_alarms.dart';

/// Ein Eimer läuft durchs Melitherm – und ist irgendwann durch.
///
/// Am Melitherm ist nichts zu halten außer dem Takt: nachsehen, nachschöpfen,
/// den Eimer wechseln. Darum ist ein Melitherm-Lauf eine Intervall-Uhr –
/// „alle 30 min, 7 ×" – und keine Dauer in Stunden.
///
/// Wie beim Wärmeschrank ([WarmerFlow]) steht die Reihenfolge **einmal** hier
/// und nicht in jedem Bildschirm, der sie braucht: die Uhr starten, die
/// Weckzeiten setzen, den Eimer umziehen; am Ende die Uhr schließen, die
/// Weckzeiten abnehmen, den Platz eintragen, den Honig zurück auf den ersten
/// Haken setzen.
///
/// Zwei Dinge, die hier bewusst **nicht** stehen:
///
/// * **Kein Stecker.** Der Tapo hängt am Wärmeschrank; das Melitherm hat
///   seinen eigenen Schalter. Ein Schaltbefehl von hier träfe das falsche
///   Gerät.
/// * **Keine Gesamtdauer.** Wie lange der Lauf geht, ergibt sich aus
///   Intervall und Anzahl ([BucketTimerModel.lastDueAt]) und wird nicht
///   zusätzlich eingetragen.
class MelithermFlow {
  final HoneyService _honey;
  final WarmerAlarms _alarms;

  MelithermFlow({HoneyService? honey, WarmerAlarms? alarms})
      : _honey = honey ?? HoneyService(),
        _alarms = alarms ?? WarmerAlarms();

  /// Einen Eimer anhängen.
  ///
  /// [place] ist der Ort des Melitherms – steht er da, zieht der Eimer dorthin
  /// um, denn dort steht er ja jetzt wirklich.
  ///
  /// Null zurück heißt: aus den Angaben wird keine Uhr. Entschieden hat das
  /// [HoneyService.startTimer] und nicht dieser Aufruf – die Regel, was eine
  /// brauchbare Zeit ist, steht an einer Stelle.
  Future<MelithermStart?> start(
    HoneyBucketModel bucket, {
    required int minutes,
    int repeats = 1,
    String? place,
    DateTime? now,
  }) async {
    final uhr = await _honey.startTimer(
      bucket,
      label: BucketTimerModel.melithermLabel,
      intervalMinutes: minutes,
      repeats: repeats,
      at: now,
    );
    if (uhr == null) return null;

    // Erst jetzt nach der Erlaubnis fragen: hier ist der Grund sichtbar.
    var darf = await _alarms.canNotify();
    if (!darf) darf = await _alarms.requestPermission();
    final stehen = darf
        ? await _alarms.scheduleTimer(bucket: bucket, timer: uhr, now: now)
        : 0;

    var stand = bucket;
    final ort = (place ?? '').trim();
    if (ort.isNotEmpty) stand = await _honey.setLocation(stand, ort);

    return MelithermStart(bucket: stand, timer: uhr, scheduled: stehen);
  }

  /// Den Lauf abschließen.
  ///
  /// [throughMelitherm] setzt den Honig zurück auf den ersten Haken und nimmt
  /// die Markierung weg – dafür steht das Gerät da, also ist das der
  /// Normalfall. Falsch gehört zum abgebrochenen Lauf: dann ist der Honig
  /// nicht durch, und ein Haken, der das behauptet, wäre schlimmer als keiner.
  ///
  /// [location] und [position] sind der Platz, an den der Eimer jetzt kommt.
  Future<MelithermDone> finish(
    HoneyBucketModel bucket,
    BucketTimerModel timer, {
    String? location,
    String? position,
    bool throughMelitherm = true,
    DateTime? now,
  }) async {
    await _honey.stopTimer(timer, at: now);
    // Die Weckzeiten meinten den Lauf. Ist er zu, meinen sie nichts mehr –
    // eine Meldung danach wäre eine Lüge.
    await _alarms.cancelTimer(bucket.id, timer);

    var stand = bucket;
    final ort = (location ?? '').trim();
    // Der Platz geht mit dem Ort – so hält es das Modell schon
    // ([HoneyBucketModel.copyWith]): „Regal 1" ohne Keller ist kein Platz.
    // Darum zählt ein Platz hier nur mit Ort. Ohne Ort wird **nichts**
    // gesetzt: ein Aufruf mit Platz allein hätte den Eimer sonst stumm
    // ortlos gemacht und der Satz hätte trotzdem einen Platz behauptet.
    final platz = ort.isEmpty ? '' : (position ?? '').trim();
    if (ort.isNotEmpty) {
      stand = await _honey.setLocation(stand, ort, position: platz);
    }
    if (throughMelitherm) stand = await _honey.throughMelitherm(stand);

    return MelithermDone(
      bucket: stand,
      timer: timer,
      wentThrough: throughMelitherm,
      place: PlaceName.join(ort, platz),
    );
  }
}

/// Was beim Anhängen geschehen ist.
class MelithermStart {
  /// Der Eimer, wie er danach dasteht – am Melitherm.
  final HoneyBucketModel bucket;

  final BucketTimerModel timer;

  /// Wie viele Weckzeiten stehen. Null heißt: die Uhr läuft, sie meldet sich
  /// nur nicht.
  final int scheduled;

  const MelithermStart({
    required this.bucket,
    required this.timer,
    required this.scheduled,
  });

  /// Der Satz für die Rückmeldung.
  String get sentence {
    final meldung = scheduled == 0
        ? ' Ohne Meldung: schau am Eimer nach.'
        : scheduled == 1
            ? ' Ich melde mich einmal.'
            : ' Ich melde mich $scheduled ×.';
    return 'Hängt am Melitherm – ${timer.readableSchedule}, durch '
        '${AppUtils.weekdayTime(timer.lastDueAt)}.$meldung';
  }
}

/// Was beim Abschließen geschehen ist.
class MelithermDone {
  /// Der Eimer, wie er danach dasteht – mit neuem Platz und Haken.
  final HoneyBucketModel bucket;

  final BucketTimerModel timer;

  /// Ging der Honig durch, oder wurde der Lauf abgebrochen?
  final bool wentThrough;

  /// „Keller · Regal 1" – leer, wenn kein Platz angegeben wurde.
  final String place;

  const MelithermDone({
    required this.bucket,
    required this.timer,
    required this.wentThrough,
    this.place = '',
  });

  String get sentence {
    final wohin = place.isEmpty ? '' : ' Steht jetzt: $place.';
    final honig = wentThrough
        ? ' Durch das Melitherm – wieder '
            '${HoneyStates.labelOf(bucket.state)}.'
        // Abgebrochen: ausdrücklich, damit niemand glaubt, der Honig sei
        // durch, nur weil die Uhr weg ist.
        : ' Abgebrochen – am Honig ändert sich nichts.';
    return 'Melitherm-Lauf ist zu.$wohin$honig';
  }
}
