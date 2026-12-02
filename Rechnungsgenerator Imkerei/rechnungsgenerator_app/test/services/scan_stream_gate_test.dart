import 'package:beebrain/services/code_scan_service.dart';
import 'package:beebrain/services/scan_stream_gate.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Takt des Suchers und die Regel über mehrere Codes.
///
/// Beides ist reines Dart und darum hier wirklich geprüft — nicht
/// „sieht richtig aus". Die Kamera kommt in diesen Tests nicht vor.
void main() {
  final t0 = DateTime(2026, 7, 14, 10);

  group('Eins zur Zeit', () {
    test('Am Anfang darf gelesen werden', () {
      expect(ScanStreamGate().darfLesen(t0), isTrue);
    });

    test('Während einer Lesung kommt kein zweites Bild durch', () {
      final tor = ScanStreamGate();
      tor.begonnen(t0);

      // Auch viel später nicht: Es hängt nicht an der Zeit, sondern
      // daran, dass ML Kit noch rechnet.
      expect(tor.darfLesen(t0.add(const Duration(seconds: 5))), isFalse);
      expect(tor.laeuft, isTrue);
    });

    test('Nach beendet() ist wieder frei — wenn der Abstand reicht', () {
      final tor = ScanStreamGate(minAbstand: const Duration(milliseconds: 200));
      tor.begonnen(t0);
      tor.beendet();

      expect(tor.laeuft, isFalse);
      expect(tor.darfLesen(t0.add(const Duration(milliseconds: 200))), isTrue);
    });
  });

  group('Der Abstand', () {
    test('Zu früh heißt nein, auch wenn nichts läuft', () {
      final tor = ScanStreamGate(minAbstand: const Duration(milliseconds: 200));
      tor.begonnen(t0);
      tor.beendet();

      expect(tor.darfLesen(t0.add(const Duration(milliseconds: 199))), isFalse);
      expect(tor.darfLesen(t0.add(const Duration(milliseconds: 200))), isTrue);
    });

    test('Gemessen wird ab dem Beginn, nicht ab dem Ende', () {
      // Eine Lesung, die 150 ms dauert, soll den Takt nicht verschieben:
      // Das nächste Bild darf 200 ms nach dem **Beginn** kommen.
      final tor = ScanStreamGate(minAbstand: const Duration(milliseconds: 200));
      tor.begonnen(t0);
      tor.beendet(); // „150 ms später" — beendet() kennt keine Zeit

      expect(tor.darfLesen(t0.add(const Duration(milliseconds: 200))), isTrue,
          reason: 'Sonst wäre der Takt so langsam wie das langsamste Bild.');
    });
  });

  group('Nach einem Treffer ist Schluss', () {
    test('aus() lässt nichts mehr durch, auch nicht nach Ablauf', () {
      final tor = ScanStreamGate(minAbstand: const Duration(milliseconds: 200));
      tor.aus();

      expect(tor.istAus, isTrue);
      expect(tor.darfLesen(t0), isFalse);
      expect(tor.darfLesen(t0.add(const Duration(hours: 1))), isFalse,
          reason: 'Ein Nachzügler aus dem Strom würde ein zweites Blatt '
              'aufmachen.');
    });

    test('aus() wirkt auch mitten in einer Lesung', () {
      final tor = ScanStreamGate();
      tor.begonnen(t0);
      tor.aus();

      expect(tor.laeuft, isFalse);
      expect(tor.darfLesen(t0.add(const Duration(seconds: 1))), isFalse);
    });

    test('beendet() macht das Tor nicht wieder auf', () {
      final tor = ScanStreamGate();
      tor.aus();
      tor.beendet();

      expect(tor.darfLesen(t0.add(const Duration(seconds: 1))), isFalse);
    });
  });

  group('Mehrere Codes im Bild', () {
    test('Keiner: weitersuchen, ohne Meldung', () {
      final e = ScanStreamDecision.from(const CodeScanReading.empty());
      expect(e.step, ScanStreamStep.weiterSuchen);
      expect(e.value, isNull);
    });

    test('Genau einer: den nehmen', () {
      final e = ScanStreamDecision.from(
          const CodeScanReading(codes: ['SO-26-042']));
      expect(e.step, ScanStreamStep.nehmen);
      expect(e.value, 'SO-26-042');
    });

    test('Zwei: keiner wird genommen', () {
      final e = ScanStreamDecision.from(
          const CodeScanReading(codes: ['SO-26-042', 'SO-26-043']));

      expect(e.step, ScanStreamStep.mehrereImBild);
      expect(e.value, isNull,
          reason: 'Den ersten zu nehmen wäre geraten — und der falsche '
              'Eimer bucht still auf das falsche Glas.');
    });

    test('Drei im Regal: genauso', () {
      final e = ScanStreamDecision.from(const CodeScanReading(
          codes: ['SO-26-042', 'SO-26-043', 'hive-ab12cd34']));
      expect(e.step, ScanStreamStep.mehrereImBild);
    });

    test('Ein Fehlschlag der Erkennung wird im Strom nicht gemeldet', () {
      // Er käme fünfmal je Sekunde. Beim Foto wird er gemeldet — dort ist
      // es eine einzelne Lesung, auf die der Imker gewartet hat.
      final e = ScanStreamDecision.from(
          const CodeScanReading.failed('PlatformException(error, …)'));
      expect(e.step, ScanStreamStep.weiterSuchen);
    });
  });
}
