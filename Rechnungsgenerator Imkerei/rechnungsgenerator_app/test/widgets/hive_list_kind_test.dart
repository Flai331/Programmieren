import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_list_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Völkerliste: unter jedem Stand noch einmal nach Art.
///
/// Am Stand sucht man die Wirtschaftsvölker beieinander und die MiniPlus
/// beieinander. Die Zwischenzeile sagt, wo ein Block anfängt – aber nur,
/// wenn es am Stand überhaupt mehr als eine Art gibt: sonst stünde über
/// jedem Stand eine Überschrift, die nichts trennt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<void> leer() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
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

  Future<void> volk(int nummer,
          {required String ort, String? art}) =>
      datenbank.insertHive(HiveModel(
        id: 'v$nummer',
        number: nummer,
        qrId: 'hive-v$nummer',
        location: ort,
        kind: art,
        createdAt: jetzt,
      ));

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 4200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: HiveListScreen()));
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.text('Zuhause').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('die Liste ist nicht aufgetaucht');
  }

  testWidgets('zwei Arten an einem Stand bekommen Zwischenzeilen',
      (tester) async {
    await tester.runAsync(() async {
      await leer();
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
      await volk(2, ort: 'Zuhause', art: HiveKinds.miniplus);
    });
    await oeffne(tester);

    expect(find.text('WIRTSCHAFTSVOLK'), findsOneWidget);
    expect(find.text('MINIPLUS'), findsOneWidget);
  });

  testWidgets('eine einzige Art bekommt keine Zwischenzeile', (tester) async {
    await tester.runAsync(() async {
      await leer();
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
      await volk(2, ort: 'Zuhause', art: HiveKinds.production);
    });
    await oeffne(tester);

    expect(find.text('WIRTSCHAFTSVOLK'), findsNothing,
        reason: 'eine Überschrift, die nichts trennt, ist nur Lärm');
  });

  testWidgets('ein Volk ohne Art steht unter „ohne Art"', (tester) async {
    await tester.runAsync(() async {
      await leer();
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
      await volk(2, ort: 'Zuhause');
    });
    await oeffne(tester);

    expect(find.text('ohne Art'), findsOneWidget);
  });

  testWidgets('in einem Block mit Überschrift steht die Art nicht zweimal',
      (tester) async {
    await tester.runAsync(() async {
      await leer();
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
      await volk(2, ort: 'Zuhause', art: HiveKinds.miniplus);
    });
    await oeffne(tester);

    // Die Überschrift steht in Großbuchstaben, die Karte hätte sie klein –
    // findet sich die kleine Schreibung, steht sie doppelt da.
    expect(find.text('Wirtschaftsvolk'), findsNothing);
    expect(find.text('MiniPlus'), findsNothing);
    expect(find.text('WIRTSCHAFTSVOLK'), findsOneWidget);
  });

  testWidgets('ohne Überschrift steht die Art weiter in der Karte',
      (tester) async {
    // Am Stand mit nur einer Art gibt es keine Zwischenzeile – dann muss
    // die Art in der Karte stehen, sonst steht sie nirgends.
    await tester.runAsync(() async {
      await leer();
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
      await volk(2, ort: 'Zuhause', art: HiveKinds.production);
    });
    await oeffne(tester);

    expect(find.text('Wirtschaftsvolk'), findsNWidgets(2));
  });

  testWidgets('auch in der Karte steht der eigene Name', (tester) async {
    // Ein Stand mit nur einer Art: Dort steht die Art im Kärtchen, und
    // auch dort muss das Umbenennen durchschlagen.
    await tester.runAsync(() async {
      await leer();
      final wirtschaft =
          einstellungen.entry(Catalogs.hiveKind, HiveKinds.production)!;
      await einstellungen.save(wirtschaft.copyWith(label: 'Standvolk'));
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
    });
    await oeffne(tester);

    expect(find.text('Standvolk'), findsOneWidget);
    expect(find.text('Wirtschaftsvolk'), findsNothing);
  });

  testWidgets('die Zwischenzeile nimmt den eigenen Namen der Art',
      (tester) async {
    // Umbenennen zieht bis in die Überschrift mit – sonst stünde dort
    // weiter das Wort, das der Imker gerade ersetzt hat.
    await tester.runAsync(() async {
      await leer();
      final wirtschaft = einstellungen.entry(
          Catalogs.hiveKind, HiveKinds.production)!;
      await einstellungen.save(wirtschaft.copyWith(label: 'Standvolk'));
      await volk(1, ort: 'Zuhause', art: HiveKinds.production);
      await volk(2, ort: 'Zuhause', art: HiveKinds.miniplus);
    });
    await oeffne(tester);

    expect(find.text('STANDVOLK'), findsOneWidget);
    expect(find.text('WIRTSCHAFTSVOLK'), findsNothing);
  });
}
