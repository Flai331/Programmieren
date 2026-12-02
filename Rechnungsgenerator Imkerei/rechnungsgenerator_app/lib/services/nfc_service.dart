import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/ndef_record.dart';

/// Ob dieses Gerät NFC kann – und ob es gerade an ist.
enum NfcState {
  /// Da und eingeschaltet. Lesen kann losgehen.
  bereit,

  /// Das Gerät hat NFC, es ist aber abgeschaltet. Anmachen kann nur der
  /// Imker in den Android-Einstellungen; eine App darf das nicht.
  aus,

  /// Dieses Gerät hat kein NFC. Dann bleibt der QR-Code – und das ist
  /// kein Notnagel, sondern der gleichwertige Weg.
  fehlt,
}

/// Was beim Beschreiben herauskam.
///
/// Vier Antworten, und sie sind wirklich verschieden — darum keine
/// „ging / ging nicht"-Entscheidung: Der Imker muss wissen, ob er einen
/// anderen Chip holen, einen kürzeren Text nehmen oder nur noch einmal
/// anlegen soll.
enum NfcWriteResult {
  /// Steht drauf.
  geschrieben,

  /// Der Text passt nicht in den Platz, den der Chip hat.
  zuKlein,

  /// Der Chip kann kein NDEF, ist schreibgeschützt, oder das Schreiben
  /// scheiterte. Dann bleibt der Weg „Nummer merken": Die Seriennummer
  /// steht fest im Chip und ist auch ohne ein geschriebenes Byte lesbar.
  nichtMoeglich,

  /// Es wurde kein Chip angelegt. Kein Fehlschlag, nur kein Chip.
  keinChip,
}

/// Was ein angelegter Chip gesagt hat.
class NfcChipReading {
  /// Die Seriennummer des Chips, als Hex-Paare. Sie steht fest im Chip
  /// und ist nicht beschreibbar – darum taugt sie als Kennung auch für
  /// einen Chip, auf dem noch nichts steht.
  final String id;

  /// Welche Techniken der Chip beherrscht, wie Android sie nennt. Nur
  /// zum Anzeigen: Daran erkennt man, ob ein fremder Chip (eine Karte,
  /// ein Schlüsselband) überhaupt beschreibbar wäre.
  final List<String> techniken;

  /// Der erste lesbare Datensatz, wenn einer drauf ist. `null` heißt
  /// „leerer oder nicht gelesener Chip" – nicht „kaputt".
  final String? text;

  /// Wie viele Bytes auf den Chip passen. `null`, wenn der Chip kein
  /// NDEF kann.
  final int? platzBytes;

  /// Ob sich der Chip beschreiben lässt. `null` wie bei [platzBytes].
  final bool? beschreibbar;

  const NfcChipReading({
    required this.id,
    required this.techniken,
    this.text,
    this.platzBytes,
    this.beschreibbar,
  });

  /// Welchen Wert dieser Chip zum Nachschlagen beiträgt: den **Inhalt**,
  /// wenn einer draufsteht, sonst die **Nummer**.
  ///
  /// Beides ist richtig, und zwar nacheinander: Ein beschriebener Chip
  /// trägt denselben Wert wie der gedruckte Aufkleber, und dann führen Chip
  /// und Etikett am selben Eimer zum selben Ergebnis. Ein fabrikneuer Chip
  /// hat keinen Inhalt — dann bleibt [id], und die steht fest im Chip.
  ///
  /// `null`, wenn beides leer ist: Dann gibt es nichts nachzuschlagen, und
  /// eine leere Zeichenkette zu lernen wäre eine Zuordnung ins Nichts.
  String? get scanValue {
    final inhalt = (text ?? '').trim();
    if (inhalt.isNotEmpty) return inhalt;
    final nummer = id.trim();
    return nummer.isEmpty ? null : nummer;
  }
}

/// NFC-Chips lesen.
///
/// Die einzige Stelle der App, die `nfc_manager` anfasst. Dasselbe
/// Muster wie bei `TapoKlap` und `CodeScanService`: Die Abhängigkeit
/// steckt in einem Dienst, damit ihr Wegfall nicht die halbe App
/// mitnimmt.
///
/// **Ohne Gerät gibt es hier nichts.** `NfcManager.instance` wirft auf
/// jeder anderen Plattform als Android und iOS einen [UnsupportedError]
/// – im Test also sofort. Darum fragt jeder Zugriff zuerst
/// [verfuegbar], und [stateOverride] setzt im Test eine Antwort, ohne
/// das Paket zu berühren.
class NfcService {
  /// Nur Android. Für iOS gibt es in diesem Projekt keinen
  /// Plattform-Ordner, also auch keinen Weg, es zu prüfen – und was
  /// nicht geprüft ist, wird nicht behauptet.
  static bool get verfuegbar => Platform.isAndroid;

  /// Test-Naht: eine Antwort auf [state], ohne das Paket anzufassen.
  @visibleForTesting
  static NfcState? stateOverride;

  /// Test-Naht: eine Lesung, ohne Chip und ohne Gerät.
  @visibleForTesting
  static NfcChipReading? readingOverride;

  /// Test-Naht: eine Antwort auf [writeOnce], ohne Chip und ohne Gerät.
  @visibleForTesting
  static NfcWriteResult? writeOverride;

  /// Wie oft eine Sitzung aufgemacht wurde.
  ///
  /// Nur zum Prüfen da, und dafür nötig: Auf dem Rechner wirft jeder
  /// Griff zum Paket. Ein Test gegen [readOnce] allein kann deshalb
  /// nicht unterscheiden, ob gar keine Sitzung aufgemacht wurde oder
  /// ob eine aufging und scheiterte – und genau das ist der
  /// Unterschied, auf den es bei abgeschaltetem NFC ankommt.
  @visibleForTesting
  static int sessionsStarted = 0;

  /// Hat dieses Gerät NFC, und ist es an?
  ///
  /// Fragt bei jedem Aufruf neu: Der Imker kann NFC zwischendurch
  /// abschalten, und ein gemerkter Wert wäre dann eine Lüge.
  static Future<NfcState> state() async {
    if (stateOverride != null) return stateOverride!;
    // Der Fang unten würde den `UnsupportedError` auch abräumen. Diese
    // Zeile steht trotzdem hier: Sie spart auf jeder anderen Plattform
    // eine geworfene Ausnahme je Aufruf, und sie ist die **einzige**
    // Stelle, die „nur Android ist geprüft" entscheidet – auf iOS würde
    // das Paket sonst antworten, ohne dass es hier je gelaufen ist.
    if (!verfuegbar) return NfcState.fehlt;
    try {
      final antwort = await NfcManager.instance.checkAvailability();
      return switch (antwort) {
        NfcAvailability.enabled => NfcState.bereit,
        NfcAvailability.disabled => NfcState.aus,
        NfcAvailability.unsupported => NfcState.fehlt,
      };
    } catch (_) {
      // Ein Paket, das sich nicht fragen lässt, ist für den Imker
      // dasselbe wie ein Gerät ohne NFC.
      return NfcState.fehlt;
    }
  }

  /// Einen Chip lesen – einen, dann ist Schluss.
  ///
  /// Gibt `null` zurück, wenn in [timeout] keiner angelegt wurde oder
  /// die Sitzung nicht aufging. Die Sitzung wird in **jedem** Fall
  /// geschlossen: Eine offene NFC-Sitzung hält das Funkteil wach.
  static Future<NfcChipReading?> readOnce({
    Duration timeout = const Duration(seconds: 25),
  }) async {
    if (readingOverride != null) return readingOverride;
    if (await state() != NfcState.bereit) return null;

    final fertig = Completer<NfcChipReading?>();
    try {
      sessionsStarted++;
      await NfcManager.instance.startSession(
        pollingOptions: NfcPollingOption.values.toSet(),
        onDiscovered: (tag) {
          if (fertig.isCompleted) return;
          fertig.complete(_lesen(tag));
        },
      );
    } catch (_) {
      return null;
    }

    try {
      return await fertig.future.timeout(timeout, onTimeout: () => null);
    } finally {
      try {
        await NfcManager.instance.stopSession();
      } catch (_) {
        // Eine Sitzung, die sich nicht schließen lässt, ist schon zu.
      }
    }
  }

  /// Einen Chip beschreiben – einen, dann ist Schluss.
  ///
  /// Geschrieben wird **ein Text-Datensatz** mit demselben Wert, den auch
  /// der gedruckte QR-Code trägt. Ein Chip und ein Aufkleber am selben
  /// Eimer führen dann zum selben Ergebnis, und [NfcChipReading.scanValue]
  /// liest ihn wieder heraus.
  ///
  /// Was [NfcWriteResult] zurückkommt, steht dort beschrieben. Die Sitzung
  /// wird in **jedem** Fall geschlossen: Eine offene NFC-Sitzung hält das
  /// Funkteil wach.
  ///
  /// Ein leerer [text] wirft: Ein beschriebener Chip ohne Inhalt ist
  /// schlimmer als ein unbeschriebener, weil er beschrieben *aussieht*.
  ///
  /// Ein Chip ohne NDEF-Formatierung wird formatiert, wenn Android das
  /// anbietet (`NdefFormatableAndroid`). Greift auch das nicht, ist der
  /// Chip nicht beschreibbar – dann bleibt „Nummer merken".
  static Future<NfcWriteResult> writeOnce(
    String text, {
    Duration timeout = const Duration(seconds: 25),
  }) async {
    if (text.trim().isEmpty) {
      // Kein Chip-Fall, sondern ein Denkfehler im Aufruf: Ein Chip mit
      // leerem Text liest sich wie ein leerer Chip ([ndefText] gibt dort
      // `null`), und dann wäre er beschrieben und trotzdem nutzlos.
      throw ArgumentError.value(
          text, 'text', 'Ein Chip ohne Inhalt ist ein leerer Chip');
    }
    if (writeOverride != null) return writeOverride!;
    if (await state() != NfcState.bereit) return NfcWriteResult.nichtMoeglich;

    final nachricht = NdefMessage(records: [textRecord(text)]);

    final fertig = Completer<NfcWriteResult>();
    try {
      sessionsStarted++;
      await NfcManager.instance.startSession(
        pollingOptions: NfcPollingOption.values.toSet(),
        onDiscovered: (tag) async {
          if (fertig.isCompleted) return;
          fertig.complete(await _schreiben(tag, text, nachricht));
        },
      );
    } catch (_) {
      return NfcWriteResult.nichtMoeglich;
    }

    try {
      return await fertig.future
          .timeout(timeout, onTimeout: () => NfcWriteResult.keinChip);
    } finally {
      try {
        await NfcManager.instance.stopSession();
      } catch (_) {
        // Eine Sitzung, die sich nicht schließen lässt, ist schon zu.
      }
    }
  }

  /// Den angelegten Chip beschreiben.
  ///
  /// Die Reihenfolge der Prüfungen ist die Antwort: schreibgeschützt vor
  /// zu klein vor gescheitert. Ein nur lesbarer Chip ist nicht „zu klein",
  /// auch wenn er zufällig auch zu klein wäre.
  static Future<NfcWriteResult> _schreiben(
      NfcTag tag, String text, NdefMessage nachricht) async {
    final ndef = NdefAndroid.from(tag);
    if (ndef != null) {
      if (!ndef.isWritable) return NfcWriteResult.nichtMoeglich;
      // Dieselbe Rechnung, die [fitsIn] prüfbar macht – und nicht eine
      // zweite daneben: Sonst wird die geprüfte Regel nie benutzt.
      if (!fitsIn(text, ndef.maxSize)) return NfcWriteResult.zuKlein;
      try {
        await ndef.writeNdefMessage(nachricht);
        return NfcWriteResult.geschrieben;
      } catch (_) {
        return NfcWriteResult.nichtMoeglich;
      }
    }

    // Ein fabrikneuer Chip hat noch kein NDEF. Android kann ihn beim
    // ersten Schreiben formatieren – danach ist er ein ganz normaler
    // NDEF-Chip.
    final roh = NdefFormatableAndroid.from(tag);
    if (roh != null) {
      try {
        await roh.format(nachricht);
        return NfcWriteResult.geschrieben;
      } catch (_) {
        return NfcWriteResult.nichtMoeglich;
      }
    }

    return NfcWriteResult.nichtMoeglich;
  }

  /// Ein NDEF-Text-Datensatz mit [text], Sprachkennung „de", UTF-8.
  ///
  /// Das Gegenstück zu [ndefText]: Was hier hineingeht, kommt dort wieder
  /// heraus. Reines Dart, und darum ohne Chip prüfbar.
  @visibleForTesting
  static NdefRecord textRecord(String text) => NdefRecord(
        typeNameFormat: TypeNameFormat.wellKnown,
        type: Uint8List.fromList(const [0x54]), // 'T'
        identifier: Uint8List(0),
        payload: Uint8List.fromList(_textNutzlast(text)),
      );

  /// Die Nutzlast eines Text-Datensatzes: Kopfbyte mit der Länge der
  /// Sprachkennung, dann die Kennung, dann der Text als UTF-8.
  static List<int> _textNutzlast(String text) {
    const sprache = 'de';
    return [
      sprache.length, // höchstes Bit aus: UTF-8
      ...utf8.encode(sprache),
      ...utf8.encode(text),
    ];
  }

  /// Wie viele Bytes der Text auf dem Chip braucht, Rahmen inbegriffen.
  ///
  /// Zur Nutzlast kommt der Rahmen des Datensatzes: ein Byte Kennzeichen,
  /// ein Byte Typlänge, die Länge der Nutzlast (ein Byte unter 256, sonst
  /// vier) und das Typbyte `T`. Darum 4 oder 7 Bytes.
  ///
  /// Das ist eine Rechnung, keine Auskunft des Chips: Weicht sie um ein
  /// Byte ab, scheitert das Schreiben selbst – und das kommt dann als
  /// [NfcWriteResult.nichtMoeglich] zurück, nicht als stille Lüge.
  @visibleForTesting
  static int byteLength(String text) {
    final nutz = _textNutzlast(text).length;
    return (nutz < 256 ? 4 : 7) + nutz;
  }

  /// Passt der Text in einen Chip mit [platzBytes] Platz?
  ///
  /// `null` heißt „der Chip hat es nicht gesagt" – dann wird nicht
  /// geraten, sondern beim Schreiben versucht.
  @visibleForTesting
  static bool fitsIn(String text, int? platzBytes) =>
      platzBytes == null || byteLength(text) <= platzBytes;

  /// Das Lesen abbrechen, weil der Bildschirm verlassen wird.
  static Future<void> cancel() async {
    if (!verfuegbar) return;
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {
      // Es lief keine Sitzung. Kein Fehler.
    }
  }

  /// Aus dem angelegten Chip machen, was anzeigbar ist.
  ///
  /// Gelesen wird aus dem Datensatz, den Android beim Erkennen schon
  /// mitbringt (`cachedNdefMessage`), nicht mit einem zweiten Aufruf
  /// zum Chip. Grund: Dieser Rückruf darf nicht warten – wer darin
  /// nachlädt, hält die Sitzung auf und riskiert, dass der Chip
  /// zwischendurch weggezogen wird.
  static NfcChipReading? _lesen(NfcTag tag) {
    final chip = NfcTagAndroid.from(tag);
    if (chip == null) return null;
    final ndef = NdefAndroid.from(tag);
    final datensatz = ndef?.cachedNdefMessage?.records;
    String? text;
    for (final r in datensatz ?? const <NdefRecord>[]) {
      text = ndefText(r);
      if (text != null) break;
    }
    return NfcChipReading(
      id: hex(chip.id),
      techniken: chip.techList,
      text: text,
      platzBytes: ndef?.maxSize,
      beschreibbar: ndef?.isWritable,
    );
  }

  /// Bytes als Hex-Paare, wie eine Chip-Nummer üblicherweise steht.
  @visibleForTesting
  static String hex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
          .join(':');

  /// Den Text aus einem NDEF-Datensatz holen, oder `null`.
  ///
  /// Zwei Fälle, die zählen:
  ///
  /// * **Text** (`wellKnown`, Typ `T`): Das erste Byte sagt in seinen
  ///   unteren sechs Bits, wie lang die Sprachkennung ist („de", „en"),
  ///   und in seinem höchsten Bit, ob der Rest UTF-16 statt UTF-8 ist.
  ///   Erst danach kommt der Text. Wer das erste Byte mitliest, bekommt
  ///   ein Steuerzeichen und ein „de" vor den Inhalt.
  /// * **Alles andere**: als UTF-8 versuchen. Geht es nicht auf, ist es
  ///   kein Text – dann `null` statt Kauderwelsch.
  ///
  /// Reines Dart, ohne Gerät prüfbar.
  @visibleForTesting
  static String? ndefText(NdefRecord r) {
    final nutz = r.payload;
    if (nutz.isEmpty) return null;

    final istText = r.typeNameFormat == TypeNameFormat.wellKnown &&
        r.type.length == 1 &&
        r.type.first == 0x54; // 'T'
    if (istText) {
      final kopf = nutz.first;
      final sprachLaenge = kopf & 0x3F;
      if (1 + sprachLaenge > nutz.length) return null;
      final inhalt = nutz.sublist(1 + sprachLaenge);
      if (inhalt.isEmpty) return null;

      // Höchstes Bit gesetzt heißt UTF-16. Ohne diesen Zweig wäre
      // jeder zweite Buchstabe ein Nullzeichen.
      //
      // Die Byte-Reihenfolge steht **nicht** im Kopfbyte, sondern –
      // wenn überhaupt – als BOM vor dem Text. Fehlt er, gilt die
      // große Reihenfolge: So kommt es über Funk. Android schreibt
      // selbst nur UTF-8; dieser Zweig ist für Chips von woanders.
      if (kopf & 0x80 != 0) {
        var rest = inhalt;
        var gross = true;
        if (rest.length >= 2 && rest[0] == 0xFF && rest[1] == 0xFE) {
          gross = false;
          rest = rest.sublist(2);
        } else if (rest.length >= 2 && rest[0] == 0xFE && rest[1] == 0xFF) {
          rest = rest.sublist(2);
        }
        final einheiten = <int>[];
        for (var i = 0; i + 1 < rest.length; i += 2) {
          einheiten.add(
            gross ? (rest[i] << 8) | rest[i + 1] : rest[i] | (rest[i + 1] << 8),
          );
        }
        return einheiten.isEmpty ? null : String.fromCharCodes(einheiten);
      }
      return _utf8(inhalt);
    }

    return _utf8(nutz);
  }

  static String? _utf8(List<int> bytes) {
    try {
      final s = utf8.decode(bytes);
      return s.trim().isEmpty ? null : s;
    } catch (_) {
      return null;
    }
  }
}
