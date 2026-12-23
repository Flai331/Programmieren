import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/catalog_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Einen Eintrag im Verzeichnis anlegen und ausblenden.
///
/// Genommen werden die **Honigsorten**: Dort hängt am Eintrag mehr als eine
/// Beschriftung — das Kürzel steht mit Permanentmarker auf dem Eimer, und
/// die Kamera sucht danach. Zwei Sorten mit demselben Kürzel wären am Eimer
/// nicht zu unterscheiden, ein Kürzel mit einem Buchstaben fände die Kamera
/// nicht. Beides darf also gar nicht erst entstehen.
///
/// Der Bildschirm stand bis Build 100 bei 11 Prozent: Er lief zwar im
/// Aufbautest mit, aber niemand hatte je einen Eintrag angelegt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  late Database db;

  Future<void> saeeVerzeichnis() async {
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

    await tester.runAsync(saeeVerzeichnis);

    await tester.pumpWidget(
      const MaterialApp(
        home: CatalogEntriesScreen(catalog: Catalogs.honeyVariety),
      ),
    );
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

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Den Anlegen-Dialog öffnen, ausfüllen und abschicken.
  Future<void> lege(
    WidgetTester tester, {
    required String name,
    required String kuerzel,
  }) async {
    await tippe(tester, find.byTooltip('Eintrag anlegen'));
    await wartenAuf(
      tester,
      find.text('Eintrag anlegen'),
      warum: 'der Anlegen-Dialog',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Beschriftung'),
      name,
    );
    await tester.enterText(find.widgetWithText(TextField, 'Kürzel'), kuerzel);
    await tester.pumpAndSettle();
    await tippe(tester, find.widgetWithText(TextButton, 'Anlegen'));
    await durchlaufen(tester);
  }

  testWidgets('eine eigene Sorte anlegen', (tester) async {
    await oeffne(tester);
    await wartenAuf(
      tester,
      find.byTooltip('Eintrag anlegen'),
      warum: 'der Knopf zum Anlegen',
    );

    await lege(tester, name: 'Buchweizen', kuerzel: 'bw');

    final angelegt = einstellungen.entry(Catalogs.honeyVariety, 'BW');
    expect(
      angelegt,
      isNotNull,
      reason:
          'das Kürzel wird groß geschrieben gespeichert – auf dem '
          'Eimer steht es auch groß',
    );
    expect(angelegt!.label, 'Buchweizen');
    expect(
      find.text('Buchweizen'),
      findsWidgets,
      reason: 'und steht gleich in der Liste, ohne Neuladen',
    );
  });

  testWidgets('ein Kürzel mit einem Buchstaben wird abgelehnt', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.byTooltip('Eintrag anlegen'));

    await lege(tester, name: 'Buchweizen', kuerzel: 'b');

    expect(
      find.text('Das Kürzel sind genau zwei Buchstaben'),
      findsOneWidget,
      reason: 'gesagt wird, was fehlt – nicht still nichts getan',
    );
    expect(
      einstellungen.entry(Catalogs.honeyVariety, 'B'),
      isNull,
      reason:
          'die Kamera sucht nach zwei Buchstaben; mit einem fände sie '
          'die Sorte am Eimer nie',
    );
  });

  testWidgets('dasselbe Kürzel zweimal gibt es nicht', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.byTooltip('Eintrag anlegen'));

    // Das Kürzel einer Sorte, die ab Werk dasteht.
    final schon = einstellungen.entries(Catalogs.honeyVariety).first;

    await lege(tester, name: 'Eigene Mischung', kuerzel: schon.key);

    expect(
      find.textContaining('ist schon'),
      findsOneWidget,
      reason:
          'zwei Sorten mit demselben Kürzel wären am Eimer nicht zu '
          'unterscheiden',
    );
    expect(
      einstellungen.entry(Catalogs.honeyVariety, schon.key)!.label,
      schon.label,
      reason: 'und die vorhandene Sorte bleibt, wie sie war',
    );
  });

  testWidgets('ausblenden nimmt den Eintrag nur aus der Auswahl', (
    tester,
  ) async {
    await oeffne(tester);
    await wartenAuf(tester, find.byTooltip('Eintrag anlegen'));

    final erste = einstellungen.entries(Catalogs.honeyVariety).first;
    await tippe(tester, find.byTooltip('Ausblenden').first);
    await durchlaufen(tester);

    final danach = einstellungen.entry(Catalogs.honeyVariety, erste.key);
    expect(
      danach,
      isNotNull,
      reason:
          'gespeichert bleibt der Eintrag – Eimer, die darauf stehen, '
          'sollen ihre Sorte behalten',
    );
    expect(danach!.archived, isTrue);
    expect(
      einstellungen
          .entries(Catalogs.honeyVariety, withArchived: false)
          .any((e) => e.key == erste.key),
      isFalse,
      reason: 'zur Auswahl steht er nicht mehr',
    );
  });
}
