import 'dart:convert';
import 'dart:typed_data';

import 'package:beebrain/services/nfc_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_manager/ndef_record.dart';

/// Was am NFC-Lesen ohne Chip prüfbar ist.
///
/// Zwei Dinge sind das, und beide zählen:
///
/// 1. **Der Inhalt eines Datensatzes.** Ein NDEF-Text-Datensatz trägt vor
///    dem Text ein Steuerbyte und eine Sprachkennung. Wer die mitliest,
///    zeigt dem Imker `\x02dePlatz 3` statt `Platz 3`. Das ist reines
///    Dart und hier festgenagelt.
/// 2. **Der Schutz vor dem fehlenden Gerät.** `NfcManager.instance`
///    wirft auf jeder Plattform außer Android und iOS einen
///    `UnsupportedError` – im Test also sofort. Dass die App das abfängt
///    statt mitzugehen, ist der Unterschied zwischen „kein NFC" und
///    einem Absturz.
///
/// Ohne Gerät **nicht** prüfbar: ob ein echter Chip antwortet, ob
/// `checkAvailability` die Wahrheit sagt und ob das Funkteil die
/// Sitzung wieder freigibt.
void main() {
  /// Ein Text-Datensatz, wie Android ihn schreibt: Kopfbyte mit der
  /// Länge der Sprachkennung, dann die Kennung, dann UTF-8.
  NdefRecord text(String inhalt, {String sprache = 'de'}) => NdefRecord(
    typeNameFormat: TypeNameFormat.wellKnown,
    type: Uint8List.fromList(utf8.encode('T')),
    identifier: Uint8List(0),
    payload: Uint8List.fromList([
      sprache.length,
      ...utf8.encode(sprache),
      ...utf8.encode(inhalt),
    ]),
  );

  group('Was auf dem Chip steht', () {
    test('ein Text-Datensatz kommt ohne Kopf und ohne Sprache heraus', () {
      expect(NfcService.ndefText(text('beebrain:platz/7')), 'beebrain:platz/7');
    });

    test('eine längere Sprachkennung verschiebt den Text mit', () {
      expect(NfcService.ndefText(text('Wärmeschrank', sprache: 'de-DE')),
          'Wärmeschrank');
    });

    test('Umlaute bleiben Umlaute', () {
      expect(NfcService.ndefText(text('Gläser füllen')), 'Gläser füllen');
    });

    test('UTF-16 wird nicht als UTF-8 verlesen', () {
      // Kopfbyte 0x80 | 2: UTF-16, Sprachkennung „de". Große
      // Byte-Reihenfolge, ohne BOM – so kommt es über Funk.
      final bytes = <int>[0x80 | 2, ...utf8.encode('de')];
      for (final einheit in 'Platz 3'.codeUnits) {
        bytes.add((einheit >> 8) & 0xFF);
        bytes.add(einheit & 0xFF);
      }
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.wellKnown,
        type: Uint8List.fromList(utf8.encode('T')),
        identifier: Uint8List(0),
        payload: Uint8List.fromList(bytes),
      );
      expect(NfcService.ndefText(r), 'Platz 3');
    });

    test('ein BOM dreht die Byte-Reihenfolge', () {
      final bytes = <int>[0x80 | 2, ...utf8.encode('de'), 0xFF, 0xFE];
      for (final einheit in 'Platz 3'.codeUnits) {
        bytes.add(einheit & 0xFF);
        bytes.add((einheit >> 8) & 0xFF);
      }
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.wellKnown,
        type: Uint8List.fromList(utf8.encode('T')),
        identifier: Uint8List(0),
        payload: Uint8List.fromList(bytes),
      );
      expect(NfcService.ndefText(r), 'Platz 3');
    });

    test('ein Datensatz ohne Text gibt nichts zurück, nicht leeren Text', () {
      // Nur Kopf und Sprache, kein Inhalt: ein leerer Chip ist kein
      // Chip mit leerem Text – der Unterschied steht am Bildschirm.
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.wellKnown,
        type: Uint8List.fromList(utf8.encode('T')),
        identifier: Uint8List(0),
        payload: Uint8List.fromList([2, ...utf8.encode('de')]),
      );
      expect(NfcService.ndefText(r), isNull);
    });

    test('eine gelogene Sprachlänge stürzt nicht ab', () {
      // Kopfbyte behauptet 40 Bytes Sprachkennung, der Datensatz hat
      // 5. Ein `sublist` darauf würde werfen.
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.wellKnown,
        type: Uint8List.fromList(utf8.encode('T')),
        identifier: Uint8List(0),
        payload: Uint8List.fromList([40, ...utf8.encode('dePla')]),
      );
      expect(NfcService.ndefText(r), isNull);
    });

    test('ein leerer Datensatz gibt nichts zurück', () {
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.empty,
        type: Uint8List(0),
        identifier: Uint8List(0),
        payload: Uint8List(0),
      );
      expect(NfcService.ndefText(r), isNull);
    });

    test('ein fremder Datensatz wird als UTF-8 versucht', () {
      // Kein Text-Datensatz, aber lesbar: dann zeigen, was draufsteht.
      // Ein Kopfbyte abzuschneiden wäre hier falsch – es gibt keines.
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.media,
        type: Uint8List.fromList(utf8.encode('text/plain')),
        identifier: Uint8List(0),
        payload: Uint8List.fromList(utf8.encode('beebrain:platz/7')),
      );
      expect(NfcService.ndefText(r), 'beebrain:platz/7');
    });

    test('Bytes, die kein Text sind, kommen nicht als Kauderwelsch', () {
      final r = NdefRecord(
        typeNameFormat: TypeNameFormat.unknown,
        type: Uint8List(0),
        identifier: Uint8List(0),
        payload: Uint8List.fromList([0xC3, 0x28, 0xFF, 0xFE]),
      );
      expect(NfcService.ndefText(r), isNull);
    });
  });

  group('Die Chip-Nummer', () {
    test('steht als Hex-Paare', () {
      expect(NfcService.hex([0x04, 0x1a, 0xbc, 0x00]), '04:1A:BC:00');
    });

    test('ein leerer Ausweis ist ein leerer Text', () {
      expect(NfcService.hex(const []), '');
    });
  });

  group('Welchen Wert ein Chip zum Nachschlagen beiträgt', () {
    test('den Inhalt, wenn einer draufsteht', () {
      // Ein beschriebener Chip trägt denselben Wert wie der gedruckte
      // Aufkleber – darum führen Chip und Etikett am selben Eimer zum
      // selben Ergebnis.
      expect(
          const NfcChipReading(
            id: '04:4B:42',
            techniken: ['android.nfc.tech.Ndef'],
            text: 'hive-ab12cd34',
          ).scanValue,
          'hive-ab12cd34');
    });

    test('sonst die Nummer', () {
      // Sein Chip: IsoDep und NfcA, kein NDEF, kein Inhalt. Die Nummer
      // steht fest drin und lässt sich nicht überschreiben – mit ihr geht
      // es trotzdem.
      expect(
          const NfcChipReading(
            id: '04:4B:42:FA:33:1F:90',
            techniken: ['android.nfc.tech.IsoDep', 'android.nfc.tech.NfcA'],
          ).scanValue,
          '04:4B:42:FA:33:1F:90');
    });

    test('ein Inhalt aus Leerzeichen ist keiner', () {
      expect(
          const NfcChipReading(
            id: '04:77',
            techniken: ['android.nfc.tech.Ndef'],
            text: '   ',
          ).scanValue,
          '04:77');
    });

    test('ohne Nummer und ohne Inhalt gibt es nichts nachzuschlagen', () {
      // Eine leere Zeichenkette zu lernen wäre eine Zuordnung ins Nichts.
      expect(const NfcChipReading(id: '', techniken: []).scanValue, isNull);
    });
  });

  group('Ohne Gerät', () {
    setUp(() => NfcService.sessionsStarted = 0);

    tearDown(() {
      NfcService.stateOverride = null;
      NfcService.readingOverride = null;
    });

    test('gibt es kein NFC, und kein UnsupportedError', () async {
      // Der Test läuft auf Linux. Griffe `state()` hier auf
      // `NfcManager.instance` durch, würde dieser Aufruf werfen.
      expect(NfcService.verfuegbar, isFalse);
      expect(await NfcService.state(), NfcState.fehlt);
    });

    test('liest readOnce nichts, statt zu warten oder zu werfen', () async {
      expect(await NfcService.readOnce(), isNull);
    });

    test('ist cancel ohne Wirkung und ohne Fehler', () async {
      await expectLater(NfcService.cancel(), completes);
    });

    test('nimmt die Naht eine Antwort an', () async {
      NfcService.stateOverride = NfcState.aus;
      expect(await NfcService.state(), NfcState.aus);
    });

    test('liest readOnce bei abgeschaltetem NFC nichts', () async {
      // „Aus" ist nicht „bereit": Es wird **keine** Sitzung aufgemacht,
      // für die niemand das Funkteil angeschaltet hat. Der Zähler ist
      // der eigentliche Punkt – dass nichts herauskommt, täte auch eine
      // gescheiterte Sitzung.
      NfcService.stateOverride = NfcState.aus;
      expect(await NfcService.readOnce(), isNull);
      expect(NfcService.sessionsStarted, 0);
    });

    test('liest readOnce auch ohne NFC ohne Sitzung', () async {
      NfcService.stateOverride = NfcState.fehlt;
      expect(await NfcService.readOnce(), isNull);
      expect(NfcService.sessionsStarted, 0);
    });

    test('macht die Naht für eine Lesung keine Sitzung auf', () async {
      // Die Test-Naht liefert eine Lesung, ohne das Funkteil
      // anzufassen. Täte sie es doch, wäre jeder Oberflächentest von
      // einem geworfenen UnsupportedError abhängig.
      NfcService.stateOverride = NfcState.bereit;
      NfcService.readingOverride = const NfcChipReading(
        id: '04:01',
        techniken: ['android.nfc.tech.Ndef'],
      );
      expect((await NfcService.readOnce())?.id, '04:01');
      expect(NfcService.sessionsStarted, 0);
    });
  });
}
