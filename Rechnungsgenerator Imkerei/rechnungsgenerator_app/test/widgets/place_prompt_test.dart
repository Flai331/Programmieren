import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/widgets/place_prompt.dart';

/// Die Frage nach dem Lagerplatz – Ort und Platz am Ort.
///
/// Der Platz geht mit dem Ort: „Regal 1" ohne Keller kann der Eimer nicht
/// halten. Darum darf der Dialog einen Platz ohne Ort nicht herausgeben –
/// sonst würde die Eingabe stumm weggeworfen und der Eimer stünde danach
/// nirgends.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  /// Den Dialog aufmachen und sagen, was zurückkam.
  Future<void> oeffne(
    WidgetTester tester, {
    String? ort,
    String? platz,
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
                  await askForPlace(ctx, location: ort, position: platz);
              debugPrint('zurück: ${wahl?.label}');
            },
            child: const Text('fragen'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('fragen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  ElevatedButton knopf(WidgetTester tester) =>
      tester.widget<ElevatedButton>(find.widgetWithText(
          ElevatedButton, 'Übernehmen'));

  testWidgets('ein Platz ohne Ort lässt sich nicht übernehmen',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, platz: 'Regal 1');

    expect(knopf(tester).onPressed, isNull,
        reason: 'ein Knopf, der die Eingabe wegwirft, wäre schlimmer');
    expect(find.textContaining('Zum Platz gehört ein Ort'), findsOneWidget);
  });

  testWidgets('mit Ort und Platz geht es', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, ort: 'Keller', platz: 'Regal 1');

    expect(knopf(tester).onPressed, isNotNull);
    expect(find.textContaining('Zum Platz gehört ein Ort'), findsNothing);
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
    expect(find.textContaining('Zum Platz gehört ein Ort'), findsNothing);
  });
}
