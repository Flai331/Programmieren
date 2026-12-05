import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/place_model.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/widgets/place_prompt.dart';

/// Die Frage nach dem Lagerplatz – Ort und Platznummer darin.
///
/// Die Nummer geht mit dem Ort: „Fach 1" ohne Keller kann der Eimer nicht
/// halten. Darum darf der Dialog eine Nummer ohne Ort nicht herausgeben –
/// sonst würde die Eingabe stumm weggeworfen und der Eimer stünde danach
/// nirgends.
///
/// Die Ortsauswahl kommt aus der Tabelle `places`: Ein Ort, an dem nur
/// gearbeitet wird, steht dort nicht zur Wahl.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 27));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    // Ein Ort, an dem etwas liegen kann …
    final orte = PlaceService(datenbank);
    await orte.create(name: 'Keller');
    // … und einer, an dem nur gearbeitet wird: der steht nicht zur Wahl.
    await orte.create(
        name: 'Abfüllplatz', stores: false, flow: PlaceFlows.bottling);
  }

  /// Den Dialog aufmachen und sagen, was zurückkam.
  Future<void> oeffne(
    WidgetTester tester, {
    String? ort,
    int? nummer,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async {
              final wahl =
                  await askForPlace(ctx, location: ort, number: nummer);
              debugPrint('zurück: ${wahl?.label}');
            },
            child: const Text('fragen'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('fragen'));
    await tester.pump();
    // Der Dialog liest Orte und belegte Nummern aus der Datenbank – das
    // braucht echte Zeitscheiben.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  ElevatedButton knopf(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.widgetWithText(
          ElevatedButton, 'Übernehmen'));

  testWidgets('eine Nummer ohne Ort lässt sich nicht übernehmen',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, nummer: 1);

    expect(knopf(tester).onPressed, isNull,
        reason: 'ein Knopf, der die Eingabe wegwirft, wäre schlimmer');
    expect(find.textContaining('Zur Nummer gehört ein Ort'), findsOneWidget);
  });

  testWidgets('mit Ort und Nummer geht es', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, ort: 'Keller', nummer: 1);

    expect(knopf(tester).onPressed, isNotNull);
    expect(find.textContaining('Zur Nummer gehört ein Ort'), findsNothing);
  });

  testWidgets('ein Ort allein genügt', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, ort: 'Keller');

    expect(knopf(tester).onPressed, isNotNull);
  });

  testWidgets('ganz leer heißt „nirgends mehr" und ist erlaubt',
      (tester) async {
    // Beides leer ist kein Versehen, sondern die Angabe, dass der Eimer
    // nirgends mehr steht. Die darf der Dialog herausgeben.
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(knopf(tester).onPressed, isNotNull);
    expect(find.textContaining('Zur Nummer gehört ein Ort'), findsNothing);
  });

  testWidgets('die Auswahl führt nur Orte, an denen etwas liegen kann',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Keller'), findsOneWidget);
    expect(find.text('Abfüllplatz'), findsNothing,
        reason: 'am Abfüllplatz liegt nichts – dort steht kein Eimer');
  });
}
