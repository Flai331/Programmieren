import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/label_maker_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Weg „Neuer Aufkleber" einmal ganz durch: Ziel, Nummer.
///
/// Der Aufkleber trägt keine Rolle mehr. Er zeigt auf einen Ort, und was dort
/// getan wird, steht am Ort ([PlaceFlows]). Darum prüft dieser Test nach dem
/// Anlegen, wohin der Scan des neuen Aufklebers führt — über den Ort.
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
  final scan = ScanService(datenbank);
  final ortDienst = PlaceService(datenbank);

  const ort = 'Wärmeschrank 1';

  /// Legt eine Datenbank im Speicher an, dazu die Orte, die der Dialog
  /// anbieten soll. Ein Ort kommt immer vor dem Schild: Das Ziel wird aus
  /// den Orten gewählt, und der Ablauf steht an diesem Ort.
  Future<void> seede(
      {List<({String name, String? flow})> orte = const []}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    for (final o in orte) {
      final fehler = await ortDienst.create(
          name: o.name, stores: PlaceFlows.canStore(o.flow), flow: o.flow);
      expect(fehler, isNull, reason: 'der Ort „${o.name}" ist angelegt');
    }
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

  /// Knopf, Ziel wählen, „Übernehmen" — bis die Nummernfrage steht.
  ///
  /// Das Ziel kommt aus dem Dropdown der Auswahl. Der Ort steht dort mit
  /// seinem Sinnbild; gewählt wird über seinen Namen.
  Future<void> zielWaehlen(WidgetTester tester, String name) async {
    await tester.tap(find.text('Neuer Aufkleber'));
    await wartenBis(tester, find.byType(DropdownButtonFormField<String>));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(name).last);
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Übernehmen'));
    await wartenBis(tester, find.text('Nummer von Hand?'));
    // Der Auswahl-Dialog ist beim Aufgehen der Frage noch im Auszug.
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Den ganzen Weg gehen: Knopf, Ziel, Nummer.
  ///
  /// [nummer] leer heißt „erzeug eine" — das ist der Normalfall, wer selbst
  /// druckt hat noch keine.
  Future<void> anlegen(
    WidgetTester tester, {
    String name = ort,
    String nummer = '',
  }) async {
    await zielWaehlen(tester, name);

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

  /// Wohin der Scan eines Aufklebers führt: an den Ort und dessen Ablauf.
  Future<ScanHit> scannen(WidgetTester tester, String wert) async =>
      (await tester.runAsync(
          () => scan.resolve(wert, source: ScanSources.qr)))!;

  testWidgets('ohne eigene Nummer entsteht ein Aufkleber mit erzeugtem Wert',
      (tester) async {
    await tester.runAsync(
        () => seede(orte: [(name: ort, flow: PlaceFlows.warmer)]));
    await oeffne(tester);
    await anlegen(tester);

    final liste = await codes(tester);
    expect(liste, hasLength(1), reason: 'der Aufkleber ist angelegt');
    expect(liste.single.target, ort);
    expect(liste.single.value, startsWith('ort-'),
        reason: 'ohne eigene Nummer erzeugt die App eine');
    expect(liste.single.kind, ScanKinds.place);

    final treffer = await scannen(tester, liste.single.value);
    expect(treffer.place, ort);
    expect(treffer.flow, PlaceFlows.warmer,
        reason: 'der Aufkleber führt in den Ablauf des Ortes — hier den '
            'Wärmeschrank, sonst führte er nicht dorthin');
  });

  testWidgets('die Zeile steht danach auf der Seite', (tester) async {
    await tester.runAsync(
        () => seede(orte: [(name: ort, flow: PlaceFlows.warmer)]));
    await oeffne(tester);
    await anlegen(tester);

    expect(find.text(ort), findsOneWidget,
        reason: 'der neue Aufkleber erscheint in der Liste, ohne dass man '
            'die Seite neu aufmachen muss');
    expect(
        find.textContaining('${PlaceFlows.label(PlaceFlows.warmer)} · '),
        findsOneWidget,
        reason: 'der Ablauf des Ortes steht an der neuen Zeile');
  });

  testWidgets('eine eigene Nummer wird genau so übernommen', (tester) async {
    await tester.runAsync(
        () => seede(orte: [(name: 'Regal B3', flow: PlaceFlows.shelf)]));
    await oeffne(tester);
    await anlegen(tester, name: 'Regal B3', nummer: 'REGAL-1');

    final liste = await codes(tester);
    expect(liste, hasLength(1));
    expect(liste.single.value, 'REGAL-1',
        reason: 'ein Aufkleber, der schon klebt, behält seine Nummer');

    final treffer = await scannen(tester, 'REGAL-1');
    expect(treffer.flow, PlaceFlows.shelf,
        reason: 'und er führt an den Ablauf des Regals');
  });

  testWidgets('ein Ort ohne Ablauf („nur Lagerort") bekommt trotzdem einen '
      'Aufkleber', (tester) async {
    await tester.runAsync(
        () => seede(orte: [(name: 'Stand Waldrand', flow: null)]));
    await oeffne(tester);
    await anlegen(tester, name: 'Stand Waldrand');

    final liste = await codes(tester);
    expect(liste, hasLength(1),
        reason: 'der Aufkleber entsteht auch ohne Ablauf am Ort');

    final treffer = await scannen(tester, liste.single.value);
    expect(treffer.place, 'Stand Waldrand');
    expect(treffer.flow, isNull,
        reason: 'ohne Ablauf führt der Scan auf das Ort-Blatt');
  });

  testWidgets('die Zielwahl abbrechen legt nichts an', (tester) async {
    await tester.runAsync(
        () => seede(orte: [(name: ort, flow: PlaceFlows.warmer)]));
    await oeffne(tester);

    await tester.tap(find.text('Neuer Aufkleber'));
    await wartenBis(tester, find.byType(DropdownButtonFormField<String>));

    // Abgebrochen heißt abgebrochen: sonst klebte ein Aufkleber an einem
    // Ziel, das niemand gewählt hat.
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Abbrechen')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(await codes(tester), isEmpty);
    expect(find.text('Nummer von Hand?'), findsNothing,
        reason: 'nach dem Abbruch kommt auch die Nummernfrage nicht mehr');
  });

  testWidgets('die Nummernfrage abbrechen legt nichts an', (tester) async {
    await tester.runAsync(
        () => seede(orte: [(name: ort, flow: PlaceFlows.warmer)]));
    await oeffne(tester);

    await zielWaehlen(tester, ort);

    // Das „Abbrechen" der Nummernfrage – der Auswahl-Dialog ist schon zu.
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Abbrechen')));
    await tester.pump(const Duration(milliseconds: 400));

    expect(await codes(tester), isEmpty,
        reason: 'auch der letzte Schritt darf abgebrochen werden, ohne dass '
            'ein halber Aufkleber zurückbleibt');
  });

  testWidgets('eine Nummer, die schon auf einen Eimer zeigt, wird nicht '
      'genommen', (tester) async {
    const eimerCode = 'SO-26-042';
    await tester.runAsync(() async {
      await seede(orte: [(name: 'Keller', flow: null)]);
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
