import 'package:beebrain/widgets/photo_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Bild groß ansehen.
///
/// Im Fehlerbericht und bei den Dateien stehen Bilder nur als Vorschau. Was
/// darauf zu sehen sein soll – ein verrutschter Knopf, ein unleserlicher
/// Aufkleber –, erkennt man auf dem Daumennagel nicht. Antippen macht es
/// groß, Wischen geht zum nächsten.
///
/// **Bilder werden hier nicht wirklich geladen:** `flutter_test` dekodiert
/// keine Dateien von der Platte. Darum greift in jedem dieser Tests der
/// `errorBuilder` – was den Fall „das Bild ist weg" gleich mitprüft, und
/// Kopfzeile, Wischen und Schließen hängen nicht am Bild.
void main() {
  /// Baut den Betrachter auf – mit echter Uhr.
  ///
  /// `Image.file` geht an die Platte. Was in einem Widget-Test bei
  /// gestellter Uhr dorthin geschickt wird, kommt nie zurück: Der Test
  /// liefe in den Timeout, und der `errorBuilder` käme nie dran.
  Future<void> aufbauen(
    WidgetTester tester,
    List<String> pfade, {
    int startIndex = 0,
    String? titel,
  }) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: PhotoViewer(paths: pfade, startIndex: startIndex, title: titel),
        ),
      );
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump();
  }

  group('Was oben steht', () {
    testWidgets('bei einem einzelnen Bild schlicht „Bild"', (tester) async {
      await aufbauen(tester, const ['/weg/a.jpg']);

      expect(find.text('Bild'), findsOneWidget);
    });

    testWidgets('bei mehreren die Zählung, damit man weiß, ob noch eins '
        'kommt', (tester) async {
      await aufbauen(tester, const [
        '/weg/a.jpg',
        '/weg/b.jpg',
        '/weg/c.jpg',
      ], startIndex: 1);

      expect(find.text('Bild 2 von 3'), findsOneWidget);
    });

    testWidgets('mit eigenem Titel steht der da, nicht die Zählung', (
      tester,
    ) async {
      await aufbauen(tester, const ['/weg/a.jpg'], titel: 'Lieferschein.jpg');

      expect(find.text('Lieferschein.jpg'), findsOneWidget);
      expect(find.text('Bild'), findsNothing);
    });

    testWidgets('ein Index außerhalb der Liste fängt vorn an', (tester) async {
      // Ein Fehler im Aufrufer soll nicht den Bildschirm zerreißen.
      await aufbauen(tester, const ['/weg/a.jpg', '/weg/b.jpg'], startIndex: 7);

      expect(find.text('Bild 1 von 2'), findsOneWidget);
    });
  });

  group('Blättern', () {
    testWidgets('Wischen geht zum nächsten Bild', (tester) async {
      await aufbauen(tester, const ['/weg/a.jpg', '/weg/b.jpg', '/weg/c.jpg']);

      expect(find.text('Bild 1 von 3'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(find.text('Bild 2 von 3'), findsOneWidget);
    });

    testWidgets('beim letzten Bild geht es nicht weiter', (tester) async {
      await aufbauen(tester, const ['/weg/a.jpg', '/weg/b.jpg'], startIndex: 1);
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(find.text('Bild 2 von 2'), findsOneWidget);
    });
  });

  group('Ein Bild, das nicht mehr da ist', () {
    testWidgets('sagt es, statt schwarz zu bleiben', (tester) async {
      // Angetippt hat es der Imker mit Absicht. Ein leerer schwarzer
      // Bildschirm sähe aus, als hinge die App.
      await aufbauen(tester, const ['/gibt/es/nicht.jpg']);

      expect(
        find.text('Dieses Bild lässt sich nicht mehr lesen.'),
        findsOneWidget,
      );
    });
  });

  group('showPhotos', () {
    /// Ein Knopf, der den Betrachter aufmacht – so wie es die Fehlerliste
    /// und die Dateien tun.
    Future<void> mitKnopf(
      WidgetTester tester,
      List<String> pfade, {
      int startIndex = 0,
      String? titel,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showPhotos(
                  context,
                  pfade,
                  startIndex: startIndex,
                  title: titel,
                ),
                child: const Text('ansehen'),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('ansehen'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();
    }

    testWidgets('macht den Betrachter beim angetippten Bild auf', (
      tester,
    ) async {
      await mitKnopf(tester, const [
        '/weg/a.jpg',
        '/weg/b.jpg',
        '/weg/c.jpg',
      ], startIndex: 2);

      expect(find.byType(PhotoViewer), findsOneWidget);
      expect(find.text('Bild 3 von 3'), findsOneWidget);
    });

    testWidgets('ohne Bild macht er gar nichts auf', (tester) async {
      // Ein leerer schwarzer Bildschirm wäre schlimmer als nichts.
      await mitKnopf(tester, const []);

      expect(find.byType(PhotoViewer), findsNothing);
      expect(find.text('ansehen'), findsOneWidget);
    });

    testWidgets('der Schließen-Knopf bringt zurück', (tester) async {
      await mitKnopf(tester, const ['/weg/a.jpg']);
      expect(find.byType(PhotoViewer), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.byType(PhotoViewer), findsNothing);
      expect(find.text('ansehen'), findsOneWidget);
    });
  });

  group('Zoomen', () {
    testWidgets('jedes Bild sitzt in einem Rahmen, der sich zoomen lässt', (
      tester,
    ) async {
      await aufbauen(tester, const ['/weg/a.jpg']);

      final rahmen = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(rahmen.maxScale, greaterThan(1));
    });
  });

  group('Welches Bild auf welcher Seite steht', () {
    testWidgets('jede Seite nimmt ihren eigenen Pfad', (tester) async {
      // Ein Betrachter, der auf jeder Seite dasselbe Bild zeigt, wäre nicht
      // zu bemerken, solange man nur die Zählung oben ansieht.
      await aufbauen(tester, const ['/weg/a.jpg', '/weg/b.jpg']);

      String pfad() =>
          ((tester.widget<Image>(find.byType(Image)).image) as FileImage)
              .file
              .path;
      expect(pfad(), '/weg/a.jpg');

      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(pfad(), '/weg/b.jpg');
      expect(find.text('Bild 2 von 2'), findsOneWidget);
    });

    testWidgets('mit startIndex steht das gemeinte Bild auch da', (
      tester,
    ) async {
      // Zählen und Zeigen sind zweierlei: Stünde oben „Bild 2 von 2“ und
      // läge darunter trotzdem das erste, wäre das nur am Bild selbst zu
      // bemerken — und genau dafür tippt man es an.
      await aufbauen(tester, const ['/weg/a.jpg', '/weg/b.jpg'], startIndex: 1);

      expect(
        ((tester.widget<Image>(find.byType(Image)).image) as FileImage)
            .file
            .path,
        '/weg/b.jpg',
      );
      expect(find.text('Bild 2 von 2'), findsOneWidget);
    });
  });
}
