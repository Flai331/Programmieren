import '../models/models.dart';
import '../utils/app_utils.dart';
import 'honey_service.dart';
import 'tapo_klap.dart' show TapoResult;
import 'tapo_service.dart';
import 'warmer_alarms.dart';

/// Ein Eimer kommt in den Wärmeschrank – oder heraus.
///
/// Beides ist mehr als eine Verlaufszeile: die Uhr läuft, die Weckzeiten
/// stehen, die Maßnahmen hängen daran, der Stecker schaltet, und der Eimer
/// steht danach woanders. Diese Reihenfolge gilt am Eimer-Bildschirm genauso
/// wie am Aufkleber des Schranks – also steht sie **einmal** hier und nicht
/// zweimal in zwei Bildschirmen.
///
/// Was hier **nicht** steht: fragen und melden. Der Dienst nimmt
/// Entscheidungen an und gibt zurück, was geschehen ist; den Satz dazu baut
/// [WarmerPutIn.sentence] bzw. [WarmerTakeOut.sentence], damit auch er nur
/// einmal geschrieben ist.
class WarmerFlow {
  final HoneyService _honey;
  final WarmerAlarms _alarms;
  final TapoService _tapo;

  WarmerFlow({HoneyService? honey, WarmerAlarms? alarms, TapoService? tapo})
      : _honey = honey ?? HoneyService(),
        _alarms = alarms ?? WarmerAlarms(),
        _tapo = tapo ?? TapoService();

  /// Den Eimer hineinstellen.
  ///
  /// [hours] ist die eingegebene Dauer; ohne sie bleibt es beim Vorschlag.
  /// [place] ist der Ort des Schranks – steht er da, zieht der Eimer dorthin
  /// um, denn dort steht er ja jetzt wirklich. [wishes] sind die Maßnahmen,
  /// die während des Durchgangs fällig werden.
  Future<WarmerPutIn> putIn(
    HoneyBucketModel bucket, {
    int? hours,
    String? place,
    List<TimerWish> wishes = const [],
    DateTime? now,
  }) async {
    final uhr = await _honey.startWarmer(bucket, hours: hours, at: now);

    // Erst jetzt nach der Erlaubnis fragen: hier ist der Grund sichtbar.
    var darf = await _alarms.canNotify();
    if (!darf) darf = await _alarms.requestPermission();
    // Beide Weckzeiten: „fertig" und die Höchstdauer, die den Honig schützt.
    // Gezählt wird nur, ob überhaupt eine steht.
    final meldet =
        darf && await _alarms.scheduleAll(bucket: bucket, warmer: uhr, now: now) > 0;

    final uhren = <BucketTimerModel>[];
    for (final wunsch in wishes) {
      final gestartet = await _honey.startTimer(
        bucket,
        label: wunsch.label,
        intervalMinutes: wunsch.minutes,
        repeats: wunsch.repeats,
        at: now,
      );
      // Ein unbrauchbarer Wunsch – leer, ohne Zeit – wird übersprungen und
      // nicht erfunden. Der Dienst sagt nein, nicht dieser Aufruf.
      if (gestartet == null) continue;
      uhren.add(gestartet);
      if (darf) {
        await _alarms.scheduleTimer(bucket: bucket, timer: gestartet, now: now);
      }
    }

    final ort = (place ?? '').trim();
    if (ort.isNotEmpty) {
      await _honey.setLocation(bucket, ort);
    }

    // Jetzt, und nur jetzt: Wer den Eimer hineinstellt, steht neben dem
    // Schrank und damit im richtigen WLAN. Also wird hier erledigt, was
    // später nicht mehr geht – einschalten und die Abschaltzeit in den
    // Stecker schreiben. Die Uhr läuft davon unabhängig: der Stecker ist
    // eine Zugabe, kein Tor.
    final schrank = _tapo.isConfigured
        ? await _tapo.startWarming(Duration(hours: uhr.requiredHours))
        : null;

    return WarmerPutIn(
      warmer: uhr,
      notifies: meldet,
      timers: uhren,
      plug: schrank,
    );
  }

  /// Den Eimer herausnehmen.
  ///
  /// [location] und [position] sind der Platz, an den er jetzt kommt –
  /// gefragt wird danach, weil „aus dem Schrank" kein Ort ist. [state] ist
  /// die Maßnahme danach: ein Zustand aus der Kette, oder
  /// [HoneyStates.extracted] über [melitherm], wenn er durchs Melitherm ging.
  Future<WarmerTakeOut> takeOut(
    HoneyBucketModel bucket, {
    String? location,
    String? position,
    String? state,
    bool melitherm = false,
    DateTime? now,
  }) async {
    final geschlossen = await _honey.stopWarmer(bucket, at: now);

    await _alarms.cancel(bucket.id);
    // Die Maßnahmen meinten den Eimer im Schrank. Ist er heraus, meinen sie
    // nichts mehr – eine Meldung danach wäre eine Lüge.
    for (final uhr in geschlossen) {
      await _alarms.cancelTimer(bucket.id, uhr);
    }

    // Der Schrank aus und die Abschaltregel weg: eine stehengelassene Regel
    // würde den nächsten Durchgang mitten hinein abschalten.
    final schrank = _tapo.isConfigured ? await _tapo.switchOff() : null;
    if (schrank != null && schrank.ok) await _tapo.clearShutdown();

    var stand = bucket;
    final ort = (location ?? '').trim();
    final platz = (position ?? '').trim();
    if (ort.isNotEmpty || platz.isNotEmpty) {
      stand = await _honey.setLocation(stand, ort, position: platz);
    }

    if (melitherm) {
      stand = await _honey.throughMelitherm(stand);
    } else {
      final zustand = (state ?? '').trim();
      // Derselbe Zustand ist keine Maßnahme: eine Zeile „Zustand gesetzt",
      // die nichts setzt, macht den Verlauf unlesbar.
      if (zustand.isNotEmpty && zustand != stand.state) {
        stand = await _honey.setState(stand, zustand, date: now);
      }
    }

    return WarmerTakeOut(
      bucket: stand,
      closedTimers: geschlossen,
      plug: schrank,
      melitherm: melitherm,
      place: PlaceName.join(ort, platz),
    );
  }

  // ── Die Sätze ──────────────────────────────────────────────────

  static const List<String> _wochentage = [
    'Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So',
  ];

  /// „Do 09:00" – Wochentag und Uhrzeit.
  ///
  /// Eine Uhrzeit allein wäre bei einer 48-Stunden-Uhr eine Falle: „09:00"
  /// liest sich wie heute.
  static String zeitpunkt(DateTime wann) =>
      '${_wochentage[wann.weekday - 1]} ${AppUtils.formatTime(wann)}';

  /// „fertig Do 09:00".
  static String fertigText(DateTime wann) => 'fertig ${zeitpunkt(wann)}';

  /// Was mit dem Stecker geschah – als Satz hinter der Uhr-Meldung.
  ///
  /// Null heißt: kein Stecker eingerichtet, dann steht hier nichts. Sonst
  /// genau das, was geprüft ist: `false` ist „an, aber ohne Abschaltung",
  /// und das muss der Imker wissen, sonst verlässt er sich darauf.
  static String plugSentence(TapoResult<bool>? schrank, HoneyWarmer uhr) {
    if (schrank == null) return '';
    if (!schrank.ok) return ' Schrank nicht geschaltet: ${schrank.message}';
    return schrank.value == true
        ? ' Schrank ein – er schaltet sich ${zeitpunkt(uhr.dueAt)} selbst ab.'
        : ' Schrank ein – aber er schaltet sich nicht selbst ab.';
  }
}

/// Eine Maßnahme, wie sie beim Hineinstellen gewünscht wird.
///
/// Noch keine Uhr: Erst der Dienst entscheidet, ob daraus eine wird – ein
/// leerer Wunsch oder einer ohne Zeit wird keine.
class TimerWish {
  final String label;
  final int minutes;
  final int repeats;

  const TimerWish({
    required this.label,
    required this.minutes,
    this.repeats = 1,
  });
}

/// Was beim Hineinstellen geschehen ist.
class WarmerPutIn {
  final HoneyWarmer warmer;

  /// Steht mindestens eine Weckzeit? Falsch heißt: die Uhr läuft, sie meldet
  /// sich nur nicht.
  final bool notifies;

  /// Die Maßnahmen, die wirklich gestartet wurden.
  final List<BucketTimerModel> timers;

  final TapoResult<bool>? plug;

  const WarmerPutIn({
    required this.warmer,
    required this.notifies,
    required this.timers,
    this.plug,
  });

  /// Der Satz für die Rückmeldung.
  String get sentence {
    final massnahmen = timers.isEmpty
        ? ''
        : ' ${timers.length == 1 ? 'Eine Maßnahme' : '${timers.length} '
            'Maßnahmen'} dazu: ${timers.map((u) => '${u.label} '
            '${u.readableSchedule}').join(', ')}.';
    return 'Uhr läuft – ${warmer.requiredHours} h, '
        '${WarmerFlow.fertigText(warmer.dueAt)}.'
        '${notifies ? ' Ich melde mich.' : ' Ohne Meldung: schau am Eimer '
            'nach.'}'
        '$massnahmen'
        '${WarmerFlow.plugSentence(plug, warmer)}';
  }
}

/// Was beim Herausnehmen geschehen ist.
class WarmerTakeOut {
  /// Der Eimer, wie er danach dasteht – mit neuem Platz und Zustand.
  final HoneyBucketModel bucket;

  /// Die Maßnahmen, die dabei geschlossen wurden.
  final List<BucketTimerModel> closedTimers;

  final TapoResult<void>? plug;

  final bool melitherm;

  /// „Keller · Regal 1" – leer, wenn kein Platz angegeben wurde.
  final String place;

  const WarmerTakeOut({
    required this.bucket,
    required this.closedTimers,
    this.plug,
    this.melitherm = false,
    this.place = '',
  });

  String get sentence {
    // Der Punkt gehört hierher, nicht an „aus": sonst stieße der nächste
    // Halbsatz ohne Trennung an („die Uhr ist aus Steht jetzt: …").
    final schrank = plug == null
        ? '.'
        : plug!.ok
            ? ', der Schrank auch.'
            : '. Der Schrank aber nicht: ${plug!.message}';
    final wohin = place.isEmpty ? '' : ' Steht jetzt: $place.';
    final danach = melitherm
        ? ' Durch das Melitherm – wieder '
            '${HoneyStates.labelOf(bucket.state)}.'
        : '';
    return 'Herausgenommen – die Uhr ist aus$schrank$wohin$danach';
  }
}
