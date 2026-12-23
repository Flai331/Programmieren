import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_action_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Was eine Maßnahme nach sich zieht.
///
/// Eine Fütterung ist nicht nur eine Zeile am Volk: Der Zucker ist aus dem
/// Sack, und das Lager muss es erfahren. Eine Ernte ist Honig, der in einen
/// Eimer gehört. Ein Zusetzen ändert die Königin, mit der man rechnet.
///
/// Gebucht wird dabei **nie von allein** — die App fragt, und der Imker
/// entscheidet. Genau diese Fragen prüft dieser Test: dass sie kommen, dass
/// ein „Ja“ wirklich bucht und ein „Nein“ wirklich nichts tut. Bis Build 101
/// lief hier kein Test, der etwas antippt (40,8 % abgedeckt, 274 Zeilen
/// ohne Deckung).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  /// Ein Volk, und auf Wunsch ein Futterposten mit Bestand.
  ///
  /// Der Bestand entsteht wie überall aus einer Buchung, nicht aus einer
  /// gespeicherten Zahl — sonst prüfte der Test eine Zahl, die es in der
  /// App nicht gibt.
  Future<void> saee({
    required bool mitFutter,
    int? jahrgangAmVolk,
    String? herkunftAmVolk,
  }) async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 9),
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

    await datenbank.insertHive(
      HiveModel(
        id: 'volk-1',
        number: 1,
        name: 'Volk 1',
        qrId: 'qr-volk-1',
        location: 'Hausstand',
        queenYear: jahrgangAmVolk,
        queenOrigin: herkunftAmVolk,
        createdAt: DateTime(2026, 3, 1),
      ),
    );

    if (!mitFutter) return;
    await datenbank.insertStockItem(
      StockItemModel(
        id: 'futter-1',
        name: 'Futtersirup',
        category: StockCategories.feed,
        unit: 'kg',
        createdAt: DateTime(2026, 3, 1),
      ),
    );
    await datenbank.insertStockMovement(
      StockMovementModel(
        id: 'bew-1',
        itemId: 'futter-1',
        date: DateTime(2026, 7, 1),
        quantity: 20,
        reason: StockReasons.purchase,
        createdAt: DateTime(2026, 7, 1),
      ),
    );
  }

  Future<void> oeffne(
    WidgetTester tester, {
    bool mitFutter = true,
    int? jahrgangAmVolk,
    String? herkunftAmVolk,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(
      () => saee(
        mitFutter: mitFutter,
        jahrgangAmVolk: jahrgangAmVolk,
        herkunftAmVolk: herkunftAmVolk,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Volk')),
      ),
    );
    schluessel.currentState!.push(
      MaterialPageRoute(
        builder: (_) =>
            const HiveActionEditScreen(hiveId: 'volk-1', hiveLabel: 'Volk 1'),
      ),
    );
  }

  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> durchlaufen(WidgetTester tester, [int runden = 40]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Art wählen, Menge eintragen, speichern — und warten, bis die
  /// Folgefrage dasteht.
  Future<void> erfasse(
    WidgetTester tester, {
    required String art,
    String? menge,
  }) async {
    await tippe(tester, find.widgetWithText(ChoiceChip, art));
    if (menge != null) {
      final feld = find.widgetWithText(TextField, 'Menge');
      await tester.ensureVisible(feld);
      await tester.pumpAndSettle();
      await tester.enterText(feld, menge);
      await tester.pumpAndSettle();
    }
    await tippe(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
    await durchlaufen(tester);
  }

  Future<List<Map<String, Object?>>> bewegungen(WidgetTester tester) async {
    late List<Map<String, Object?>> zeilen;
    await tester.runAsync(() async {
      zeilen = await db.query('stock_movements', orderBy: 'created_at');
    });
    return zeilen;
  }

  Future<Map<String, Object?>> volk(WidgetTester tester) async {
    late List<Map<String, Object?>> zeilen;
    await tester.runAsync(() async {
      zeilen = await db.query('hives', where: 'id = ?', whereArgs: ['volk-1']);
    });
    return zeilen.single;
  }

  testWidgets('eine Fütterung bucht das Futter ab, wenn man Ja sagt', (
    tester,
  ) async {
    await oeffne(tester);
    await wartenAuf(
      tester,
      find.text('Neue Maßnahme'),
      warum: 'die Kopfzeile der Erfassung',
    );

    await erfasse(tester, art: 'Fütterung', menge: '5');

    expect(
      find.text('Ins Lager buchen?'),
      findsOneWidget,
      reason: 'gefragt wird immer – gebucht wird nie von allein',
    );
    await tippe(tester, find.widgetWithText(ElevatedButton, 'Buchen'));
    await durchlaufen(tester);

    final zeilen = await bewegungen(tester);
    expect(
      zeilen,
      hasLength(2),
      reason: 'der Zugang aus der Saat und der Abgang aus der Fütterung',
    );
    final abgang = zeilen.last;
    expect(
      (abgang['quantity'] as num).toDouble(),
      -5,
      reason: 'eine Fütterung zehrt am Lager, sie füllt es nicht',
    );
    expect(abgang['reason'], StockReasons.consumption);
    expect(abgang['item_id'], 'futter-1');
    expect(
      abgang['hive_action_id'],
      isNotNull,
      reason:
          'die Buchung muss sagen, aus welcher Maßnahme sie kam – '
          'sonst ließe sie sich nicht zurückdrehen',
    );
  });

  testWidgets('wer Nicht buchen antippt, lässt das Lager in Ruhe', (
    tester,
  ) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await erfasse(tester, art: 'Fütterung', menge: '5');
    await wartenAuf(tester, find.text('Ins Lager buchen?'));
    await tippe(tester, find.widgetWithText(TextButton, 'Nicht buchen'));
    await durchlaufen(tester);

    expect(
      await bewegungen(tester),
      hasLength(1),
      reason: 'nur der Zugang aus der Saat – der Imker hat Nein gesagt',
    );
    late List<Map<String, Object?>> massnahmen;
    await tester.runAsync(() async {
      massnahmen = await db.query('hive_actions');
    });
    expect(
      massnahmen,
      hasLength(1),
      reason:
          'die Maßnahme selbst bleibt trotzdem gespeichert – das Nein '
          'galt der Buchung, nicht der Fütterung',
    );
  });

  testWidgets('ohne Posten im Lager sagt die App, was fehlt', (tester) async {
    // Ohne diesen Hinweis käme nach dem Speichern gar nichts, und es sähe
    // aus, als könne die App den Verbrauch nicht mitführen.
    await oeffne(tester, mitFutter: false);
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await erfasse(tester, art: 'Fütterung', menge: '5');

    expect(find.text('Noch kein Posten im Lager'), findsOneWidget);
    expect(
      find.textContaining('Futter'),
      findsWidgets,
      reason: 'gesagt wird auch, welche Warengruppe fehlt',
    );
    await tippe(tester, find.widgetWithText(TextButton, 'Später'));
    await durchlaufen(tester);

    expect(
      await bewegungen(tester),
      isEmpty,
      reason: 'ohne Posten gibt es nichts zu buchen',
    );
  });

  testWidgets('eine Ernte bietet einen Eimer an', (tester) async {
    await oeffne(tester, mitFutter: false);
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await erfasse(tester, art: 'Honigernte', menge: '12');

    expect(
      find.text('Eimer anlegen?'),
      findsOneWidget,
      reason: 'geernteter Honig gehört in einen Eimer, nicht ins Nichts',
    );
    expect(
      find.textContaining('12 kg geerntet'),
      findsOneWidget,
      reason: 'die Menge steht in der Frage – sie wird nicht neu getippt',
    );

    await tippe(tester, find.widgetWithText(TextButton, 'Nein'));
    await durchlaufen(tester);

    late List<Map<String, Object?>> eimer;
    await tester.runAsync(() async {
      eimer = await db.query('honey_buckets');
    });
    expect(eimer, isEmpty, reason: 'ein Nein legt keinen Eimer an');
  });

  testWidgets('ein Zusetzen zieht die Königin am Volk nach', (tester) async {
    await oeffne(
      tester,
      mitFutter: false,
      jahrgangAmVolk: 2024,
      herkunftAmVolk: 'Eigenzucht',
    );
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await tippe(tester, find.widgetWithText(ChoiceChip, 'Königin'));
    await tippe(tester, find.widgetWithText(ChoiceChip, 'zugesetzt'));

    final jahrgang = find.widgetWithText(TextField, 'Jahrgang');
    await tester.ensureVisible(jahrgang);
    await tester.pumpAndSettle();
    await tester.enterText(jahrgang, '2026');
    await tester.pumpAndSettle();

    await tippe(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
    await durchlaufen(tester);

    expect(find.text('Königin am Volk nachziehen?'), findsOneWidget);
    expect(
      find.textContaining('Jahrgang 2024'),
      findsOneWidget,
      reason:
          'erst steht da, was am Volk heute steht – überschrieben wird '
          'nichts, ohne dass man es gesehen hat',
    );

    await tippe(tester, find.widgetWithText(ElevatedButton, 'Nachziehen'));
    await durchlaufen(tester);

    final zeile = await volk(tester);
    expect(zeile['queen_year'], 2026);
    expect(
      zeile['queen_origin'],
      'Eigenzucht',
      reason: 'die Herkunft stand nicht neu da und bleibt, wie sie war',
    );
  });

  testWidgets('steht es am Volk schon so da, kommt keine Frage', (
    tester,
  ) async {
    // Eine Rückfrage ohne Anlass ist schlimmer als keine: Wer sie zweimal
    // umsonst bekommt, tippt sie beim dritten Mal weg, ohne zu lesen.
    await oeffne(
      tester,
      mitFutter: false,
      jahrgangAmVolk: 2026,
      herkunftAmVolk: 'Eigenzucht',
    );
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await tippe(tester, find.widgetWithText(ChoiceChip, 'Königin'));
    await tippe(tester, find.widgetWithText(ChoiceChip, 'zugesetzt'));

    final jahrgang = find.widgetWithText(TextField, 'Jahrgang');
    await tester.ensureVisible(jahrgang);
    await tester.pumpAndSettle();
    await tester.enterText(jahrgang, '2026');
    await tester.pumpAndSettle();

    await tippe(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
    await durchlaufen(tester);

    expect(
      find.text('Königin am Volk nachziehen?'),
      findsNothing,
      reason:
          'am Volk steht derselbe Jahrgang schon – da gibt es nichts '
          'nachzuziehen',
    );
    late List<Map<String, Object?>> massnahmen;
    await tester.runAsync(() async {
      massnahmen = await db.query('hive_actions');
    });
    expect(
      massnahmen,
      hasLength(1),
      reason: 'gespeichert wird die Maßnahme trotzdem',
    );
  });

  testWidgets('wer so lassen antippt, behält die alte Königin am Volk', (
    tester,
  ) async {
    await oeffne(
      tester,
      mitFutter: false,
      jahrgangAmVolk: 2024,
      herkunftAmVolk: 'Eigenzucht',
    );
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await tippe(tester, find.widgetWithText(ChoiceChip, 'Königin'));
    await tippe(tester, find.widgetWithText(ChoiceChip, 'zugesetzt'));

    final jahrgang = find.widgetWithText(TextField, 'Jahrgang');
    await tester.ensureVisible(jahrgang);
    await tester.pumpAndSettle();
    await tester.enterText(jahrgang, '2026');
    await tester.pumpAndSettle();

    await tippe(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
    await durchlaufen(tester);
    await wartenAuf(tester, find.text('Königin am Volk nachziehen?'));
    await tippe(tester, find.widgetWithText(TextButton, 'Nein, so lassen'));
    await durchlaufen(tester);

    final zeile = await volk(tester);
    expect(
      zeile['queen_year'],
      2024,
      reason:
          'am Volk steht die Königin, mit der gerechnet wird – ein Nein '
          'muss sie stehen lassen',
    );
    late List<Map<String, Object?>> massnahmen;
    await tester.runAsync(() async {
      massnahmen = await db.query('hive_actions');
    });
    expect(
      massnahmen.single['queen_step'],
      QueenSteps.introduced,
      reason: 'an der Maßnahme steht das Zusetzen trotzdem',
    );
  });
}
