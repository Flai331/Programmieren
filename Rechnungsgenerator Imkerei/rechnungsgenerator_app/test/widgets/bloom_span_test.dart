import 'package:beebrain/screens/bloom_calendar_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Eine Trachtpflanze mit Blütezeit aufnehmen.
///
/// Der Blühkalender stand bis Build 100 bei 27 Prozent. Geprüft wird hier
/// der Weg, der die Zeile überhaupt entstehen lässt: Pflanze eintragen,
/// ersten und letzten Blühtag wählen, speichern. Und die Sperre davor —
/// **ohne Tage bleibt „Speichern“ aus**, denn eine Blütezeit ohne Anfang
/// und Ende wäre keine.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  late Database db;

  Future<void> saeeLeer() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 9),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(saeeLeer);
    await tester.pumpWidget(const MaterialApp(home: BloomCalendarScreen()));
  }

  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> durchlaufen(WidgetTester tester, [int runden = 40]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Antippen, ohne auf Ruhe zu warten: Hinter dem Tipp lädt etwas aus der
  /// Datenbank, und solange sich der Kringel dreht, kommt `pumpAndSettle`
  /// nie zurück.
  Future<void> tippeUndWeiter(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Die Pflanze kommt aus der Namensliste, nicht aus einem Textfeld: Das
  /// Feld öffnet die Auswahl, und was es dort noch nicht gibt, wird dort
  /// angelegt.
  Future<void> waehlePflanze(WidgetTester tester, String name) async {
    await tippeUndWeiter(tester, find.text('Trachtpflanze'));
    await wartenAuf(
      tester,
      find.widgetWithText(TextField, 'Suchen oder neu tippen'),
      warum: 'die Namensauswahl',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Suchen oder neu tippen'),
      name,
    );
    await tester.pumpAndSettle();
    await tippe(tester, find.text('„$name“ übernehmen'));
  }

  /// Einen Tag im Kalenderblatt wählen: den Knopf antippen, im Blatt auf die
  /// Zahl und auf OK. Der Kalender steht immer im laufenden Jahr — das Jahr
  /// zählt bei einer Blütezeit nicht.
  Future<void> waehleTag(WidgetTester tester, String knopf, String tag) async {
    await tippe(tester, find.widgetWithText(OutlinedButton, knopf));
    await wartenAuf(tester, find.text('OK'), warum: 'das Kalenderblatt');
    await tippe(tester, find.text(tag).last);
    await tippe(tester, find.text('OK'));
  }

  Future<List<Map<String, Object?>>> zeiten(WidgetTester tester) async {
    late List<Map<String, Object?>> zeilen;
    await tester.runAsync(() async {
      zeilen = await db.query('bloom_spans');
    });
    return zeilen;
  }

  testWidgets('eine eigene Trachtpflanze mit Blütezeit aufnehmen', (
    tester,
  ) async {
    await oeffne(tester);
    // Erst warten, bis der Kalender geladen hat: Solange sich der Kringel
    // dreht, kommt `pumpAndSettle` nie zur Ruhe.
    await wartenAuf(
      tester,
      find.textContaining('Wann welche Tracht'),
      warum: 'der geladene Blühkalender',
    );

    await tippe(tester, find.widgetWithText(FloatingActionButton, 'Pflanze'));
    await wartenAuf(
      tester,
      find.text('Pflanze aufnehmen'),
      warum: 'das Blatt zum Aufnehmen',
    );

    await waehlePflanze(tester, 'Balsamine');

    await waehleTag(tester, 'blüht ab …', '10');
    await waehleTag(tester, 'blüht bis …', '20');

    await tippe(tester, find.widgetWithText(FilledButton, 'Speichern'));
    await durchlaufen(tester);

    final zeilen = await zeiten(tester);
    expect(zeilen, hasLength(1), reason: 'genau eine Blütezeit');
    final zeile = zeilen.single;
    expect(zeile['plant'], 'Balsamine');
    expect(
      zeile['location'],
      isNull,
      reason: 'kein Stand gewählt heißt: gilt überall',
    );
    // In der Spalte steht „Monat-Tag“ ohne Jahr: Eine Blütezeit gilt
    // jedes Jahr, und ein Jahr darin wäre eine Zahl, die nichts bedeutet.
    expect(
      zeile['from_day'],
      endsWith('-10'),
      reason: 'der erste Blühtag, wie angetippt',
    );
    expect(zeile['to_day'], endsWith('-20'), reason: 'und der letzte');
  });

  testWidgets('ohne Blühtage lässt sich nicht speichern', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.textContaining('Wann welche Tracht'));

    await tippe(tester, find.widgetWithText(FloatingActionButton, 'Pflanze'));
    await wartenAuf(tester, find.text('Pflanze aufnehmen'));

    await waehlePflanze(tester, 'Balsamine');

    final knopf = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Speichern'),
    );
    expect(
      knopf.onPressed,
      isNull,
      reason:
          'ein Knopf, der nichts tut, ist schlimmer als ein gesperrter '
          '– eine Blütezeit ohne Anfang und Ende wäre keine',
    );

    await durchlaufen(tester, 10);
    expect(await zeiten(tester), isEmpty);
  });
}
