import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../utils/feedback_service.dart';

/// Was aus einem Diktat geworden ist.
enum SpeechOutcome {
  /// Es wurde etwas verstanden. Der Text steht in [SpeechResult.text].
  heard,

  /// Abgebrochen oder nichts verstanden. **Kein Fehler:** Wer das Fenster
  /// zumacht, hat nichts falsch gemacht, und eine Beschwerde darüber wäre
  /// eine Beschwerde über eine Entscheidung.
  nothing,

  /// Auf dem Gerät nimmt keine App Sprache an.
  noApp,

  /// Kein Android (Test oder Rechner): hier gibt es diesen Weg nicht.
  unsupported,

  /// Etwas ist schiefgegangen.
  failed,
}

/// Das Ergebnis eines Diktats: was passiert ist und, wenn etwas verstanden
/// wurde, der Text.
class SpeechResult {
  const SpeechResult(this.outcome, [this.text]);

  final SpeechOutcome outcome;
  final String? text;

  /// Der Text, wenn einer da ist – sonst null. Leerer Text zählt als nichts.
  String? get spoken {
    final t = (text ?? '').trim();
    return t.isEmpty ? null : t;
  }
}

/// Diktieren statt tippen.
///
/// Der Grund steht in der Idee: *„Eingeben, ohne das Handy allzu dreckig zu
/// machen."* An klebrigen Händen ist jeder Tastendruck einer zu viel.
///
/// Aufgenommen wird nicht hier, sondern in Androids Spracheingabe-App — siehe
/// `SpeechInput.kt`. Darum braucht BeeBrain **kein Mikrofonrecht**, und es
/// gibt kein neues Gradle-Paket, das am nächsten AGP-Sprung zerbricht.
///
/// Was es **nicht** kann: mitschreiben, während gesprochen wird. Das Fenster
/// nimmt einen Satz und geht wieder. Darum heißt der Knopf „Diktieren" und
/// nicht „Aufnehmen".
class SpeechService {
  static const MethodChannel _kanal = MethodChannel('beebrain/speech');

  /// Zum Prüfen herausziehbar: im Betrieb geht alles über den Kanal.
  @visibleForTesting
  static Future<bool> Function()? availableFn;

  /// Dito für das Diktat selbst.
  @visibleForTesting
  static Future<SpeechResult> Function(String? prompt)? listenFn;

  /// Einmal gefragt, dann gemerkt: Die Antwort ändert sich während eines
  /// Laufs nicht, und jeder Bildschirm mit einem Textfeld fragt sie.
  static bool? _vorhanden;

  /// Nur für Tests: die gemerkte Antwort wieder vergessen.
  @visibleForTesting
  static void resetCache() => _vorhanden = null;

  /// Gibt es auf diesem Gerät eine Spracheingabe?
  ///
  /// Ohne diese Frage stünde ein Mikrofon-Knopf da, der nichts tut — und das
  /// ist schlimmer als kein Knopf.
  static Future<bool> available() async {
    final gemerkt = _vorhanden;
    if (gemerkt != null) return gemerkt;

    final frage = availableFn;
    if (frage != null) {
      final antwort = await frage();
      _vorhanden = antwort;
      return antwort;
    }

    try {
      final antwort = await _kanal.invokeMethod<bool>('available');
      _vorhanden = antwort ?? false;
    } on MissingPluginException {
      // Kein Android: im Test und am Rechner gibt es diesen Weg nicht.
      _vorhanden = false;
    } on PlatformException catch (e, s) {
      FeedbackService.logError(
        'Spracheingabe nicht prüfbar: ${e.message}',
        context: 'SpeechService.available',
        stackTrace: s,
      );
      _vorhanden = false;
    }
    return _vorhanden ?? false;
  }

  /// Öffnet das Diktat-Fenster. [prompt] ist der Satz darin — er soll sagen,
  /// **wofür** gesprochen wird („Notiz zur Maßnahme").
  static Future<SpeechResult> listen({String? prompt}) async {
    final weg = listenFn;
    if (weg != null) return weg(prompt);

    try {
      final text = await _kanal.invokeMethod<String>('listen', {
        'prompt': prompt,
      });
      final sauber = (text ?? '').trim();
      return sauber.isEmpty
          ? const SpeechResult(SpeechOutcome.nothing)
          : SpeechResult(SpeechOutcome.heard, sauber);
    } on MissingPluginException {
      return const SpeechResult(SpeechOutcome.unsupported);
    } on PlatformException catch (e, s) {
      if (e.code == 'keine_spracheingabe') {
        // Dann war die Prüfung von eben überholt – zwischen Frage und
        // Antwort kann die Spracheingabe deinstalliert worden sein.
        _vorhanden = false;
        return const SpeechResult(SpeechOutcome.noApp);
      }
      if (e.code == 'schon_offen') {
        // Zweimal getippt. Das offene Fenster antwortet; hier gibt es
        // nichts zu melden.
        return const SpeechResult(SpeechOutcome.nothing);
      }
      FeedbackService.logError(
        'Diktat fehlgeschlagen: ${e.message}',
        context: 'SpeechService.listen',
        stackTrace: s,
      );
      return const SpeechResult(SpeechOutcome.failed);
    }
  }

  /// Der Satz, wenn kein Text herauskam. Null heißt: nichts sagen.
  ///
  /// Hier und nicht in den Bildschirmen: Zwanzig Felder mit zwanzig
  /// Fassungen desselben Satzes wären zwanzig Gelegenheiten, etwas anderes
  /// zu versprechen.
  static String? failureMessage(SpeechOutcome outcome) => switch (outcome) {
        SpeechOutcome.heard => null,
        // Abbrechen ist eine Entscheidung, keine Meldung.
        SpeechOutcome.nothing => null,
        SpeechOutcome.noApp =>
          'Auf diesem Handy nimmt keine App Sprache an. In den '
              'Android-Einstellungen unter Sprache und Eingabe lässt sich '
              'eine Spracheingabe einrichten.',
        SpeechOutcome.unsupported => 'Diktieren geht nur auf dem Handy.',
        SpeechOutcome.failed => 'Das Diktat ist schiefgegangen.',
      };

  /// Hängt [gesprochen] an [vorhanden] an.
  ///
  /// Angehängt und nicht ersetzt: Wer schon getippt hat und dann diktiert,
  /// will nicht sein Getipptes verlieren. Zwischen zwei Sätzen kommt ein
  /// Leerzeichen, und wenn der erste nicht auf ein Satzzeichen endet, ein
  /// Punkt davor — sonst wächst eine Notiz zu einem Wortstrom zusammen.
  static String append(String vorhanden, String gesprochen) {
    final alt = vorhanden.trimRight();
    final neu = gesprochen.trim();
    if (neu.isEmpty) return vorhanden;
    if (alt.isEmpty) return neu;
    // Auslassungspunkte, schließende Anführungszeichen und Klammern zählen
    // mit: „Mal sehen…" braucht keinen Punkt dahinter, und „(siehe oben)"
    // auch nicht.
    final endetMitZeichen = RegExp(r'[.!?,;:…–"»)\]-]$').hasMatch(alt);
    return endetMitZeichen ? '$alt $neu' : '$alt. $neu';
  }
}
