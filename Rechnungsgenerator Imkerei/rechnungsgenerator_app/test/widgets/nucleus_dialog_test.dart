import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Dialog „Ableger bilden" am Volk-Editor.
///
/// Der Dialog sammelt nur. Gebildet wird am Bildschirm: Der Ableger bekommt
/// seine Nummer am gewählten Platz, und je Spendervolk entsteht eine
/// Maßnahme mit seiner Wabenzahl, alle zeigen auf denselben Ableger.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<Database> leer() async {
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
    return db;
  }

  /// Ein Volk am Stand „Zuhause", Platz „Wirtschaftsstand".
  HiveModel volk(String id, int nummer) => HiveModel(
        id: id,
        number: nummer,
        qrId: 'hive-$id',
        location: 'Zuhause',
        position: 'Wirtschaftsstand',
        createdAt: jetzt,
      );

  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() fertig, {
    String? warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (fertig()) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht erreicht: ${warum ?? 'Bedingung'}');
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder, {String? warum}) =>
      wartenBis(
        tester,
        () => finder.evaluate().isNotEmpty,
        warum: warum ?? finder.toString(),
      );

  Future<void> oeffne(WidgetTester tester, String hiveId) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 4200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: HiveEditScreen(hiveId: hiveId)));
    await tester.pump();
    await wartenAuf(tester, find.text('Stammdaten'), warum: 'die Stockkarte');
  }

  /// Den Dialog öffnen. Die Nummer kommt aus der Datenbank: Erst wenn der
  /// Satz dazu im Dialog steht, ist er vollständig.
  Future<void> dialogOeffnen(WidgetTester tester) async {
    final knopf = find.text('Ableger bilden');
    await wartenAuf(tester, knopf, warum: 'der Knopf Ableger bilden');
    await tester.ensureVisible(knopf);
    await tester.tap(knopf);
    await tester.pump();
    await wartenAuf(
      tester,
      find.textContaining('Er bekommt Nummer'),
      warum: 'die Nummer im Dialog',
    );
  }

  /// Nur das, was im Dialog steht: Der Volk-Editor hat eigene Chips für die
  /// Volksart, die hier nichts zu suchen haben.
  Finder imDialog(Finder suche) =>
      find.descendant(of: find.byType(AlertDialog), matching: suche);

  /// Die Wabenfelder in der Reihenfolge der Spendervölker: das erste ist das
  /// Muttervolk.
  Finder waben() => find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Waben',
      );

  /// Ein weiteres Volk über „Volk dazu" aufnehmen.
  Future<void> volkDazu(WidgetTester tester, HiveModel dazu) async {
    await tester.tap(find.text('Volk dazu'));
    await tester.pump();
    await wartenAuf(
      tester,
      find.byType(SimpleDialog),
      warum: 'die Auswahl der Völker',
    );
    await tester.tap(find.text(dazu.displayLabel));
    await wartenBis(
      tester,
      () => find.byType(SimpleDialog).evaluate().isEmpty,
      warum: 'die Auswahl der Völker geht zu',
    );
  }

  /// Bilden und warten, bis der Bildschirm die Bestätigung zeigt. Danach
  /// den Snack ablaufen lassen, damit kein Timer offen bleibt.
  Future<void> bilden(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Bilden'));
    await tester.pump();
    await wartenAuf(
      tester,
      find.textContaining('✓ Ableger'),
      warum: 'die Bestätigung nach dem Bilden',
    );
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('die Ablegerarten stehen als Chips, eine wird mit dem Ableger '
      'gespeichert', (tester) async {
    await tester.runAsync(leer);
    await tester.runAsync(() => datenbank.insertHive(volk('v1', 1)));
    await oeffne(tester, 'v1');
    await dialogOeffnen(tester);

    expect(
      imDialog(find.byType(ChoiceChip)),
      findsNWidgets(NucleusKinds.all.length),
      reason: 'ein Chip je Ablegerart',
    );

    await tester.tap(imDialog(find.widgetWithText(ChoiceChip, 'Flugling')));
    await tester.pump();
    await tester.enterText(waben().at(0), '2');
    await tester.pump();
    await bilden(tester);

    final aktionen =
        await tester.runAsync(() => datenbank.getHiveActions('v1'));
    expect(aktionen, hasLength(1),
        reason: 'am Muttervolk steht eine Maßnahme');
    expect(aktionen!.single.type, HiveActionTypes.nucleus);
    expect(aktionen.single.nucleusKind, NucleusKinds.flyer);
    expect(aktionen.single.framesTaken, 2);
  });

  testWidgets('zwei Spendervölker: je eine Maßnahme mit eigener Wabenzahl, '
      'beide auf dasselbe neue Volk', (tester) async {
    final zweiter = volk('v2', 2);
    await tester.runAsync(leer);
    await tester.runAsync(() async {
      await datenbank.insertHive(volk('v1', 1));
      await datenbank.insertHive(zweiter);
    });
    await oeffne(tester, 'v1');
    await dialogOeffnen(tester);
    await volkDazu(tester, zweiter);

    await tester.enterText(waben().at(0), '5');
    await tester.enterText(waben().at(1), '3');
    await tester.pump();
    await bilden(tester);

    final vomErsten =
        await tester.runAsync(() => datenbank.getHiveActions('v1'));
    final vomZweiten =
        await tester.runAsync(() => datenbank.getHiveActions('v2'));
    expect(vomErsten, hasLength(1), reason: 'je Spendervolk eine Maßnahme');
    expect(vomZweiten, hasLength(1), reason: 'je Spendervolk eine Maßnahme');
    expect(vomErsten!.single.framesTaken, 5);
    expect(vomZweiten!.single.framesTaken, 3);

    final ziel = vomErsten.single.targetHiveId;
    expect(ziel, isNotNull);
    expect(
      vomZweiten.single.targetHiveId,
      ziel,
      reason: 'beide zeigen auf dasselbe neue Volk',
    );
    final spender =
        await tester.runAsync(() => datenbank.getNucleusDonors(ziel!));
    expect(spender, hasLength(2));
  });

  testWidgets('das erste Volk lässt sich nicht herausnehmen', (tester) async {
    final zweiter = volk('v2', 2);
    await tester.runAsync(leer);
    await tester.runAsync(() async {
      await datenbank.insertHive(volk('v1', 1));
      await datenbank.insertHive(zweiter);
    });
    await oeffne(tester, 'v1');
    await dialogOeffnen(tester);
    await volkDazu(tester, zweiter);
    expect(waben(), findsNWidgets(2));

    // Die Zeile des Muttervolks ist die nächste Zeile über seinem
    // Wabenfeld; ein Entfernen-Knopf darf darin nicht stehen.
    final ersteZeile =
        find.ancestor(of: waben().at(0), matching: find.byType(Row)).first;
    final zweiteZeile =
        find.ancestor(of: waben().at(1), matching: find.byType(Row)).first;

    expect(
      find.descendant(of: ersteZeile, matching: find.byIcon(Icons.close)),
      findsNothing,
      reason: 'das Muttervolk hat keinen Entfernen-Knopf',
    );
    expect(
      find.descendant(of: zweiteZeile, matching: find.byIcon(Icons.close)),
      findsOneWidget,
      reason: 'das zweite Volk schon',
    );
  });

  testWidgets('ohne Art gebildet: die Maßnahme hat keine Art', (tester) async {
    await tester.runAsync(leer);
    await tester.runAsync(() => datenbank.insertHive(volk('v1', 1)));
    await oeffne(tester, 'v1');
    await dialogOeffnen(tester);

    await tester.enterText(waben().at(0), '4');
    await tester.pump();
    await bilden(tester);

    final aktionen =
        await tester.runAsync(() => datenbank.getHiveActions('v1'));
    expect(aktionen, hasLength(1));
    expect(
      aktionen!.single.nucleusKind,
      isNull,
      reason: 'es wird keine Art erfunden, wenn keine gewählt wurde',
    );
    expect(aktionen.single.targetHiveId, isNotNull,
        reason: 'der Ableger ist trotzdem verknüpft');
  });
}
