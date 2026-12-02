import 'code_scan_service.dart';

/// Wann ein Bild aus dem Kamerastrom gelesen werden darf.
///
/// Der Strom liefert dreißig Bilder je Sekunde; ML Kit braucht für jedes
/// Rechenzeit. Ohne Tor laufen die Lesungen auf, das Bild ruckelt und das
/// Handy wird warm — und schneller erkannt wird dadurch nichts, weil
/// zwischen zwei Bildern dreißig Millisekunden liegen und der Code sich
/// darin nicht bewegt hat.
///
/// Drei Regeln, und alle drei ohne Kamera prüfbar:
///
///   * **Eins zur Zeit.** Ein zweites Bild, während das erste gelesen
///     wird, bringt nichts und kostet.
///   * **Mindestens [minAbstand]** zwischen zwei Lesungen.
///   * **Nach einem Treffer: Schluss** ([aus]). Danach wird das Blatt
///     aufgemacht, und ein Nachzügler aus dem Strom würde ein zweites
///     aufmachen.
class ScanStreamGate {
  ScanStreamGate({this.minAbstand = const Duration(milliseconds: 200)});

  /// Der kleinste Abstand zwischen zwei **begonnenen** Lesungen.
  ///
  /// Gemessen ab dem Beginn, nicht ab dem Ende: Gemessen werden soll ein
  /// Takt, und der hängt nicht daran, wie lange ML Kit beim letzten Bild
  /// gebraucht hat.
  ///
  /// 200 ms ist ein Anfangswert, kein Messwert — fünf Lesungen je
  /// Sekunde. Die Zahl steht an dieser einen Stelle.
  final Duration minAbstand;

  bool _laeuft = false;
  bool _aus = false;
  DateTime? _begonnen;

  /// Läuft gerade eine Lesung?
  bool get laeuft => _laeuft;

  /// Ist das Tor endgültig zu?
  bool get istAus => _aus;

  /// Darf jetzt gelesen werden?
  bool darfLesen(DateTime jetzt) {
    if (_aus || _laeuft) return false;
    final letzte = _begonnen;
    if (letzte != null && jetzt.difference(letzte) < minAbstand) return false;
    return true;
  }

  /// Eine Lesung hat begonnen.
  void begonnen(DateTime jetzt) {
    _laeuft = true;
    _begonnen = jetzt;
  }

  /// Die Lesung ist fertig — gleich, was sie ergeben hat.
  void beendet() {
    _laeuft = false;
  }

  /// Schluss. Wirkt auch, während eine Lesung läuft, und lässt sich nicht
  /// zurücknehmen: Ein Tor, das wieder aufgeht, ist keins.
  void aus() {
    _aus = true;
    _laeuft = false;
  }
}

/// Was aus einer Lesung im Sucher folgt.
enum ScanStreamStep {
  /// Kein Code im Bild. Weitersuchen, ohne etwas zu sagen.
  weiterSuchen,

  /// Mehrere Codes im Bild. **Nicht** auslösen.
  mehrereImBild,

  /// Genau einer. Den nehmen.
  nehmen,
}

/// Die Entscheidung über eine Lesung aus dem Strom — rein.
///
/// Die eigentliche Regel steckt in [ScanStreamStep.mehrereImBild]: Stehen
/// zehn Eimer im Regal und zwei davon im Bild, löst **nichts** aus. Den
/// ersten zu nehmen wäre geraten, den größten zu nehmen auch, und der
/// falsche Eimer ist schlimmer als keiner — er bucht still auf das
/// falsche Glas. Stattdessen „näher ran": Zielen kostet eine Sekunde,
/// eine falsche Buchung einen Abend.
class ScanStreamDecision {
  final ScanStreamStep step;

  /// Der Code, wenn genau einer im Bild war — sonst `null`.
  final String? value;

  const ScanStreamDecision._(this.step, [this.value]);

  /// Ein Fehlschlag der Erkennung braucht keinen eigenen Zweig: Eine
  /// gescheiterte Lesung trägt keine Codes und ist damit „weitersuchen".
  /// Gemeldet wird er im Strom auch nicht — er käme fünfmal je Sekunde.
  /// Beim Foto wird er gemeldet, denn dort ist es die eine Lesung, auf
  /// die der Imker gewartet hat.
  factory ScanStreamDecision.from(CodeScanReading lesung) {
    return switch (lesung.codes.length) {
      0 => const ScanStreamDecision._(ScanStreamStep.weiterSuchen),
      1 => ScanStreamDecision._(ScanStreamStep.nehmen, lesung.codes.first),
      _ => const ScanStreamDecision._(ScanStreamStep.mehrereImBild),
    };
  }
}
