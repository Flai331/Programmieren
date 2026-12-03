import 'dart:convert';
import 'dart:io';

import 'package:beebrain/screens/import_screen.dart';
import 'package:beebrain/services/file_picking.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Der Export des Rechnungsgenerators, so wie er in der Datei liegt.
String _export() => jsonEncode({
      'beebrain_import': 1,
      'exported_at': '2026-08-23T10:00:00.000Z',
      'source': 'RECHNUNGSGENERATOR WebApp',
      'design': {
        'senderName': 'Imkerei Otte',
        'senderCity': '26123 Oldenburg',
      },
    });

/// „Datei aussuchen" führt zu derselben Vorschau wie die Zwischenablage.
///
/// Den Dateiwähler gibt es im Test nicht; ein gefälschter Kanal antwortet
/// an seiner Stelle. Die Datei selbst liegt wirklich im Temp-Ordner und
/// wird auch wirklich gelesen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory tempOrdner;

  setUp(() async {
    tempOrdner = await Directory.systemTemp.createTemp('beebrain_import');
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(FilePicking.channel, null);
    if (await tempOrdner.exists()) {
      await tempOrdner.delete(recursive: true);
    }
  });

  Future<void> bildschirmZeigen(WidgetTester tester) async {
    // Hoch genug, dass der Knopf sichtbar ist, ohne zu scrollen.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: ImportScreen()));
    await tester.pump();
  }

  /// Echte Datei-Arbeit kommt in der gestellten Zeit eines Widget-Tests
  /// nicht zum Ende, darum läuft sie in [WidgetTester.runAsync] und der
  /// Test wartet auf das Ergebnis, statt zu hängen.
  Future<void> warteBis(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
  }

  testWidgets('eine ausgesuchte Datei landet in der Vorschau', (tester) async {
    final datei = await tester.runAsync(() async {
      final f = File(p.join(tempOrdner.path, 'export.json'));
      await f.writeAsString(_export());
      return f;
    });
    messenger.setMockMethodCallHandler(FilePicking.channel, (aufruf) async {
      expect(aufruf.method, 'pick');
      return [
        {
          'path': datei!.path,
          'name': 'export.json',
          'mime': 'application/json',
          'size': 1,
        }
      ];
    });

    await bildschirmZeigen(tester);
    await tester.tap(find.text('Datei aussuchen'));
    await warteBis(tester, find.text('Absender: Imkerei Otte'));

    expect(find.text('Absender: Imkerei Otte'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('Abbrechen zeigt weder Vorschau noch Fehler', (tester) async {
    messenger.setMockMethodCallHandler(
        FilePicking.channel, (_) async => <Object?>[]);

    await bildschirmZeigen(tester);
    await tester.tap(find.text('Datei aussuchen'));
    // Es gibt nichts, worauf man warten könnte. Ein paar Runden reichen,
    // damit der Kanal beantwortet ist.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump();
    }

    expect(find.textContaining('Absender:'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('ohne Dateiwähler steht der Satz des Dienstes auf dem Bildschirm',
      (tester) async {
    messenger.setMockMethodCallHandler(FilePicking.channel, (_) async {
      throw PlatformException(
          code: 'kein_waehler', message: 'nichts installiert');
    });

    await bildschirmZeigen(tester);
    await tester.tap(find.text('Datei aussuchen'));
    await warteBis(tester, find.byIcon(Icons.error_outline));

    expect(
      find.text('Auf diesem Gerät bietet keine App Dateien zum Auswählen an. '
          'Ein Dateimanager aus dem Play Store bringt den Wähler mit.'),
      findsOneWidget,
    );
  });
}
