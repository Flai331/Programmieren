import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/screens/report_list_screen.dart';
import 'package:beebrain/utils/feedback_report.dart';
import 'package:beebrain/utils/report_store.dart';

/// Die Fehlerliste zeigt das Bild, das zum Bericht gehört.
///
/// Bis Build 107 stand in der Liste nur „1 Bild(er)" — ansehen ließ es sich
/// nirgends. Ein Bild, das man nicht ansehen kann, nützt beim Suchen nach
/// dem Fehler nichts.
void main() {
  /// Ein winziges, gültiges PNG.
  const einPixel =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
      'z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

  late Directory ablage;

  setUp(() async {
    ablage = await Directory.systemTemp.createTemp('beebrain-liste');
    ReportStore.overrideDirectoryForTest(ablage);
  });

  tearDown(() async {
    ReportStore.overrideDirectoryForTest(null);
    await ablage.delete(recursive: true);
  });

  /// Legt einen Bericht ab; mit [mitBild] liegt auch die Bilddatei da.
  Future<void> legeBerichtAn({required bool mitBild}) async {
    if (mitBild) {
      await File('${ablage.path}/r1-0.png')
          .writeAsBytes(base64Decode(einPixel));
    }
    await ReportStore.save(FeedbackReport(
      id: 'r1',
      createdAt: DateTime(2026, 12, 23, 20, 15),
      title: '⚠️ Kein Platz mehr auf dem Gerät — 23.12 20:15',
      note: 'FEHLER: Kein Platz mehr auf dem Gerät',
      log: '[20:15:01] SCREEN: Völker',
      appVersion: '108',
      os: 'android 13',
      screen: 'Völker',
      photoNames: mitBild ? const ['r1-0.png'] : const [],
      isAutoError: true,
    ));
  }

  /// Lässt die echte Uhr laufen, damit Lesen von der Platte durchkommt.
  ///
  /// In einem Widget-Test steht die Uhr. Die Liste holt ihre Berichte und
  /// ihre Bilder aber wirklich von der Platte, und das käme dort nie
  /// zurück. Nur das Warten darf in [WidgetTester.runAsync] laufen — ein
  /// Fingertipp darin bleibt hängen.
  Future<void> atemHolen(WidgetTester tester) async {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
  }

  /// Legt den Bericht an, baut die Liste auf und macht das Blatt auf.
  ///
  /// Das Anlegen gehört mit in [WidgetTester.runAsync]: Schreiben auf die
  /// Platte käme im Testkörper mit seiner gestellten Uhr nie zurück, und
  /// der Test bliebe stehen, ohne eine Zusicherung zu verletzen.
  Future<void> blattAufmachen(WidgetTester tester,
      {required bool mitBild, bool dateiWiederWeg = false}) async {
    await tester.runAsync(() async {
      await legeBerichtAn(mitBild: mitBild);
      if (dateiWiederWeg) await File('${ablage.path}/r1-0.png').delete();

      await tester.pumpWidget(const MaterialApp(home: ReportListScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });

    await tester.tap(find.textContaining('Kein Platz mehr').first);
    await tester.pump();
    // Zwei Atemzüge: Der erste baut das Blatt, erst darin wird nach den
    // Bildern gefragt; der zweite wartet auf die Antwort.
    await atemHolen(tester);
    await atemHolen(tester);
  }

  testWidgets('das Bild steht im Blatt zum Bericht', (tester) async {
    await blattAufmachen(tester, mitBild: true);

    expect(find.byType(Image), findsOneWidget);
    // Der Text steht weiter darunter — das Bild tritt nicht an seine Stelle.
    expect(find.textContaining('📋 PROTOKOLL'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ohne Bild steht kein leerer Rahmen da', (tester) async {
    // So steht ein älterer Bericht da, dessen Bild weggeräumt wurde.
    await blattAufmachen(tester, mitBild: false);

    expect(find.byType(Image), findsNothing);
    expect(find.textContaining('📋 PROTOKOLL'), findsOneWidget);
  });

  testWidgets('ein Bild, dessen Datei fehlt, macht keinen leeren Rahmen',
      (tester) async {
    // Der Bericht nennt ein Bild, die Datei ist aber weg — so sieht es aus,
    // wenn das Aufräumen dazwischenkam oder jemand die Datei gelöscht hat.
    await blattAufmachen(tester, mitBild: true, dateiWiederWeg: true);

    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ein Bild, das sich nicht lesen lässt, ergibt nichts',
      (tester) async {
    // Eine wirklich kaputte Datei lässt sich hier nicht nachstellen:
    // `flutter_test` holt keine Bilder von der Platte, die Datei würde also
    // nie gelesen. Geprüft wird darum unmittelbar, was das Blatt tut, wenn
    // das Lesen misslingt — ohne diesen Weg stünde dort statt des Blattes
    // eine rote Fläche mit einer Fehlermeldung, ausgerechnet auf der Seite,
    // auf der man einem Fehler nachgeht.
    await blattAufmachen(tester, mitBild: true);

    final bild = tester.widget<Image>(find.byType(Image));
    final ersatz = bild.errorBuilder!(
        tester.element(find.byType(Image)), 'nicht lesbar', null);

    expect(ersatz, isA<SizedBox>());
    expect((ersatz as SizedBox).height, 0);
    expect(ersatz.width, 0);
  });
}
