import 'dart:convert';

import 'package:beebrain/screens/import_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Export des Rechnungsgenerators, so wie er in der Datei liegt.
String _vorlage() => jsonEncode({
      'beebrain_import': 1,
      'exported_at': '2026-08-23T10:00:00.000Z',
      'source': 'RECHNUNGSGENERATOR WebApp',
      'design': {
        'senderName': 'Imkerei Otte',
        'senderCity': '26123 Oldenburg',
      },
    });

/// Eine Vorlage von außen: Der Imker öffnet die Datei mit BeeBrain, und
/// [ImportScreen] bekommt den Text mit. Gezeigt wird dasselbe wie nach
/// „Datei aussuchen" — die Vorschau, und ohne Ja nichts übernommen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> bildschirmZeigen(WidgetTester tester, Widget seite) async {
    // Hoch genug, dass der Knopf sichtbar ist, ohne zu scrollen.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(home: seite));
    await tester.pump();
  }

  group('Vorlage von außen (Build 141)', () {
    testWidgets('eine angetippte Vorlage landet in der Vorschau, ohne '
        'übernommen zu werden', (tester) async {
      await bildschirmZeigen(tester, ImportScreen(startText: _vorlage()));

      expect(find.text('Absender: Imkerei Otte'), findsOneWidget,
          reason: 'die Vorschau aus ImportParser.describe');
      expect(find.text('Jetzt übernehmen'), findsOneWidget,
          reason: 'Übernommen wird erst nach dem Knopf des Imkers.');
      expect(find.byIcon(Icons.error_outline), findsNothing);
      expect(find.textContaining('übernommen'), findsNothing,
          reason: 'Noch nichts ist übernommen, also darf auch keine '
              'Meldung dazu dastehen.');
    });

    testWidgets('ein Unsinn-Text zeigt die Fehlermeldung des Parsers',
        (tester) async {
      await bildschirmZeigen(
          tester, const ImportScreen(startText: 'das ist kein json'));

      expect(
          find.text('Die Datei ist kein gültiges JSON. Stammt sie wirklich '
              'aus dem Export des Rechnungsgenerators?'),
          findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.textContaining('Absender:'), findsNothing);
      expect(find.text('Jetzt übernehmen'), findsNothing);
    });

    testWidgets('ohne startText stehen weder Vorschau noch Fehler da',
        (tester) async {
      await bildschirmZeigen(tester, const ImportScreen());

      expect(find.textContaining('Absender:'), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsNothing);
      expect(find.text('Jetzt übernehmen'), findsNothing);
    });
  });
}
