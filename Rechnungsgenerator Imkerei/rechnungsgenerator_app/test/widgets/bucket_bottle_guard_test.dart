import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Kamera-Lesung „abgefüllt" an einem Eimer, aus dem nichts in Gläser
/// geht.
///
/// Der Weg: Wer im Honiglager „abgefüllt" antippt oder den Aufkleber liest,
/// landet mit `startBottling` im Eimer, und der öffnet den Abfüll-Dialog von
/// selbst. Am Bildschirm selbst steht dort gar kein Abfüll-Knopf – beim
/// leeren Eimer keiner und beim Honig neben der Kette „Entnahme buchen".
/// Darum ist dieser Weg der einzige, auf dem die Frage überhaupt gestellt
/// wird, und er muss sie abweisen: ein Dialog, der 0 kg in Gläser bucht,
/// wäre schlimmer als ein Satz, der sagt, warum nicht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seede({
    required String state,
    required double filledKg,
  }) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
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

    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: filledKg,
      state: state,
      createdAt: DateTime(2026, 7, 14, 18),
    ));
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(
      home: HoneyBucketScreen(bucketId: 'b1', startBottling: true),
    ));
    // Der Bildschirm lädt, und der Dialog käme erst nach dem Aufbau.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.text('SO-26-042').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('ein leerer Eimer bekommt keinen Abfüll-Dialog',
      (tester) async {
    await tester.runAsync(() => seede(
        state: HoneyStates.readyToBottle, filledKg: 0));
    await oeffne(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Der Eimer ist leer'), findsOneWidget,
        reason: 'statt des Dialogs steht da, warum er nicht aufgeht');
  });

  testWidgets('Honig neben der Kette bekommt keinen Abfüll-Dialog',
      (tester) async {
    await tester.runAsync(
        () => seede(state: HoneyStates.feedHoney, filledKg: 25));
    await oeffne(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('geht nicht in Gläser'), findsOneWidget,
        reason: 'und der Satz sagt auch, was stattdessen zu tun ist');
  });
}
