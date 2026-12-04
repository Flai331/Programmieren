import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Stockgewicht an der Stockkarte.
///
/// Was gerechnet wird, steht in `test/models/hive_weight_test.dart`. Hier
/// geht es darum, dass der Satz am Volk auftaucht – und dass er **weg
/// bleibt**, solange weder eine Wiegung noch ein Ziel da ist. Ein Kasten
/// „noch nichts" wäre eine Zeile, die nichts sagt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 9, 20, 9);

  Future<void> seede({String? ziel, String? art}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      HiveTargetWeights.useDefaults();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
    if (ziel != null) {
      await einstellungen.setText(AppTexts.hiveTargetWeights, ziel);
    }

    await datenbank.insertHive(HiveModel(
      id: 'v1',
      number: 7,
      qrId: 'hive-abc',
      location: 'Hausstand',
      kind: art,
      createdAt: jetzt,
    ));
  }

  Future<void> wiegung(DateTime tag, double kg) =>
      datenbank.insertHiveAction(HiveActionModel(
        id: 'w-${tag.millisecondsSinceEpoch}',
        hiveId: 'v1',
        date: tag,
        type: HiveActionTypes.weighing,
        amount: kg,
        unit: 'kg',
        createdAt: tag,
      ));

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

  testWidgets('ohne Wiegung und ohne Ziel steht keine Karte da',
      (tester) async {
    await tester.runAsync(() => seede());
    await oeffne(tester);

    expect(find.text('Stockgewicht'), findsNothing);
  });

  testWidgets('ein Ziel allein sagt, dass noch nicht gewogen wurde',
      (tester) async {
    await tester.runAsync(() => seede(ziel: '20'));
    await oeffne(tester);

    expect(find.text('Stockgewicht'), findsOneWidget);
    expect(find.text('Ziel 20 kg · noch nicht gewogen'), findsOneWidget);
  });

  testWidgets('Wiegung und Ziel nennen das Fehlgewicht', (tester) async {
    await tester.runAsync(() async {
      await seede(ziel: '20');
      await wiegung(DateTime(2026, 9, 12), 17.5);
    });
    await oeffne(tester);

    expect(find.text('Zuletzt 17,5 kg am 12.09.2026 · Ziel 20 kg · 2,5 kg '
        'fehlen'), findsOneWidget);
  });

  testWidgets('die Art des Volkes zieht ihr eigenes Ziel', (tester) async {
    await tester.runAsync(() async {
      await seede(ziel: '20, Ableger:12', art: 'Ableger');
      await wiegung(DateTime(2026, 9, 12), 12.5);
    });
    await oeffne(tester);

    expect(
        find.text('Zuletzt 12,5 kg am 12.09.2026 · Ziel 12 kg · erreicht'),
        findsOneWidget);
  });

  testWidgets('die jüngste Wiegung steht da, nicht die erste',
      (tester) async {
    await tester.runAsync(() async {
      await seede(ziel: '20');
      await wiegung(DateTime(2026, 8, 30), 15);
      await wiegung(DateTime(2026, 9, 18), 19);
    });
    await oeffne(tester);

    expect(find.textContaining('Zuletzt 19 kg am 18.09.2026'), findsOneWidget);
    expect(find.textContaining('15 kg am 30.08.2026'), findsNothing);
  });

  testWidgets('der Vorjahresvergleich steht unter der Zeile',
      (tester) async {
    await tester.runAsync(() async {
      await seede(ziel: '20');
      await wiegung(DateTime(2025, 9, 18), 19);
      await wiegung(DateTime(2026, 9, 20), 21);
    });
    await oeffne(tester);

    expect(find.textContaining('Zuletzt 21 kg am 20.09.2026'), findsOneWidget);
    expect(find.text('Vor einem Jahr am 18.09.2025 waren es 19 kg · 2 kg mehr'),
        findsOneWidget);
  });

  testWidgets('ohne Wiegung im Vorjahr steht keine zweite Zeile da',
      (tester) async {
    await tester.runAsync(() async {
      await seede(ziel: '20');
      await wiegung(DateTime(2026, 9, 20), 21);
    });
    await oeffne(tester);

    expect(find.text('Stockgewicht'), findsOneWidget);
    expect(find.textContaining('Vor einem Jahr'), findsNothing);
  });

  testWidgets('„Wiegen" steht als Schnellzugriff an den Maßnahmen',
      (tester) async {
    await tester.runAsync(() => seede());
    await oeffne(tester);

    expect(find.widgetWithText(ActionChip, 'Wiegen'), findsOneWidget);
  });

  testWidgets('eine Wiegung bewegt kein Lager', (tester) async {
    await tester.runAsync(() => seede(ziel: '20'));
    // Keine Warengruppe heißt: keine Lagerbuchung, kein Vorschlag, kein
    // Posten. Eine Wiegung verbraucht nichts.
    expect(StockCategories.forActionType(HiveActionTypes.weighing), isNull);
    expect(StockCategories.forActionType(HiveActionTypes.harvest),
        isNotNull,
        reason: 'die Ernte dagegen schon – sonst prüft das hier nichts');
  });
}
