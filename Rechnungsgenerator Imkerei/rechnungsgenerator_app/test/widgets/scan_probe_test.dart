import 'package:beebrain/screens/scan_probe_screen.dart';
import 'package:beebrain/services/code_scan_service.dart';
import 'package:beebrain/services/nfc_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Probe-Bildschirm, der beweisen soll, dass die Teile da sind.
///
/// Diese Tests beweisen das **nicht** – das kann nur das Gerät. Sie
/// halten fest, was ohne Gerät festzuhalten ist: dass der Bildschirm
/// ohne Kamera und ohne NFC aufgeht, dass er die Antwort zeigt statt sie
/// zu verschweigen, und dass ein fehlendes Paket als Satz erscheint und
/// nicht als Absturz. Genau dafür ist der Bildschirm da: Wer ihn öffnet
/// und nichts sieht, weiß nichts.
void main() {
  /// Warten, bis etwas aufgetaucht ist.
  ///
  /// `pumpAndSettle` taugt hier **nicht**: Solange gelesen wird, dreht
  /// sich ein `CircularProgressIndicator`, und eine laufende Animation
  /// kommt nie zur Ruhe. Derselbe Helfer steht in den
  /// Bestell-Tests – dieselbe Begründung.
  Future<void> wartenBis(WidgetTester tester, bool Function() fertig,
      String warum) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (fertig()) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: $warum');
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
          {String? warum}) =>
      wartenBis(tester, () => finder.evaluate().isNotEmpty,
          warum ?? finder.toString());

  /// Das Fenster ist größer als ein Handy, weil die Prüfschrift jedes
  /// Zeichen als Quadrat setzt. Wie die Karten auf dem Gerät wirklich
  /// umbrechen, sagt dieser Test deshalb nicht.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: ScanProbeScreen()));
    await tester.pump();
  }

  tearDown(() {
    NfcService.stateOverride = null;
    NfcService.readingOverride = null;
  });

  group('Was am Bildschirm steht', () {
    testWidgets('beide Knöpfe sind da', (tester) async {
      await oeffne(tester);
      expect(find.text('QR lesen'), findsOneWidget);
      expect(find.text('NFC lesen'), findsOneWidget);
    });

    testWidgets('vor dem Antippen steht kein Ergebnis da', (tester) async {
      // Ein Bildschirm, der schon etwas behauptet, bevor gemessen wurde,
      // wäre genau das Gegenteil einer Probe.
      await oeffne(tester);
      expect(find.textContaining('Nummer:'), findsNothing);
      expect(find.textContaining('kein QR-Code'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('NFC', () {
    testWidgets('ohne NFC steht das da, und es wird kein Chip gesucht',
        (tester) async {
      NfcService.stateOverride = NfcState.fehlt;
      await oeffne(tester);
      await tester.tap(find.text('NFC lesen'));
      await wartenAuf(tester, find.textContaining('kein NFC auf diesem Gerät'),
          warum: 'die Antwort „kein NFC"');

      // Kein Warten auf einen Chip, der nie kommt.
      expect(find.textContaining('Kein Chip angelegt'), findsNothing);
      expect(find.textContaining('Nummer:'), findsNothing);
      // Und der Knopf ist wieder zu haben.
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('abgeschaltetes NFC sagt, wer es anmachen muss',
        (tester) async {
      // Die App darf NFC nicht selbst einschalten. Dann muss sie
      // wenigstens sagen, wo der Schalter ist.
      NfcService.stateOverride = NfcState.aus;
      await oeffne(tester);
      await tester.tap(find.text('NFC lesen'));
      await wartenAuf(tester, find.textContaining('abgeschaltet'),
          warum: 'der Hinweis auf den Schalter');

      expect(find.textContaining('Android-Einstellungen'), findsOneWidget);
    });

    testWidgets('ein gelesener Chip steht mit allem da, was er sagte',
        (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.readingOverride = const NfcChipReading(
        id: '04:1A:BC:00',
        techniken: ['android.nfc.tech.Ndef', 'android.nfc.tech.NfcA'],
        text: 'beebrain:platz/7',
        platzBytes: 492,
        beschreibbar: true,
      );
      await oeffne(tester);
      await tester.tap(find.text('NFC lesen'));
      await wartenAuf(tester, find.textContaining('04:1A:BC:00'),
          warum: 'die Chip-Nummer');

      expect(find.textContaining('beebrain:platz/7'), findsOneWidget);
      expect(find.textContaining('492 Bytes'), findsOneWidget);
      expect(find.textContaining('beschreibbar'), findsOneWidget);
      expect(find.textContaining('android.nfc.tech.Ndef'), findsOneWidget);
    });

    testWidgets('ein leerer Chip ist kein Fehler', (tester) async {
      // Ein frischer Chip hat nichts drauf. „— leer —" ist die
      // Antwort, nicht „nicht gelesen".
      NfcService.stateOverride = NfcState.bereit;
      NfcService.readingOverride = const NfcChipReading(
        id: '04:00',
        techniken: ['android.nfc.tech.Ndef'],
        platzBytes: 137,
        beschreibbar: true,
      );
      await oeffne(tester);
      await tester.tap(find.text('NFC lesen'));
      await wartenAuf(tester, find.textContaining('— leer —'),
          warum: 'der leere Chip');

      expect(find.textContaining('137 Bytes'), findsOneWidget);
    });

    testWidgets('ein Chip ohne NDEF sagt das, statt null Bytes zu zeigen',
        (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.readingOverride = const NfcChipReading(
        id: '04:99',
        techniken: ['android.nfc.tech.NfcA'],
      );
      await oeffne(tester);
      await tester.tap(find.text('NFC lesen'));
      await wartenAuf(tester, find.textContaining('kein NDEF'),
          warum: 'der Chip ohne NDEF');

      expect(find.textContaining('beschreibbar'), findsNothing);
      expect(find.textContaining('nur lesbar'), findsNothing);
    });

    testWidgets('ein nur lesbarer Chip steht als solcher da', (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.readingOverride = const NfcChipReading(
        id: '04:77',
        techniken: ['android.nfc.tech.Ndef'],
        text: 'Werbung',
        platzBytes: 48,
        beschreibbar: false,
      );
      await oeffne(tester);
      await tester.tap(find.text('NFC lesen'));
      await wartenAuf(tester, find.textContaining('nur lesbar'),
          warum: 'der nur lesbare Chip');
    });
  });

  group('QR', () {
    testWidgets('ohne Kamera gibt es einen Satz, keinen Absturz',
        (tester) async {
      // Im Test gibt es kein image_picker-Plugin. Der Bildschirm muss
      // das aushalten – auf einem Handy ohne Kameraerlaubnis ist es
      // derselbe Fall. Entweder „Kamera nicht verfügbar" (das Plugin
      // wirft) oder „Abgebrochen" (es gibt nichts zurück); beides ist
      // eine Antwort, und beides lässt den Knopf wieder zu.
      await oeffne(tester);
      await tester.tap(find.text('QR lesen'));
      await wartenBis(
          tester,
          () =>
              find.textContaining('Kamera nicht verfügbar').evaluate().isNotEmpty ||
              find.textContaining('Abgebrochen').evaluate().isNotEmpty,
          'eine Antwort auf das fehlende Kamera-Plugin');

      expect(tester.takeException(), isNull);
      final knopf = tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('QR lesen'),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(knopf.onPressed, isNotNull);
    });

    testWidgets('der Dienst wirft nicht, wenn die Erkennung fehlt',
        (tester) async {
      // Ohne ML Kit gibt es keine Erkennung. Dass das als Fehlermeldung
      // ankommt und nicht als Ausnahme, ist der Grund, warum
      // `CodeScanReading` einen Grund mitführt.
      final dienst = CodeScanService();
      addTearDown(dienst.dispose);
      final lesung = await tester
          .runAsync(() => dienst.read('/gibt/es/nicht.jpg')) as CodeScanReading;
      expect(lesung.isEmpty, isTrue);
      expect(lesung.error, isNotNull);
    });
  });
}
