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

  /// Eine der beiden Weckzeiten für einen Eimer setzen. Eine zweite derselben
  /// Art ersetzt die erste; die andere Art bleibt stehen.
  ///
  /// Eine Fälligkeit in der Vergangenheit wird nicht gesetzt: eine Meldung,
  /// die sofort kommt, sagt nichts, was nicht schon am Eimer steht. Das trifft
  /// besonders [WarmerAlarmKind.zuLang] – steht der Eimer schon zu lange, ist
  /// die Warnung von vorgestern.
  Future<bool> schedule({
    required HoneyBucketModel bucket,
    required HoneyWarmer warmer,
    WarmerAlarmKind kind = WarmerAlarmKind.fertig,
    DateTime? now,
  }) async {
    if (!available) return false;
    final jetzt = now ?? DateTime.now();
    final faellig = dueAtOf(warmer, kind);
    if (!faellig.isAfter(jetzt)) return false;

    try {
      return await channel.invokeMethod<bool>('schedule', {
            'bucketId': bucket.id,
            'kind': kind.name,
            'dueAtMillis': faellig.millisecondsSinceEpoch,
            'title': titleFor(bucket, kind: kind),
            'text': textFor(bucket, warmer, kind: kind),
          }) ??
          false;
    } catch (e) {
      FeedbackService.log('⚠️ Weckzeit nicht gesetzt: $e');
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

  /// Beide Weckzeiten eines Eimers abnehmen.
  ///
  /// Ein Aufruf für beide: welche Arten es gibt, weiß die Kotlin-Seite, und
  /// sie rechnet die Kennungen sowieso selbst.
  Future<void> cancel(String bucketId) async {
    if (!available) return;
    try {
      await channel.invokeMethod<bool>('cancel', {'bucketId': bucketId});
    } catch (e) {
      FeedbackService.log('⚠️ Weckzeit nicht abgenommen: $e');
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
      if (offen.isNotEmpty) {
        FeedbackService.log(
            '⏱️ Wärmeschrank: $gesetzt von ${offen.length} Uhren angemeldet');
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
