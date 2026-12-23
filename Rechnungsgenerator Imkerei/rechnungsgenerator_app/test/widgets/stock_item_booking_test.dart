import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_item_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Zugang, Abgang und Inventur am Lagerposten – angetippt, nicht gerechnet.
///
/// Der Bestand eines Postens wird **nie** gespeichert: Er ist die Summe
/// seiner Buchungen. Darum entscheidet dieser Bildschirm über jede Zahl im
/// Lager, und bis Build 100 prüfte ihn kein Test, der etwas antippt — er
/// stand bei 53 % und 424 ungedeckten Zeilen.
///
/// Geprüft wird das, was am Posten falsch werden kann: das **Vorzeichen**
/// (ein Abgang, der zubucht, fiele erst beim Zählen im Regal auf), der
/// **Grund** (ohne ihn hat eine Zahl keine Herkunft), die **Differenz** bei
/// der Inventur und dass eine leere Menge **nichts** bucht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  Future<void> saeePosten() async {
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

    // Ein Posten ohne jede Buchung: Der Bestand steht bei null, und jede
    // Zahl, die der Test danach sieht, kommt aus dem, was er antippt.
    await datenbank.insertStockItem(
      StockItemModel(
        id: 'lager-1',
        name: 'Glas 500 g',
        category: StockCategories.jars,
        unit: 'Stk',
        createdAt: DateTime(2026, 3, 1),
      ),
    );
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(saeePosten);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Lager')),
      ),
    );
    schluessel.currentState!.push(
      MaterialPageRoute(
        builder: (_) => const StockItemScreen(itemId: 'lager-1'),
      ),
    );
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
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

  /// Lässt die Datenbank arbeiten, ohne auf etwas Bestimmtes zu warten.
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

  /// Buchen: den Knopf unten antippen, die Menge eintragen, abschicken.
  ///
  /// Der Knopf im Dialog heißt genauso wie der, der ihn geöffnet hat
  /// („Zugang“/„Abgang“), darum wird er über den Dialog gesucht.
  Future<void> buche(
    WidgetTester tester, {
    required bool zugang,
    required String menge,
  }) async {
    final wort = zugang ? 'Zugang' : 'Abgang';
    await tippe(tester, find.widgetWithText(OutlinedButton, wort));
    await wartenAuf(
      tester,
      find.text('$wort buchen'),
      warum: 'die Überschrift des Buchungsdialogs',
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Menge').first,
      menge,
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, wort),
      ),
    );
    await durchlaufen(tester);
  }

  Future<List<Map<String, Object?>>> bewegungen(WidgetTester tester) async {
    late List<Map<String, Object?>> zeilen;
    await tester.runAsync(() async {
      zeilen = await db.query('stock_movements', orderBy: 'created_at');
    });
    return zeilen;
  }

  double summe(List<Map<String, Object?>> zeilen) => zeilen.fold(
    0.0,
    (s, z) => s + ((z['quantity'] as num?)?.toDouble() ?? 0),
  );

  testWidgets('ein Zugang bucht zu, ein Abgang bucht ab', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('Glas 500 g'), warum: 'der Posten');

    await buche(tester, zugang: true, menge: '24');
    await buche(tester, zugang: false, menge: '6');

    final zeilen = await bewegungen(tester);
    expect(zeilen, hasLength(2), reason: 'zwei Buchungen, nicht mehr');
    expect(
      (zeilen.first['quantity'] as num).toDouble(),
      24,
      reason: 'der Zugang steht mit positivem Vorzeichen da',
    );
    expect(
      (zeilen.last['quantity'] as num).toDouble(),
      -6,
      reason:
          'der Abgang mit negativem – das Vorzeichen trägt die '
          'Richtung, nicht der Grund',
    );
    expect(
      summe(zeilen),
      18,
      reason:
          'der Bestand ist die Summe der Buchungen und wird nirgends '
          'gespeichert',
    );
    expect(
      zeilen.first['reason'],
      StockReasons.purchase,
      reason: 'ohne Grund hätte die Zahl keine Herkunft',
    );
    expect(zeilen.last['reason'], StockReasons.consumption);
  });

  testWidgets('die Inventur bucht die Differenz, nicht den gezählten Stand', (
    tester,
  ) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('Glas 500 g'));

    await buche(tester, zugang: true, menge: '24');

    // Nebeneinander trägt die Inventur nur ihr Zeichen, untereinander
    // auch ihre Beschriftung – angetippt wird, was gerade dasteht.
    await tippe(tester, find.byTooltip('Inventur'));
    await wartenAuf(
      tester,
      find.text('Inventur'),
      warum: 'die Überschrift des Inventur-Dialogs',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Gezählt').first,
      '20',
    );
    await tester.pumpAndSettle();
    await tippe(tester, find.widgetWithText(ElevatedButton, 'Übernehmen'));
    await durchlaufen(tester);

    final zeilen = await bewegungen(tester);
    expect(
      zeilen,
      hasLength(2),
      reason:
          'der Zugang bleibt stehen – der alte Bestand muss '
          'nachvollziehbar bleiben',
    );
    expect(
      (zeilen.last['quantity'] as num).toDouble(),
      -4,
      reason: 'gebucht wird die Differenz von 24 auf 20, nicht die 20',
    );
    expect(zeilen.last['reason'], StockReasons.correction);
    expect(summe(zeilen), 20, reason: 'danach stehen 20 im Regal');
  });

  testWidgets('ohne Menge wird nichts gebucht', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('Glas 500 g'));

    await tippe(tester, find.widgetWithText(OutlinedButton, 'Zugang'));
    await wartenAuf(tester, find.text('Zugang buchen'));
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Zugang'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Bitte eine Menge größer 0 eingeben'),
      findsOneWidget,
      reason: 'statt still nichts zu tun, wird gesagt, was fehlt',
    );
    expect(
      find.text('Zugang buchen'),
      findsOneWidget,
      reason:
          'der Dialog bleibt offen, damit die Menge nachgetragen '
          'werden kann',
    );

    await durchlaufen(tester, 10);
    expect(
      await bewegungen(tester),
      isEmpty,
      reason: 'eine Buchung über null wäre eine Zeile ohne Inhalt',
    );
  });
}
