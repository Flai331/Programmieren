import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nfc_manager/ndef_record.dart';
import 'package:beebrain/services/nfc_service.dart';

/// Was sich am Beschreiben **ohne Chip** prüfen lässt.
///
/// Der Chip selbst entscheidet, ob er sich beschreiben lässt – das kann
/// hier nicht stehen und wird auch nicht behauptet. Prüfbar ist: Dass
/// ohne Gerät keine Sitzung aufgeht, dass der Datensatz wieder lesbar
/// ist, und dass die Platzrechnung stimmt.
void main() {
  setUp(() {
    NfcService.stateOverride = null;
    NfcService.writeOverride = null;
    NfcService.sessionsStarted = 0;
  });

  tearDown(() {
    NfcService.stateOverride = null;
    NfcService.writeOverride = null;
  });

  group('Ohne Gerät wird keine Sitzung aufgemacht', () {
    test('Kein NFC im Gerät: nichtMoeglich, und das Funkteil bleibt aus',
        () async {
      NfcService.stateOverride = NfcState.fehlt;

      final ergebnis = await NfcService.writeOnce('SO-26-042');

      expect(ergebnis, NfcWriteResult.nichtMoeglich);
      expect(NfcService.sessionsStarted, 0,
          reason: 'Ohne NFC darf gar keine Sitzung aufgehen.');
    });

    test('NFC ist aus: nichtMoeglich, und auch hier keine Sitzung', () async {
      NfcService.stateOverride = NfcState.aus;

      final ergebnis = await NfcService.writeOnce('SO-26-042');

      expect(ergebnis, NfcWriteResult.nichtMoeglich);
      expect(NfcService.sessionsStarted, 0);
    });

    test('Die Test-Naht antwortet, ohne irgendetwas anzufassen', () async {
      NfcService.writeOverride = NfcWriteResult.geschrieben;
      // Absichtlich ein Gerät ohne NFC: Die Naht muss **vor** der
      // Geräteprüfung greifen, sonst taugt sie für die Bildschirmtests
      // nicht.
      NfcService.stateOverride = NfcState.fehlt;

      expect(await NfcService.writeOnce('SO-26-042'),
          NfcWriteResult.geschrieben);
      expect(NfcService.sessionsStarted, 0);
    });
  });

  group('Was geschrieben wird, ist wieder lesbar', () {
    test('Ein schlichter Eimer-Code kommt unverändert zurück', () {
      final r = NfcService.textRecord('SO-26-042');
      expect(NfcService.ndefText(r), 'SO-26-042');
    });

    test('Umlaute überleben die Runde', () {
      final r = NfcService.textRecord('Keller Regal B3 – Frühjahrsblüte');
      expect(NfcService.ndefText(r), 'Keller Regal B3 – Frühjahrsblüte');
    });

    test('Es ist ein Text-Datensatz, wie ein Chip ihn erwartet', () {
      final r = NfcService.textRecord('hive-ab12cd34');

      expect(r.typeNameFormat, TypeNameFormat.wellKnown);
      expect(r.type, equals(utf8.encode('T')));
      expect(r.identifier, isEmpty);
      // Kopfbyte: zwei Zeichen Sprachkennung, höchstes Bit aus (UTF-8).
      expect(r.payload.first, 2);
      expect(utf8.decode(r.payload.sublist(1, 3)), 'de');
    });

    test('Ein leerer Text liest sich wie ein leerer Chip', () {
      final r = NfcService.textRecord('');

      expect(r.payload.length, 3, reason: 'Kopfbyte und „de", nichts weiter.');
      expect(NfcService.ndefText(r), isNull,
          reason: 'Nichts drauf ist nichts drauf, kein leerer Text.');
    });

    test('Und darum lässt writeOnce ihn gar nicht erst zu', () {
      // Ein beschriebener Chip ohne Inhalt ist schlimmer als ein
      // unbeschriebener: Er sieht beschrieben aus.
      expect(() => NfcService.writeOnce(''), throwsArgumentError);
      expect(() => NfcService.writeOnce('   '), throwsArgumentError);
      expect(NfcService.sessionsStarted, 0);
    });
  });

  group('Die Platzrechnung', () {
    test('Ein Eimer-Code braucht 16 Bytes', () {
      // 4 Rahmen + 1 Kopfbyte + 2 Sprachkennung + 9 Zeichen
      expect(NfcService.byteLength('SO-26-042'), 16);
    });

    test('Ein Umlaut kostet zwei Bytes, nicht eins', () {
      expect(NfcService.byteLength('ae'), NfcService.byteLength('a') + 1);
      expect(NfcService.byteLength('ä'), NfcService.byteLength('a') + 1);
    });

    test('Über 255 Bytes Nutzlast wächst der Rahmen von 4 auf 7', () {
      // Nutzlast = 1 + 2 + Zeichen. 252 Zeichen → 255, noch kurz.
      final kurz = 'x' * 252;
      final lang = 'x' * 253;

      expect(NfcService.byteLength(kurz), 4 + 255);
      expect(NfcService.byteLength(lang), 7 + 256);
    });

    test('Ein unbeschriebener Platz wird nicht geraten', () {
      expect(NfcService.fitsIn('x' * 10_000, null), isTrue,
          reason: 'Sagt der Chip nichts, wird versucht statt geraten.');
    });

    test('Genau passend passt, ein Byte mehr nicht', () {
      final wert = 'SO-26-042';
      final braucht = NfcService.byteLength(wert);

      expect(NfcService.fitsIn(wert, braucht), isTrue);
      expect(NfcService.fitsIn(wert, braucht - 1), isFalse);
    });

    test('Ein kleiner Chip nimmt einen Eimer-Code, aber keinen Aufsatz', () {
      // NTAG213: 144 Bytes. Ein Code passt, eine Beschreibung nicht.
      expect(NfcService.fitsIn('SO-26-042', 144), isTrue);
      expect(NfcService.fitsIn('x' * 200, 144), isFalse);
    });
  });
}
