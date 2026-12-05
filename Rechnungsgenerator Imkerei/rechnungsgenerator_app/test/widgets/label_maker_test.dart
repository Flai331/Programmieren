import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/label_maker_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Aufkleber-Seite.
///
/// Ohne Aufkleber sagt sie das, und es gibt nichts zu drucken. Mit Aufklebern
/// steht jeder mit seinem Ziel im Klartext, und darunter der Ablauf, den der
/// **Ort** hat — nicht ein Wert am Aufkleber. Es gibt die Knöpfe zum Drucken
/// und Teilen, und jede Zeile hat einen Haken. Ohne Haken druckt nichts: Die
/// Seite sagt dann nur, dass man einen setzen soll.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final scan = ScanService(datenbank);
  final ortDienst = PlaceService(datenbank);

  const drucken = 'Ausgewählte drucken';
  const teilen = 'Teilen';
  const leer = 'Noch kein Aufkleber';
  const hakErst = 'Hak erst an';

  /// Legt eine Datenbank im Speicher an, die Orte mit ihrem Ablauf und die
  /// Ort-Codes darin. Ohne Aufkleber steht nur das Schema da.
  ///
  /// Der Ort kommt vor dem Schild: Was an einem Ort getan wird, steht am
  /// Ort ([PlaceFlows]), und die Zeile auf der Seite liest es von dort.
  Future<void> seede(
      List<({String wert, String ort, String? ablauf})> codes) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    for (final c in codes) {
      final fehler = await ortDienst.create(
          name: c.ort, stores: PlaceFlows.canStore(c.ablauf), flow: c.ablauf);
      expect(fehler, isNull, reason: 'der Ort „${c.ort}" ist angelegt');
      await scan.learn(
        value: c.wert,
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: c.ort,
      );
    }
  }

  /// Ein Handy-Schirm, 360 breit. Die Seite liest echte Daten, dafür braucht
  /// es echte Zeitscheiben, sonst bleibt das Rädchen stehen.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(
      home: LabelMakerScreen(),
    ));
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('A: ohne Aufkleber steht „Noch kein Aufkleber" und kein Druckknopf',
      (tester) async {
    await tester.runAsync(() => seede([]));
    await oeffne(tester);

    expect(find.textContaining(leer), findsOneWidget,
        reason: 'ohne Aufkleber sagt die Seite, dass es noch keinen gibt');
    expect(find.text(drucken), findsNothing,
        reason: 'ohne Aufkleber gibt es nichts zu drucken');
    expect(tester.takeException(), isNull);
  });

  testWidgets('B: mit zwei Aufklebern stehen beide Namen, je mit dem Ablauf '
      'ihres Ortes, und die Knöpfe Drucken und Teilen', (tester) async {
    await tester.runAsync(() => seede([
          (wert: 'ort-warm', ort: 'Wärmeschrank 1', ablauf: PlaceFlows.warmer),
          (wert: 'ort-stand', ort: 'Stand Waldrand', ablauf: null),
        ]));
    await oeffne(tester);

    expect(find.text('Wärmeschrank 1'), findsOneWidget,
        reason: 'der erste Aufkleber steht mit seinem Namen da');
    expect(find.text('Stand Waldrand'), findsOneWidget,
        reason: 'der zweite Aufkleber steht mit seinem Namen da');
    expect(
        find.text('${PlaceFlows.label(PlaceFlows.warmer)} · ort-warm'),
        findsOneWidget,
        reason: 'der Ablauf des Ortes steht im Klartext an der Zeile');
    expect(find.text('${PlaceFlows.label(null)} · ort-stand'), findsOneWidget,
        reason: 'ein Ort ohne Ablauf steht als „nur Lagerort" an der Zeile');
    expect(find.text(drucken), findsOneWidget);
    expect(find.text(teilen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('C: jede Zeile hat einen Haken, am Anfang ist keiner gesetzt, '
      'Antippen hakt an', (tester) async {
    await tester.runAsync(() => seede([
          (wert: 'ort-warm', ort: 'Wärmeschrank 1', ablauf: PlaceFlows.warmer),
          (wert: 'ort-stand', ort: 'Stand Waldrand', ablauf: null),
        ]));
    await oeffne(tester);

    final haken = find.byType(Checkbox);
    expect(haken, findsNWidgets(2), reason: 'je Zeile ein Haken');
    expect(tester.widgetList<Checkbox>(haken).map((b) => b.value),
        [false, false],
        reason: 'am Anfang ist kein Haken gesetzt');

    await tester.tap(haken.first);
    await tester.pump();

    expect(
        tester
            .widgetList<Checkbox>(haken)
            .where((b) => b.value == true),
        hasLength(1),
        reason: 'antippen hakt genau die eine Zeile an');
    expect(tester.takeException(), isNull);
  });

  testWidgets('D: Drucken ohne Haken druckt nicht, sondern sagt „Hak erst an"',
      (tester) async {
    await tester.runAsync(() => seede([
          (wert: 'ort-warm', ort: 'Wärmeschrank 1', ablauf: PlaceFlows.warmer),
          (wert: 'ort-stand', ort: 'Stand Waldrand', ablauf: null),
        ]));
    await oeffne(tester);

    // Kein Haken gesetzt: Der Druck darf gar nicht erst losgehen.
    await tester.tap(find.text(drucken));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining(hakErst), findsOneWidget,
        reason: 'ohne Haken sagt die Seite, dass man einen setzen soll');
    expect(tester.takeException(), isNull);
  });

  testWidgets('E: der Ablauf steht an der Zeile – Melitherm im Klartext, '
      'ohne Ablauf „nur Lagerort"', (tester) async {
    await tester.runAsync(() => seede([
          (wert: 'ort-mel', ort: 'Keller Melitherm', ablauf: PlaceFlows.melitherm),
          (wert: 'ort-kel', ort: 'Regal B3', ablauf: null),
        ]));
    await oeffne(tester);

    expect(
        find.text('${PlaceFlows.label(PlaceFlows.melitherm)} · ort-mel'),
        findsOneWidget,
        reason: 'ein Melitherm-Ort sagt Melitherm, im Klartext');
    expect(find.text('${PlaceFlows.label(null)} · ort-kel'), findsOneWidget,
        reason: 'ein Ort ohne Ablauf sagt nur Lagerort');
    expect(tester.takeException(), isNull);
  });

  group('auf den Bogen kommt genau das Angehakte', () {
    ScanCodeModel code(String wert) => ScanCodeModel(
          id: 'id-$wert',
          value: wert,
          source: ScanSources.qr,
          kind: ScanKinds.place,
          target: 'Ort $wert',
          createdAt: DateTime(2026, 12, 1),
        );

    final alle = [code('a'), code('b'), code('c')];

    test('nur die angehakten, in der Reihenfolge der Liste', () {
      final dran = LabelMakerScreen.auswahl(alle, {'c', 'a'});
      expect(dran.map((c) => c.value), ['a', 'c'],
          reason: 'der Bogen sieht aus wie der Bildschirm, nicht wie die '
              'Reihenfolge des Antippens');
    });

    test('ohne Haken nichts', () {
      expect(LabelMakerScreen.auswahl(alle, {}), isEmpty);
    });

    test('ein Haken auf etwas, das es nicht gibt, bringt nichts mit', () {
      expect(LabelMakerScreen.auswahl(alle, {'weg'}), isEmpty);
    });
  });

  testWidgets('F: der Knopf „Neuer Aufkleber" ist da', (tester) async {
    await tester.runAsync(() => seede([]));
    await oeffne(tester);

    expect(
        find.ancestor(
          of: find.text('Neuer Aufkleber'),
          matching: find.byType(FloatingActionButton),
        ),
        findsOneWidget,
        reason: 'der Schwebeknopf legt einen neuen Aufkleber an');
    expect(tester.takeException(), isNull);
  });
}
