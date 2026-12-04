import 'package:beebrain/models/models.dart';
import 'package:beebrain/widgets/role_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Rollenwahl aus einem Stück.
///
/// Sie steht an drei Stellen und wird an allen aus dieser einen Datei bedient.
/// Fehlt dort eine Rolle, fehlt sie überall – darum prüft der Test, dass jede
/// Rolle aus [ScanRoles.all] im Dialog steht, dazu der gewöhnliche Ort.
void main() {
  testWidgets('G: die Rollenwahl zeigt jede Rolle, dazu den gewöhnlichen Ort',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Ein winziges Gerüst: ein Knopf, der die Rollenwahl öffnet.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => askForRole(context, titel: 'Test'),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('Öffnen'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Test'), findsOneWidget,
        reason: 'die Rollenwahl ist offen');
    for (final rolle in ScanRoles.all) {
      expect(find.text(ScanRoles.label(rolle)), findsOneWidget,
          reason: 'die Rolle „${ScanRoles.label(rolle)}" fehlt in der Wahl');
    }
    expect(find.text(ScanRoles.label(null)), findsOneWidget,
        reason: 'der gewöhnliche Ort gehört zur Wahl');

    // Gewöhnlicher Ort, jede Rolle und Abbrechen – und sonst nichts.
    expect(find.byType(SimpleDialogOption),
        findsNWidgets(ScanRoles.all.length + 2),
        reason: 'keine Rolle fehlt und keine kommt dazu');
    expect(tester.takeException(), isNull);
  });
}
