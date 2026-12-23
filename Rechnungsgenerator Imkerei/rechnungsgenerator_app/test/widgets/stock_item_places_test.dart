import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_item_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// Die Orte eines Lagerpostens – umlagern, verorten, wegnehmen.
///
/// Seit Build 64 hat **jeder Ort seinen eigenen Bestand**, und der Posten
/// insgesamt ist deren Summe. Umlagern heißt darum **tragen**: zwei
/// Buchungen über dieselbe Menge mit derselben Kennung – ein Abgang hier,
/// ein Zugang dort. Geht eine der beiden Hälften verloren, verschwindet
/// Material, das noch im Regal liegt.
///
/// Geprüft wird, was dabei falsch werden kann:
/// * beide Hälften da, gleiche Kennung, Gesamtbestand unverändert;
/// * mehr wegtragen, als am Ort liegt, wird abgewiesen;
/// * „Verorten“ ist dasselbe von **nirgends** an einen Ort;
/// * ohne Ziel bleibt der Knopf gesperrt – ein geratenes Ziel schriebe
///   Material an einen Ort, an dem es nicht liegt;
/// * einen Ort wegnehmen geht erst, wenn dort nichts mehr liegt;
/// * der Mindestbestand **am Ort** sagt, wo nachgelegt werden muss.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  /// Ein Posten, Orte und ein Bestand.
  ///
  /// [imKeller] liegt am Ort „Keller“, [ohneOrt] ist, was ohne Ort gebucht
  /// wurde – der Bestand aus der Zeit vor Build 64. [zweiterOrt] legt die
  /// „Scheune“ mit an; ohne sie gibt es kein Ziel zum Umlagern.
  Future<void> saee({
    double imKeller = 200,
    double ohneOrt = 0,
    double? mindestens,
    bool zweiterOrt = true,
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

    final orte = PlaceService(datenbank);
    await orte.create(name: 'Keller');
    if (zweiterOrt) await orte.create(name: 'Scheune');

    await datenbank.insertStockItem(
      StockItemModel(
        id: 'lager-1',
        name: 'Glas 500 g',
        category: StockCategories.jars,
        unit: 'Stk',
        createdAt: DateTime(2026, 3, 1),
      ),
    );
    await datenbank.insertStockItemPlace(
      StockItemPlaceModel(
        id: 'po-1',
        itemId: 'lager-1',
        place: 'Keller',
        minQuantity: mindestens,
        createdAt: DateTime(2026, 3, 1),
      ),
    );
    if (imKeller != 0) {
      await datenbank.insertStockMovement(
        StockMovementModel(
          id: const Uuid().v4(),
          itemId: 'lager-1',
          date: DateTime(2026, 3, 2),
          quantity: imKeller,
          reason: StockReasons.purchase,
          place: 'Keller',
          createdAt: DateTime(2026, 3, 2),
        ),
      );
    }
    if (ohneOrt != 0) {
      await datenbank.insertStockMovement(
        StockMovementModel(
          id: const Uuid().v4(),
          itemId: 'lager-1',
          date: DateTime(2026, 3, 3),
          quantity: ohneOrt,
          reason: StockReasons.purchase,
          createdAt: DateTime(2026, 3, 3),
        ),
      );
    }
  }

  Future<void> oeffne(
    WidgetTester tester, {
    double imKeller = 200,
    double ohneOrt = 0,
    double? mindestens,
    bool zweiterOrt = true,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(
      () => saee(
        imKeller: imKeller,
        ohneOrt: ohneOrt,
        mindestens: mindestens,
        zweiterOrt: zweiterOrt,
      ),
    );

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

  /// Den Bildschirm aufmachen und abwarten, bis der Posten dasteht.
  Future<void> bereit(
    WidgetTester tester, {
    double imKeller = 200,
    double ohneOrt = 0,
    double? mindestens,
    bool zweiterOrt = true,
  }) async {
    await oeffne(
      tester,
      imKeller: imKeller,
      ohneOrt: ohneOrt,
      mindestens: mindestens,
      zweiterOrt: zweiterOrt,
    );
    await wartenAuf(tester, find.text('Keller'), warum: 'die Zeile des Ortes');
    await durchlaufen(tester, 20);
  }

  /// Das Menü an der Kellerzeile aufklappen und einen Punkt wählen.
  Future<void> ausDemOrtsmenue(WidgetTester tester, String punkt) async {
    await tippe(tester, find.byTooltip('Ort').first);
    await wartenAuf(tester, find.text(punkt), warum: 'der Menüpunkt „$punkt“');
    await tippe(tester, find.text(punkt));
  }

  /// Den Umlagern-Dialog ausfüllen und abschicken.
  Future<void> umlagern(
    WidgetTester tester, {
    required String menge,
    String? nach,
  }) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Menge').first,
      menge,
    );
    await tester.pumpAndSettle();
    if (nach != null) {
      await tippe(tester, find.byType(DropdownButtonFormField<String?>));
      await tippe(tester, find.text(nach).last);
    }
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Umlagern'),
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

  testWidgets('umlagern bucht beide Hälften mit derselben Kennung', (
    tester,
  ) async {
    await bereit(tester);

    await ausDemOrtsmenue(tester, 'Umlagern');
    await wartenAuf(tester, find.text('Umlagern'), warum: 'der Dialog');
    await umlagern(tester, menge: '50', nach: 'Scheune');

    final zeilen = await bewegungen(tester);
    expect(zeilen, hasLength(3), reason: 'die Saat plus zwei Hälften');
    final umlagerungen = zeilen
        .where((z) => z['reason'] == StockReasons.transfer)
        .toList();
    expect(umlagerungen, hasLength(2), reason: 'Abgang hier, Zugang dort');
    expect(
      umlagerungen.first['transfer_id'],
      umlagerungen.last['transfer_id'],
      reason:
          'dieselbe Kennung – sonst ließe sich die Umlagerung nicht '
          'als ein Vorgang zurücknehmen',
    );
    expect(umlagerungen.first['transfer_id'], isNotNull);

    final abgang = umlagerungen.firstWhere((z) => (z['quantity'] as num) < 0);
    final zugang = umlagerungen.firstWhere((z) => (z['quantity'] as num) > 0);
    expect(abgang['place'], 'Keller');
    expect((abgang['quantity'] as num).toDouble(), -50);
    expect(zugang['place'], 'Scheune');
    expect((zugang['quantity'] as num).toDouble(), 50);
    expect(
      summe(zeilen),
      200,
      reason: 'umlagern verschiebt, es schafft nichts und vernichtet nichts',
    );
  });

  testWidgets('mehr umlagern, als am Ort liegt, wird abgewiesen', (
    tester,
  ) async {
    await bereit(tester);

    await ausDemOrtsmenue(tester, 'Umlagern');
    await wartenAuf(tester, find.text('Umlagern'), warum: 'der Dialog');
    await umlagern(tester, menge: '500', nach: 'Scheune');

    expect(
      find.textContaining('liegen nur'),
      findsOneWidget,
      reason: 'die Absage nennt, wie viel wirklich dort liegt',
    );
    final zeilen = await bewegungen(tester);
    expect(
      zeilen,
      hasLength(1),
      reason: 'gebucht wird nichts – auch nicht die eine Hälfte, die ginge',
    );
  });

  testWidgets('ohne Ziel bleibt der Knopf gesperrt', (tester) async {
    await bereit(tester);

    await ausDemOrtsmenue(tester, 'Umlagern');
    await wartenAuf(tester, find.text('Umlagern'), warum: 'der Dialog');

    final knopf = tester.widget<ElevatedButton>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Umlagern'),
      ),
    );
    expect(
      knopf.onPressed,
      isNull,
      reason:
          'ein geratenes Ziel schriebe Material an einen Ort, an dem es '
          'nicht liegt',
    );
  });

  testWidgets('verorten trägt von nirgends an einen Ort', (tester) async {
    // Der Bestand aus der Zeit vor Build 64: 50 Stück ohne Ort.
    await bereit(tester, imKeller: 0, ohneOrt: 50);
    expect(find.text('ohne Ort'), findsOneWidget);

    await tippe(tester, find.text('Verorten'));
    await wartenAuf(tester, find.text('Umlagern'), warum: 'der Dialog');
    await umlagern(tester, menge: '50', nach: 'Keller');

    final zeilen = await bewegungen(tester);
    final umlagerungen = zeilen
        .where((z) => z['reason'] == StockReasons.transfer)
        .toList();
    expect(umlagerungen, hasLength(2));
    final abgang = umlagerungen.firstWhere((z) => (z['quantity'] as num) < 0);
    expect(
      abgang['place'],
      isNull,
      reason:
          'die Herkunft ist „nirgends“ – und das steht als null da, '
          'nicht als leerer Text',
    );
    expect(
      find.text('ohne Ort'),
      findsNothing,
      reason: 'nach dem Verorten liegt nichts mehr nirgends',
    );
  });

  testWidgets('einen Ort wegnehmen geht erst, wenn dort nichts mehr liegt', (
    tester,
  ) async {
    await bereit(tester);

    await ausDemOrtsmenue(tester, 'Ort wegnehmen');
    await wartenAuf(tester, find.text('Wegnehmen'), warum: 'die Rückfrage');
    await tippe(tester, find.text('Wegnehmen'));
    await durchlaufen(tester);

    expect(
      find.textContaining('liegen noch'),
      findsOneWidget,
      reason: 'erst umlagern oder ausbuchen, dann den Ort wegnehmen',
    );
    late List<Map<String, Object?>> orte;
    await tester.runAsync(() async {
      orte = await db.query('stock_item_places');
    });
    expect(orte, hasLength(1), reason: 'die Zeile des Ortes bleibt stehen');
  });

  testWidgets('der Mindestbestand am Ort sagt, wie viel fehlt', (tester) async {
    // Im Keller sollen 100 liegen, es liegen 60.
    await bereit(tester, imKeller: 60, mindestens: 100);

    expect(
      find.textContaining('es fehlen'),
      findsOneWidget,
      reason: 'unter dem Mindestbestand steht die Fehlmenge am Ort',
    );
    expect(
      find.textContaining('es fehlen 40'),
      findsOneWidget,
      reason: '100 sollen liegen, 60 liegen da',
    );
  });

  testWidgets('ohne zweiten Ort kommt eine Absage statt eines leeren Wählers', (
    tester,
  ) async {
    await bereit(tester, zweiterOrt: false);

    await ausDemOrtsmenue(tester, 'Umlagern');
    await durchlaufen(tester, 20);

    expect(
      find.textContaining('keinen anderen Ort'),
      findsOneWidget,
      reason: 'ein Wähler ohne Eintrag ist ein Knopf, der nichts tut',
    );
  });
}
