import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../utils/bucket_code.dart';
import 'bucket_scan_service.dart';
import 'code_scan_service.dart';
import 'scan_stream_gate.dart';

/// Was ein Bild aus dem Kamerastrom ergeben hat.
///
/// Zwei Felder und eine Regel: Steht ein [wert] da, rastet der Sucher ein.
/// Alles andere ist Weitersuchen – mit oder ohne etwas zu sagen.
class FrameOutcome {
  /// Was im Sucher stehen soll. `null` heißt: die Aufforderung des Lesers
  /// zeigen („Code hinhalten").
  final String? hinweis;

  /// Der gelesene Wert, sobald er sitzt – sonst `null`.
  final String? wert;

  /// Rastet der Sucher ein?
  bool get nehmen => wert != null;

  const FrameOutcome._({this.hinweis, this.wert});

  /// Nichts im Bild. Weitersuchen, ohne etwas zu sagen.
  const FrameOutcome.weiterSuchen() : this._();

  /// Weitersuchen, aber mit einem Satz dazu.
  const FrameOutcome.sagt(String text) : this._(hinweis: text);

  /// Gefunden.
  const FrameOutcome.nehmen(String wert) : this._(wert: wert);
}

/// Wer ein Bild aus dem Strom liest und sagt, was daraus folgt.
///
/// Der Sucher ([CameraScanScreen]) kennt nur diese Schnittstelle. Das ist
/// der Grund, warum es **einen** Sucher gibt und nicht zwei: Kamera,
/// Lebenszyklus, Absagen, Licht und Pause sind an beiden Stellen
/// dieselben, und Kamerafehler sind genau die, die man nicht zweimal
/// pflegen will.
abstract class FrameReader {
  /// Was oben im Balken steht.
  String get titel;

  /// Was im Sucher steht, solange nichts im Bild ist.
  String get aufforderung;

  /// Ein Bild lesen. Wirft nicht – ein Fehlschlag mitten im Strom darf
  /// den Sucher nicht mitnehmen.
  Future<FrameOutcome> read({
    required Uint8List bytes,
    required InputImageMetadata metadata,
  });

  /// Die native Erkennung freigeben.
  Future<void> dispose();
}

/// QR-Codes aus dem Strom – das Verhalten aus Build 38, unverändert.
class QrFrameReader implements FrameReader {
  final CodeScanService _codes = CodeScanService();

  @override
  String get titel => 'Scannen';

  @override
  String get aufforderung => 'Code hinhalten';

  @override
  Future<FrameOutcome> read({
    required Uint8List bytes,
    required InputImageMetadata metadata,
  }) async {
    final lesung = await _codes.readFrame(bytes: bytes, metadata: metadata);
    final schritt = ScanStreamDecision.from(lesung);
    return switch (schritt.step) {
      ScanStreamStep.weiterSuchen => const FrameOutcome.weiterSuchen(),
      ScanStreamStep.mehrereImBild =>
        const FrameOutcome.sagt('Mehrere Codes im Bild — näher ran'),
      ScanStreamStep.nehmen => FrameOutcome.nehmen(schritt.value!),
    };
  }

  @override
  Future<void> dispose() => _codes.dispose();
}

/// Rastet erst ein, wenn **zweimal hintereinander derselbe** Wert
/// herauskommt.
///
/// Der Unterschied zu QR, und er ist nicht kosmetisch: Ein QR-Code trägt
/// eine Prüfsumme, eine Textlesung nicht. Im Strom sieht ML Kit dasselbe
/// Geschriebene fünfmal je Sekunde, und ein einzelnes verwackeltes Bild
/// kann über die Verwechslungsstufen beim falschen Eimer landen. Der
/// falsche Eimer ist schlimmer als keiner – er bucht still auf den
/// falschen Honig.
///
/// Zweimal dasselbe kostet eine Fünftelsekunde. Ein falscher Eimer kostet
/// einen Abend.
class RepeatGuard {
  RepeatGuard({this.noetig = 2});

  /// Wie oft derselbe Wert kommen muss. Zwei ist der Anfangswert und
  /// steht an dieser einen Stelle.
  final int noetig;

  String? _letzter;
  int _wieOft = 0;

  /// Wie oft der aktuelle Wert schon hintereinander kam.
  int get wieOft => _wieOft;

  /// Ein Bild hat [wert] ergeben – `null`, wenn nichts getroffen wurde.
  ///
  /// Gibt den Wert zurück, sobald er sitzt, sonst `null`.
  ///
  /// **Jeder andere Wert setzt zurück, und `null` auch.** Ein Blick weg
  /// und zurück fängt neu an: Zwei Treffer mit einem Fehlschlag dazwischen
  /// sind keine Bestätigung, sondern zwei einzelne Lesungen.
  String? sieht(String? wert) {
    if (wert == null) {
      _letzter = null;
      _wieOft = 0;
      return null;
    }
    if (wert == _letzter) {
      _wieOft++;
    } else {
      _letzter = wert;
      _wieOft = 1;
    }
    return _wieOft >= noetig ? wert : null;
  }
}

/// Den handgeschriebenen Eimer-Code aus dem Strom lesen.
///
/// Der entscheidende Gedanke steht schon bei [BucketCode]: Die App vergibt
/// die Codes selbst und kennt daher die Liste aller gültigen. Dieser Leser
/// sucht deshalb **nicht nach Text, sondern nach einem Eimer, den es
/// gibt** – aus unzuverlässiger Handschrift-Erkennung wird so ein
/// brauchbares Werkzeug.
///
/// Warum der Strom und nicht das Foto: Ein Standbild ist **ein** Versuch,
/// und wenn der unscharf war, war er es. Der Strom gibt fünf Lesungen je
/// Sekunde, und es genügt, wenn eine davon scharf ist.
class BucketCodeFrameReader implements FrameReader {
  BucketCodeFrameReader({required this.codes, BucketScanService? scan})
      : _scan = scan ?? BucketScanService();

  /// Alle vergebenen Codes. **Einmal beim Öffnen geladen**, nicht je
  /// Bild: Fünf Datenbankabfragen je Sekunde für eine Liste, die sich
  /// währenddessen nicht ändert, wären verschenkte Rechenzeit.
  final List<String> codes;

  final BucketScanService _scan;

  final RepeatGuard _guard = RepeatGuard();

  @override
  String get titel => 'Eimer-Code lesen';

  @override
  String get aufforderung => 'Den Code ins Bild halten';

  @override
  Future<FrameOutcome> read({
    required Uint8List bytes,
    required InputImageMetadata metadata,
  }) async {
    final lesung = await _scan.readFrame(bytes: bytes, metadata: metadata);
    return entscheide(lesung);
  }

  /// Aus einer Lesung wird ein Satz – rein, und darum ohne Kamera
  /// prüfbar.
  ///
  /// Dass **„Gelesen: …" überhaupt dasteht**, ist Absicht und nicht
  /// Beiwerk: Der Imker sieht damit live, was ML Kit von seiner Schrift
  /// versteht. Steht da nie etwas, liegt es an der Erkennung; steht da
  /// Text, aber kein Eimer wird getroffen, liegt es am Abgleich. Die
  /// Diagnose steckt damit im Werkzeug statt in einem Fehlerbericht.
  FrameOutcome entscheide(BucketScanReading lesung) {
    if (lesung.didNotRun) {
      _guard.sieht(null);
      return const FrameOutcome.sagt(
          'Die Texterkennung läuft nicht — bitte melden');
    }
    if (lesung.isEmpty) {
      _guard.sieht(null);
      return const FrameOutcome.weiterSuchen();
    }

    final treffer = BucketCode.matchAny(lesung.fragments, codes);
    final code = treffer.code;
    if (code == null) {
      _guard.sieht(null);
      if (treffer.confidence == BucketCodeConfidence.ambiguous) {
        return const FrameOutcome.sagt('Mehrere Eimer passen — näher ran');
      }
      return FrameOutcome.sagt('Gelesen: ${kurz(lesung.rawText)} — kein '
          'Eimer dazu');
    }

    final sitzt = _guard.sieht(code);
    if (sitzt == null) return FrameOutcome.sagt('$code? — noch halten');
    return FrameOutcome.nehmen(sitzt);
  }

  /// Die Lesung auf eine Zeile bringen. Aus dem Strom kommt der ganze
  /// Text im Bild, nicht nur der Code.
  static String kurz(String roh) {
    final eine = roh.replaceAll(RegExp(r'\s+'), ' ').trim();
    return eine.length <= 24 ? eine : '${eine.substring(0, 24)}…';
  }

  @override
  Future<void> dispose() => _scan.dispose();
}
