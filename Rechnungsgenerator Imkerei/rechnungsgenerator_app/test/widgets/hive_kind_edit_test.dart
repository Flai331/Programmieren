import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Art am Volk – eintragen, speichern, wiederfinden.
///
/// Der Start-Bildschirm zählt die Völker je Art. Zählen kann er nur, was
/// an der Stockkarte auch einzutragen ist.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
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

    await datenbank.insertHive(HiveModel(
      id: 'v1',
      number: 7,
      qrId: 'hive-abc',
      location: 'Hausstand',
      position: 'Reihe 2',
      createdAt: jetzt,
    ));
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 4200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
        const MaterialApp(home: HiveEditScreen(hiveId: 'v1')));
    await tester.pump();
    await wartenAuf(tester, find.text('Stammdaten'), warum: 'die Stockkarte');
  }

  Future<HiveModel?> gespeichert() => datenbank.getHive('v1');

  testWidgets('eine der drei Arten antippen und speichern', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Ableger'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('gespeichert'),
        warum: 'die Rückmeldung');

    final volk = await tester.runAsync(gespeichert);
    expect(volk!.kind, 'Ableger');
  });

  testWidgets('noch einmal antippen nimmt die Art wieder weg',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, 'MiniPlus'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'MiniPlus'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('gespeichert'));

    final volk = await tester.runAsync(gespeichert);
    expect(volk!.kind, isNull, reason: 'ein Fehlgriff bleibt nicht stehen');
  });

  testWidgets('die Chips kommen aus dem Verzeichnis', (tester) async {
    // Umbenennen und Umsortieren müssen bis an die Stockkarte
    // durchschlagen – sonst stünde dort weiter die Werkseinstellung.
    await tester.runAsync(() async {
      await seede();
      final wirtschaft =
          einstellungen.entry(Catalogs.hiveKind, HiveKinds.production)!;
      await einstellungen.save(wirtschaft.copyWith(label: 'Standvolk'));
      await einstellungen.add(Catalogs.hiveKind, label: 'Zuchtvolk');
    });
    await oeffne(tester);

    expect(find.widgetWithText(ChoiceChip, 'Standvolk'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Wirtschaftsvolk'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Zuchtvolk'), findsOneWidget,
        reason: 'eine eigene Art steht zur Wahl wie die vier ab Werk');
  });

  testWidgets('eine Art, die es schon gibt, wird nicht zweimal angelegt',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    final vorher = HiveKinds.all.length;

    await tester.tap(find.widgetWithText(ActionChip, 'Andere'));
    await wartenAuf(tester, find.text('Welche Art?'), warum: 'die Abfrage');
    // Kleingeschrieben: Es ist dieselbe Art, nicht eine zweite.
    await tester.enterText(
        find.widgetWithText(TextField, 'Art'), 'ableger');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Übernehmen'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(HiveKinds.all.length, vorher,
        reason: 'zwei Arten mit demselben Namen stünden untereinander');

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('gespeichert'));
    final volk = await tester.runAsync(gespeichert);
    expect(volk!.kind, HiveKinds.nucleus,
        reason: 'am Volk steht die vorhandene Art');
  });

  testWidgets('auch eine eigene Art wird nicht zweimal angelegt',
      (tester) async {
    // Dieselbe Art am zweiten Volk noch einmal tippen darf keine zweite
    // Zeile machen: Sonst stünden zwei „Zuchtvolk" untereinander.
    await tester.runAsync(() async {
      await seede();
      await einstellungen.add(Catalogs.hiveKind, label: 'Zuchtvolk');
    });
    await oeffne(tester);
    final vorher = HiveKinds.all.length;

    await tester.tap(find.widgetWithText(ActionChip, 'Andere'));
    await wartenAuf(tester, find.text('Welche Art?'), warum: 'die Abfrage');
    await tester.enterText(
        find.widgetWithText(TextField, 'Art'), 'Zuchtvolk');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Übernehmen'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(HiveKinds.all.length, vorher);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('gespeichert'));
    final volk = await tester.runAsync(gespeichert);
    expect(HiveKinds.labelOf(volk!.kind!), 'Zuchtvolk');
    expect(HiveKinds.all, contains(volk.kind));
  });

  testWidgets('eine eigene Art über „Andere“', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.widgetWithText(ActionChip, 'Andere'));
    await wartenAuf(tester, find.text('Welche Art?'), warum: 'die Abfrage');
    await tester.enterText(find.widgetWithText(TextField, 'Art'),
        'Begattungskästchen');
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, 'Übernehmen'));

    // Sie steht als eigener Chip daneben, sonst sähe man sie nicht.
    await wartenAuf(tester,
        find.widgetWithText(ChoiceChip, 'Begattungskästchen'),
        warum: 'der neue Chip');

    // Und sie steht im Verzeichnis: nur so lässt sie sich später
    // umbenennen oder vor die anderen ziehen.
    expect(HiveKinds.all.map(HiveKinds.labelOf),
        contains('Begattungskästchen'));

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('gespeichert'));

    // Am Volk steht der Schlüssel des Verzeichnisses, nicht der getippte
    // Text: nur so findet die Liste die Art wieder.
    final volk = await tester.runAsync(gespeichert);
    expect(HiveKinds.labelOf(volk!.kind!), 'Begattungskästchen');
    expect(HiveKinds.all, contains(volk.kind));
  });
}
