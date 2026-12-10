import 'package:beebrain/screens/stl_maker_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Große Systemschrift auf einem echten Bildschirm.
///
/// Warum das hier steht: Ein `Text` ohne `Expanded` in einer `Row` sieht im
/// Code harmlos aus und läuft bei großer Schrift rechts aus dem Bild. Flutter
/// meldet das als Fehler, aber nur, wenn jemand den Bildschirm wirklich
/// zeichnet — darum wird er hier gezeichnet.
///
/// Genommen ist die Schild-Seite, weil sie ohne Datenbank baut. Was sie
/// zeigt, gilt für dasselbe Muster überall: eine Überschrift neben einem
/// Symbol, beides in einer Reihe.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Öffnet die Seite auf einem Handy-Schirm bei der gegebenen Schriftgröße.
  Future<void> oeffneBei(WidgetTester tester, double faktor) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(faktor)),
        child: const StlMakerScreen(),
      ),
    ));
    await tester.pump();
  }

  testWidgets('die Schild-Seite läuft bei dreifacher Schrift nicht aus dem Bild',
      (tester) async {
    // Dreifach, nicht doppelt: Bei doppelter Schrift passt „Bevor du druckst"
    // noch knapp in die Zeile. Erst darüber zeigt sich, ob die Überschrift
    // umbrechen darf — und das ist die Einstellung, die jemand mit schlechten
    // Augen wirklich wählt.
    await oeffneBei(tester, 3.0);
    expect(tester.takeException(), isNull,
        reason: 'ein Text in einer Reihe ohne Expanded läuft hier über, und '
            'Flutter wirft dafür einen Fehler');
  });

  testWidgets('und bei gewöhnlicher Schrift auch nicht', (tester) async {
    await oeffneBei(tester, 1.0);
    expect(tester.takeException(), isNull);
  });
}
