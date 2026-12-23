import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/utils/feedback_service.dart';

/// Wann der Fehlerbericht den Bildschirm aufnimmt — und dass er es nicht
/// vom eigenen Dialog tut.
///
/// Der Bericht verspricht den Bildschirminhalt. Bis Build 106 lud der
/// Melde-Dialog das Bild erst nach, wenn er schon stand: Auf dem Bild war
/// dann der Dialog über einem abgedunkelten Bildschirm zu sehen, nicht die
/// Seite, um die es ging. Diese Prüfungen halten die Reihenfolge fest.
void main() {
  /// Ein winziges, gültiges PNG — damit `Image.file` eine echte Datei
  /// bekommt und nicht an einem erfundenen Pfad scheitert.
  const einPixel =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
      'z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

  late Directory ordner;
  late String bild;

  // Die Datei entsteht in `setUp`, nicht im Test: Im Test läuft die Uhr
  // gestellt, und echtes Schreiben auf die Platte käme dort nie zurück.
  setUp(() async {
    FeedbackService.clearLogsForTests();
    ordner = await Directory.systemTemp.createTemp('beebrain-bild');
    final datei = File('${ordner.path}/seite.png');
    await datei.writeAsBytes(base64Decode(einPixel));
    bild = datei.path;
  });

  tearDown(() async {
    FeedbackService.captureForTests = null;
    FeedbackService.clearLogsForTests();
    await ordner.delete(recursive: true);
  });

  /// Eine Seite mit einem Knopf, der den Melde-Dialog aufmacht.
  Future<void> seite(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => FeedbackService.showReportDialog(context),
              child: const Text('Melden'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> melden(WidgetTester tester) async {
    await tester.tap(find.text('Melden'));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('das Bild entsteht, bevor der Dialog steht', (tester) async {
    bool? dialogStandSchon;
    FeedbackService.captureForTests = () async {
      dialogStandSchon = find.byType(AlertDialog).evaluate().isNotEmpty;
      return bild;
    };

    await seite(tester);
    await melden(tester);

    expect(
      dialogStandSchon,
      isFalse,
      reason: 'sonst steht auf dem Bild der Melde-Dialog, nicht die Seite',
    );
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('das aufgenommene Bild hängt gleich am Bericht',
      (tester) async {
    FeedbackService.captureForTests = () async => bild;

    await seite(tester);
    await melden(tester);

    expect(find.byType(Image), findsOneWidget);
    // Die Bilder standen bis Build 106 in einer waagerecht scrollenden
    // Liste. Die kann ihre Breite nicht nennen, der [AlertDialog] fragt
    // aber genau danach — und dann bricht das Rechnen ab, sobald überhaupt
    // ein Bild dasteht.
    expect(tester.takeException(), isNull);
  });

  testWidgets('ohne Bild steht kein leeres Bildfeld da', (tester) async {
    // Auf Web und Windows kommt kein Bild zurück. Dann darf der Dialog auch
    // keinen Platzhalter zeigen — ein leerer Rahmen verspräche ein Bild,
    // das nicht mitgeht.
    FeedbackService.captureForTests = () async => null;

    await seite(tester);
    await melden(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('während der Aufnahme öffnet kein zweiter Dialog',
      (tester) async {
    final warten = Completer<String?>();
    var aufnahmen = 0;
    FeedbackService.captureForTests = () {
      aufnahmen++;
      return warten.future;
    };

    await seite(tester);
    await tester.tap(find.text('Melden'));
    await tester.pump();
    // Der zweite Griff kommt, solange die Aufnahme noch läuft.
    await tester.tap(find.text('Melden'));
    await tester.pump();

    expect(aufnahmen, 1, reason: 'die Sperre steht vor der Aufnahme');

    warten.complete(bild);
    await tester.pump();
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
  });

  group('Der Berichtstext', () {
    test('nennt die Bilder mit Namen', () {
      final text = FeedbackService.buildReportText(
        null,
        photoNames: const ['seite.png', 'detail.png'],
      );

      expect(text, contains('📷 BILDER'));
      expect(text, contains('2 Bilder gehören zum Bericht'));
      expect(text, contains('seite.png, detail.png'));
      expect(
        text,
        contains('Beim Kopieren gehen sie nicht mit'),
        reason: 'über „Kopieren“ geht nur der Text hinaus',
      );
    });

    test('zählt ein einzelnes Bild in der Einzahl', () {
      expect(
        FeedbackService.buildReportText(null, photoNames: const ['nur.png']),
        contains('1 Bild gehört zum Bericht: nur.png'),
      );
    });

    test('lässt den Block weg, wenn kein Bild dabei ist', () {
      expect(FeedbackService.buildReportText(null), isNot(contains('BILDER')));
    });
  });
}
