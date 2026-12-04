import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/label_maker_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Weg „Neuer Aufkleber" einmal ganz durch: Name, Rolle, Nummer.
///
/// Dass die Seite die Zeilen anzeigt, steht in `label_maker_test.dart`. Hier
/// geht es um das Anlegen selbst — denn ein Knopf, der aufgeht und nichts
/// hinterlässt, ist schlimmer als keiner. Gedruckt wird dabei nicht: Den
/// Druck-Dialog gibt es im Test nicht, und [LabelMakerScreen] fängt das ab.
/// Die Zeile ist vorher da, und genau auf die kommt es an.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final scan = ScanService();

  const ort = 'Wärmeschrank 1';

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  /// Echte Zeitscheiben, bis [ziel] im Baum steht. Jeder Schritt dieses Wegs
  /// liest aus der Datenbank; ohne das bleibt das Rädchen stehen.
  Future<void> wartenBis(WidgetTester tester, Finder ziel) async {
    for (var i = 0; i < 100; i++) {
      if (ziel.evaluate().isNotEmpty) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(home: LabelMakerScreen()));
    await wartenBis(tester, find.text('Neuer Aufkleber'));
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Den ganzen Weg gehen: Knopf, Name, Rolle, Nummer.
  ///
  /// [nummer] leer heißt „erzeug eine" — das ist der Normalfall, wer selbst
  /// druckt hat noch keine.
  Future<void> anlegen(
    WidgetTester tester, {
    String name = ort,
    String? rolle = ScanRoles.warmer,
    String nummer = '',
  }) async {
    await tester.tap(find.text('Neuer Aufkleber'));
    await wartenBis(tester, find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.enterText(find.byType(TextField).first, name);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.textContaining('übernehmen'));
    await wartenBis(tester, find.text(ScanRoles.label(rolle)));

    await tester.tap(find.text(ScanRoles.label(rolle)));
    await wartenBis(tester, find.text('Nummer von Hand?'));

    if (nummer.isNotEmpty) {
      await tester.enterText(find.byType(TextField).first, nummer);
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('Weiter'));

    // Danach wird angelegt, neu geladen und gedruckt. Der Druck scheitert
    // hier, das ist abgefangen — gewartet wird, bis die Seite wieder steht.
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<List<ScanCodeModel>> codes(WidgetTester tester) async =>
      (await tester.runAsync(scan.allPlaceCodes)) ?? const [];

  testWidgets('ohne eigene Nummer entsteht ein Aufkleber mit erzeugtem Wert',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await anlegen(tester);

    final liste = await codes(tester);
    expect(liste, hasLength(1), reason: 'der Aufkleber ist angelegt');
    expect(liste.single.target, ort);
    expect(liste.single.role, ScanRoles.warmer,
        reason: 'die gewählte Rolle steht am Aufkleber — sonst führte er '
            'nicht in den Wärmeschrank');
    expect(liste.single.value, startsWith('ort-'),
        reason: 'ohne eigene Nummer erzeugt die App eine');
    expect(liste.single.kind, ScanKinds.place);
  });

  testWidgets('die Zeile steht danach auf der Seite', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await anlegen(tester);

    expect(find.text(ort), findsOneWidget,
        reason: 'der neue Aufkleber erscheint in der Liste, ohne dass man '
            'die Seite neu aufmachen muss');
    expect(find.textContaining(ScanRoles.label(ScanRoles.warmer)),
        findsWidgets);
  });

  testWidgets('eine eigene Nummer wird genau so übernommen', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await anlegen(tester, name: 'Regal B3', rolle: ScanRoles.shelf,
        nummer: 'REGAL-1');

    final liste = await codes(tester);
    expect(liste, hasLength(1));
    expect(liste.single.value, 'REGAL-1',
        reason: 'ein Aufkleber, der schon klebt, behält seine Nummer');
    expect(liste.single.role, ScanRoles.shelf);
  });

  testWidgets('„gewöhnlicher Ort" ist eine Antwort und keine Rolle',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await anlegen(tester, name: 'Stand Waldrand', rolle: null);

    final liste = await codes(tester);
    expect(liste, hasLength(1),
        reason: 'der Aufkleber entsteht auch ohne Rolle');
    expect(liste.single.role, isNull);
  });

  testWidgets('die Rollenwahl abbrechen legt nichts an', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('Neuer Aufkleber'));
    await wartenBis(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField).first, ort);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.textContaining('übernehmen'));
    await wartenBis(tester, find.text(ScanRoles.label(ScanRoles.warmer)));

    // Abgebrochen heißt abgebrochen: sonst klebte ein Aufkleber an einem
    // Platz, dessen Rolle niemand gesagt hat. Gemeint ist das „Abbrechen"
    // der Rollenwahl – die Namensauswahl darunter hat auch eines.
    await tester.tap(find.descendant(
        of: find.byType(SimpleDialog), matching: find.text('Abbrechen')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(await codes(tester), isEmpty);
    expect(find.text('Nummer von Hand?'), findsNothing,
        reason: 'nach dem Abbruch kommt auch die Nummernfrage nicht mehr');
  });

  testWidgets('die Nummernfrage abbrechen legt nichts an', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('Neuer Aufkleber'));
    await wartenBis(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField).first, ort);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.textContaining('übernehmen'));
    await wartenBis(tester, find.text(ScanRoles.label(ScanRoles.warmer)));
    await tester.tap(find.text(ScanRoles.label(ScanRoles.warmer)));
    await wartenBis(tester, find.text('Nummer von Hand?'));

    // Das „Abbrechen" der Nummernfrage – sie liegt oben auf.
    await tester.tap(find.text('Abbrechen').last);
    await tester.pump(const Duration(milliseconds: 400));

    expect(await codes(tester), isEmpty,
        reason: 'auch der letzte Schritt darf abgebrochen werden, ohne dass '
            'ein halber Aufkleber zurückbleibt');
  });

  testWidgets('eine Nummer, die schon auf einen Eimer zeigt, wird nicht '
      'genommen', (tester) async {
    const eimerCode = 'SO-26-042';
    await tester.runAsync(() async {
      await seede();
      await datenbank.insertHoneyBucket(HoneyBucketModel(
        id: 'eimer-1',
        code: eimerCode,
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 20),
        filledKg: 25,
        state: HoneyStates.extracted,
        createdAt: DateTime(2026, 7, 20, 18),
      ));
    });
    await oeffne(tester);
    await anlegen(tester, name: 'Keller', nummer: eimerCode);

    expect(await codes(tester), isEmpty,
        reason: 'der Eimer kommt beim Scannen vorher — der Aufkleber würde '
            'ins Leere führen und entsteht darum nicht');
    expect(find.textContaining('zeigt schon auf etwas anderes'),
        findsOneWidget,
        reason: 'und die Seite sagt, warum');
  });
}
