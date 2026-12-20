import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../utils/feedback_service.dart';
import 'honey_service.dart';

/// Welche der beiden Wärmeschrank-Meldungen gemeint ist.
///
/// Zwei, weil es zwei verschiedene Nachrichten sind: „fertig" ist eine
/// Einladung, den Eimer zu holen, „zu lange" ist eine Warnung um den Honig.
/// Sie haben verschiedene Zeitpunkte und dürfen sich nicht gegenseitig
/// überschreiben – darum rechnet die Kotlin-Seite ihre Kennung aus Eimer
/// **und** Art.
enum WarmerAlarmKind {
  /// Die Zeit ist um, er kann heraus. Siehe [HoneyWarmer.dueAt].
  fertig,

  /// Er steht zu lange drin. Siehe [HoneyWarmer.tooLongAt].
  zuLang,
}

/// Unter welchem Namen eine Meldung in den Android-Einstellungen steht.
///
/// Die Kennungen müssen Wort für Wort denen in `WarmerAlarms.kt`
/// (`MELDEKANAL_*`) entsprechen; Name und Beschreibung stehen dort, weil der
/// Receiver auch meldet, wenn die App nicht läuft.
///
/// Einer je Sache, über die gemeldet wird, damit der Imker das eine
/// abschalten und das andere behalten kann – und damit über einer
/// Zahlungserinnerung nicht „Wärmeschrank" steht.
enum AlarmChannel {
  warmer('waermeschrank'),
  payments('zahlungen'),
  season('saison'),
  repairs('reparatur');

  const AlarmChannel(this.id);

  final String id;
}

/// Meldet, wenn ein Eimer im Wärmeschrank fertig ist – oder zu lange steht.
///
/// Die Weckzeit setzt Android, die Meldung baut eigenes Kotlin
/// (`WarmerAlarms.kt`). Warum nicht `flutter_local_notifications`: das Paket
/// verlangt *core library desugaring*, und dieses Projekt steht auf AGP 9.1.0,
/// wo `file_picker` ganz verloren ging.
///
/// Zwei Dinge, die dieser Dienst bewusst nicht tut: Er hält keine eigene
/// Liste offener Uhren – die steht im Eimer-Verlauf, und [reregister] liest
/// sie dort. Und er fragt nicht beim Start nach der Erlaubnis, sondern erst
/// beim Starten einer Uhr: dann ist der Grund sichtbar.
class WarmerAlarms {
  static final WarmerAlarms _instance = WarmerAlarms._internal();
  WarmerAlarms._internal();
  factory WarmerAlarms() => _instance;

  static const MethodChannel channel = MethodChannel('beebrain/warmer');

  /// Nur Android trägt die Kotlin-Seite. Auf allem anderen – und im Test –
  /// tut dieser Dienst nichts und sagt das auch.
  @visibleForTesting
  bool available = Platform.isAndroid;

  /// Darf die App melden? Falsch heißt: die Uhr läuft, sie meldet sich nur
  /// nicht.
  Future<bool> canNotify() async {
    if (!available) return false;
    try {
      return await channel.invokeMethod<bool>('canNotify') ?? false;
    } catch (e) {
      FeedbackService.log('⚠️ Meldungen nicht abfragbar: $e');
      return false;
    }
  }

  /// Nach der Erlaubnis fragen. Ab Android 13 erscheint der Systemdialog;
  /// vorher zählt allein, ob die Meldungen der App abgeschaltet sind.
  Future<bool> requestPermission() async {
    if (!available) return false;
    try {
      return await channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (e) {
      FeedbackService.log('⚠️ Erlaubnis nicht erfragbar: $e');
      return false;
    }
  }

  /// Eine Weckzeit setzen – die eine Stelle, die wirklich weckt.
  ///
  /// [kind] ist ein freier Text: die Kotlin-Seite rechnet ihre Kennung aus
  /// Eimer **und** Art, also hält jede Art ihre eigene Meldung. So passen
  /// „fertig", „zu lange" und die Schritte eines Intervalltimers
  /// nebeneinander, ohne sich zu überschreiben.
  ///
  /// Eine Fälligkeit in der Vergangenheit wird nicht gesetzt: eine Meldung,
  /// die sofort kommt, sagt nichts, was nicht schon auf dem Bildschirm steht.
  Future<bool> scheduleAt({
    required String bucketId,
    required String kind,
    required DateTime dueAt,
    required String title,
    required String text,
    AlarmChannel alarmChannel = AlarmChannel.warmer,
    DateTime? now,
  }) async {
    if (!available) return false;
    final jetzt = now ?? DateTime.now();
    if (!dueAt.isAfter(jetzt)) return false;

    try {
      return await channel.invokeMethod<bool>('schedule', {
            'bucketId': bucketId,
            'kind': kind,
            'dueAtMillis': dueAt.millisecondsSinceEpoch,
            'title': title,
            'text': text,
            'channel': alarmChannel.id,
          }) ??
          false;
    } catch (e) {
      FeedbackService.log('⚠️ Weckzeit nicht gesetzt: $e');
      return false;
    }
  }

  /// Eine der beiden Wärmeschrank-Weckzeiten für einen Eimer setzen. Eine
  /// zweite derselben Art ersetzt die erste; die andere Art bleibt stehen.
  ///
  /// Das trifft besonders [WarmerAlarmKind.zuLang] – steht der Eimer schon
  /// zu lange, ist die Warnung von vorgestern und wird nicht gesetzt.
  Future<bool> schedule({
    required HoneyBucketModel bucket,
    required HoneyWarmer warmer,
    WarmerAlarmKind kind = WarmerAlarmKind.fertig,
    DateTime? now,
  }) =>
      scheduleAt(
        bucketId: bucket.id,
        kind: kind.name,
        dueAt: dueAtOf(warmer, kind),
        title: titleFor(bucket, kind: kind),
        text: textFor(bucket, warmer, kind: kind),
        now: now,
      );

  /// Die Weckzeiten einer Uhr setzen – alle Schritte auf einmal.
  ///
  /// Sie stehen von Anfang an fest ([BucketTimerModel.dueTimes]), also werden
  /// sie im Voraus gesetzt: dann muss die Kotlin-Seite nichts nachstellen,
  /// und sie kommen auch, wenn die App nie wieder geöffnet wird. Gibt
  /// zurück, wie viele stehen – vorbei ist vorbei.
  Future<int> scheduleTimer({
    required HoneyBucketModel bucket,
    required BucketTimerModel timer,
    DateTime? now,
  }) async {
    var gesetzt = 0;
    for (var schritt = 1; schritt <= timer.repeats; schritt++) {
      final steht = await scheduleAt(
        bucketId: bucket.id,
        kind: timer.alarmKindOf(schritt),
        dueAt: timer.dueAtOf(schritt),
        title: timerTitleFor(bucket, timer),
        text: timerTextFor(timer, schritt),
        now: now,
      );
      if (steht) gesetzt++;
    }
    return gesetzt;
  }

  /// Die Weckzeiten einer Uhr wieder abnehmen – für den Stopp-Knopf.
  Future<void> cancelTimer(String bucketId, BucketTimerModel timer) =>
      cancel(bucketId, kinds: timer.alarmKinds);

  /// Nach einer Buchung: Ist der Eimer jetzt leer, kommen seine Weckzeiten
  /// weg.
  ///
  /// Die Uhren hat der Dienst schon beendet
  /// ([HoneyService.closeClocksOfEmptied]) – die Weckzeiten stehen aber auf
  /// dem Gerät, und dorthin kommt nur die Oberfläche. Ohne das meldete sich
  /// das Handy für einen Eimer, in dem nichts mehr ist.
  ///
  /// Abgenommen werden die Wärmeschrank-Meldungen und die Weckzeiten aller
  /// Uhren des Eimers, auch der schon abgeschlossenen: Eine Weckzeit, die
  /// nicht steht, abzunehmen tut nichts; eine stehende zu übersehen meldet
  /// sich.
  ///
  /// Gibt zurück, ob abgenommen wurde.
  Future<bool> cancelIfEmptied(String bucketId, {HoneyService? honey}) async {
    if (!available) return false;
    try {
      final dienst = honey ?? HoneyService();
      final eimer = await dienst.bucketById(bucketId);
      if (eimer == null || !eimer.isEmpty) return false;
      final uhren = await dienst.timersOf(eimer, onlyRunning: false);
      await cancel(bucketId, kinds: [
        for (final art in WarmerAlarmKind.values) art.name,
        for (final uhr in uhren) ...uhr.alarmKinds,
      ]);
      return true;
    } catch (e) {
      FeedbackService.log('⚠️ Weckzeit nicht abgenommen: $e');
      return false;
    }
  }

  /// Beide Weckzeiten setzen. Gibt zurück, wie viele davon stehen – null
  /// heißt: keine, meist weil der Eimer schon über beide Zeiten hinaus ist.
  Future<int> scheduleAll({
    required HoneyBucketModel bucket,
    required HoneyWarmer warmer,
    DateTime? now,
  }) async {
    var gesetzt = 0;
    for (final art in WarmerAlarmKind.values) {
      if (await schedule(
          bucket: bucket, warmer: warmer, kind: art, now: now)) {
        gesetzt++;
      }
    }
    return gesetzt;
  }

  /// Weckzeiten eines Eimers abnehmen.
  ///
  /// Ohne [kinds] die beiden Wärmeschrank-Meldungen – das ist der Normalfall
  /// beim Herausnehmen. Welche Arten es sonst gibt, weiß nur Dart: die Uhren
  /// stehen in der Datenbank, nicht in der Kotlin-Seite. Darum sagt der
  /// Aufruf, was abzunehmen ist, und Kotlin rechnet nur noch die Kennungen.
  Future<void> cancel(String bucketId, {List<String>? kinds}) async {
    if (!available) return;
    final arten = kinds ?? [for (final a in WarmerAlarmKind.values) a.name];
    if (arten.isEmpty) return;
    try {
      await channel.invokeMethod<bool>(
          'cancel', {'bucketId': bucketId, 'kinds': arten});
    } catch (e) {
      FeedbackService.log('⚠️ Weckzeit nicht abgenommen: $e');
    }
  }

  /// Alle Weckzeiten abnehmen, die gerade stehen.
  ///
  /// Das Gegenstück zu [reregister], und aus demselben Grund nötig: Wird
  /// der Bestand gelöscht oder durch eine Sicherung ersetzt, gehören die
  /// stehenden Weckzeiten zu Eimern, die es danach nicht mehr gibt. Eine
  /// Meldung über einen Eimer, den die App nicht kennt, ist schlimmer als
  /// keine Meldung.
  ///
  /// [cancel] braucht die Kennung, und die ist hinterher nicht mehr zu
  /// holen — also wird **vor** dem Löschen abgenommen. Gibt zurück, für
  /// wie viele Eimer abgenommen wurde.
  Future<int> cancelAll({HoneyService? honey}) async {
    if (!available) return 0;
    try {
      final dienst = honey ?? HoneyService();
      // Die weitere Liste, nicht die laufenden Uhren: Was abzunehmen ist,
      // richtet sich nach dem, was stehen könnte – siehe
      // [HoneyService.bucketIdsWithClocks].
      final kennungen = await dienst.bucketIdsWithClocks();
      for (final kennung in kennungen) {
        await cancel(kennung);
      }
      if (kennungen.isNotEmpty) {
        FeedbackService.log(
            '⏱️ Wärmeschrank: Weckzeiten von ${kennungen.length} Eimern '
            'abgenommen');
      }
      return kennungen.length;
    } catch (e) {
      FeedbackService.log('⚠️ Weckzeiten nicht abgenommen: $e');
      return 0;
    }
  }

  /// Die offenen Uhren neu anmelden – beim Start der App.
  ///
  /// Ein Neustart des Handys löscht alle Weckzeiten. Die Uhren selbst stehen
  /// im Eimer-Verlauf, also lassen sie sich von dort wiederherstellen. Gibt
  /// zurück, für wie viele Uhren wieder mindestens eine Weckzeit steht.
  Future<int> reregister({HoneyService? honey, DateTime? now}) async {
    if (!available) return 0;
    try {
      final offen = await (honey ?? HoneyService()).runningWarmers();
      var gesetzt = 0;
      for (final uhr in offen) {
        final stehen = await scheduleAll(
            bucket: uhr.bucket, warmer: uhr.warmer, now: now);
        if (stehen > 0) gesetzt++;
      }
      // Die Maßnahmen- und Intervall-Uhren stehen in einer eigenen Tabelle,
      // nicht im Verlauf – sie kommen deshalb aus einer zweiten Abfrage,
      // werden aber genauso behandelt.
      final uhren = await (honey ?? HoneyService()).runningTimers();
      for (final lauf in uhren) {
        final stehen = await scheduleTimer(
            bucket: lauf.bucket, timer: lauf.timer, now: now);
        if (stehen > 0) gesetzt++;
      }

      final alle = offen.length + uhren.length;
      if (alle > 0) {
        FeedbackService.log(
            '⏱️ Wärmeschrank: $gesetzt von $alle Uhren angemeldet');
      }
      return gesetzt;
    } catch (e) {
      FeedbackService.log('⚠️ Uhren nicht wieder angemeldet: $e');
      return 0;
    }
  }

  /// Wann die Meldung dieser Art fällig ist. Eine Stelle, damit „fertig" und
  /// „zu lange" nicht an zwei Orten gegen verschiedene Zeiten rechnen.
  @visibleForTesting
  static DateTime dueAtOf(HoneyWarmer warmer, WarmerAlarmKind kind) =>
      switch (kind) {
        WarmerAlarmKind.fertig => warmer.dueAt,
        WarmerAlarmKind.zuLang => warmer.tooLongAt,
      };

  /// Der Titel der Meldung. Der Code steht vorn: er ist das, was auf dem
  /// Eimer steht.
  @visibleForTesting
  static String titleFor(
    HoneyBucketModel bucket, {
    WarmerAlarmKind kind = WarmerAlarmKind.fertig,
  }) =>
      switch (kind) {
        WarmerAlarmKind.fertig => 'Eimer ${bucket.code} ist durchgewärmt',
        WarmerAlarmKind.zuLang => 'Eimer ${bucket.code} steht seit '
            '${HoneyWarmer.readableDuration(HoneyWarmer.maxHours)} im '
            'Wärmeschrank',
      };

  /// Der Titel der Uhr-Meldung: was zu tun ist, an welchem Eimer.
  @visibleForTesting
  static String timerTitleFor(
          HoneyBucketModel bucket, BucketTimerModel timer) =>
      '${timer.label}: Eimer ${bucket.code}';

  /// Bei einem Intervall steht dabei, der wievielte Durchgang es ist –
  /// sieben gleiche Meldungen hintereinander sagen sonst nicht, wo man ist.
  @visibleForTesting
  static String timerTextFor(BucketTimerModel timer, int schritt) =>
      timer.repeats <= 1
          ? '${BucketTimerModel.readableMinutes(timer.intervalMinutes)} sind um.'
          : '$schritt von ${timer.repeats} – '
              '${BucketTimerModel.readableMinutes(timer.intervalMinutes)} sind um.';

  @visibleForTesting
  static String textFor(
    HoneyBucketModel bucket,
    HoneyWarmer warmer, {
    WarmerAlarmKind kind = WarmerAlarmKind.fertig,
  }) =>
      switch (kind) {
        WarmerAlarmKind.fertig =>
          '${bucket.varietyLabel} stand ${warmer.requiredHours} h im '
              'Wärmeschrank und kann heraus.',
        // Kein Vorwurf, sondern der Grund: bei 40 °C über Tage reißt der HMF
        // die Grenzwerte, und Diastase und Invertase gehen kaputt.
        WarmerAlarmKind.zuLang =>
          'Bei 40 °C über Tage steigt der HMF – er sollte heraus.',
      };
}
