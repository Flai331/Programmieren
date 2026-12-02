import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Haken „Eimer ist leer" im Abfüll-Dialog.
///
/// Sein Fall: 25 kg eingewogen, 48 Gläser zu 500 g heraus – das sind 24 kg.
/// Das fehlende Kilo ist Tara (der Eimer wurde mitgewogen) und die
/// Rückstellprobe. Der Eimer ist leer, und „abgefüllt" soll bei 24 kg
/// bleiben.
///
/// Geprüft wird hier, was er in der Hand hat: Ist der Haken vorbelegt, wenn
/// nur ein Kilo fehlt? Bleibt er weg, wenn der halbe Eimer noch voll ist?
/// Und bleibt die Wahl stehen, die er selbst getroffen hat?
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<Database> seede({double filledKg = 25}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 11));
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
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 7, 14, 18),
    ));

    await datenbank.insertStockItem(StockItemModel(
      id: 'glas-so-500',
      name: '',
      category: StockCategories.honey,
      unit: 'Stk',
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    ));
    await datenbank.replaceBookingRules(
        BookingActions.bottling, 500, HoneyService.suggestedRules(500));
    return db;
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Wartet, bis etwas weg ist. Die zweite Rückmeldung kann nicht abgewartet
  /// werden: Meldungen stehen in einer Schlange, und die erste hält den
  /// Platz länger, als ein Test pumpt.
  Future<void> wartenBisWeg(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isEmpty) return;
    }
    fail('nicht verschwunden: ${warum ?? finder.toString()}');
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 2000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // Ein eigener Schlüssel je Aufruf: ein geteilter NavigatorState über
    // mehrere Tests hinweg trägt den Baum des vorigen mit sich.
    final schluessel = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Honiglager')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) =>
          const HoneyBucketScreen(bucketId: 'b1', startBottling: true),
    ));
    await wartenAuf(tester, find.text('Gebucht wird'),
        warum: 'die Buchungsliste im Abfüll-Dialog');
  }

  /// Gläser eintippen – damit wird die kg-Seite gerechnet, so wie er es
  /// macht: gezählt wird, was wirklich im Regal steht.
  Future<void> tippeGlaeser(WidgetTester tester, String anzahl) async {
    await tester.enterText(
        find.widgetWithText(TextField, 'Gläser'), anzahl);
    await tester.pump();
  }

  bool? hakenStand(WidgetTester tester) {
    final haken = find.byType(CheckboxListTile);
    if (haken.evaluate().isEmpty) return null;
    return tester.widget<CheckboxListTile>(haken).value;
  }

  testWidgets('ein Kilo Rest: der Haken steht da und ist gesetzt',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    // Von Haus aus stehen die ganzen 25 kg im Feld – dann bleibt kein Rest,
    // und es gibt nichts zu entscheiden.
    expect(hakenStand(tester), isNull,
        reason: 'ohne Rest hat der Haken nichts zu sagen');

    await tippeGlaeser(tester, '48');

    expect(hakenStand(tester), isTrue,
        reason: 'ein Kilo sieht nach Tara und Rückstellprobe aus');
    expect(find.textContaining('1 kg bleiben'), findsOneWidget);
    expect(find.textContaining('Tara und Rückstellprobe'), findsOneWidget);
  });

  testWidgets('der halb abgefüllte Eimer wird nicht leer gebucht',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippeGlaeser(tester, '24');

    // 13 kg sind kein Tara-Rest. Der Haken steht da – er ist ja zu haben –,
    // aber gesetzt ist er nicht.
    expect(hakenStand(tester), isFalse);
    expect(find.textContaining('13 kg bleiben'), findsOneWidget);
  });

  testWidgets('die eigene Wahl bleibt stehen, auch wenn sich die Zahlen '
      'noch ändern', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippeGlaeser(tester, '48');
    expect(hakenStand(tester), isTrue);

    // Er nimmt den Haken weg – es war doch nur die halbe Abfüllung.
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(hakenStand(tester), isFalse);

    // Und tippt die Zahl noch einmal um. Der Haken darf jetzt nicht von
    // selbst zurückspringen: ein Haken, der unter den Händen wegspringt,
    // bucht irgendwann einen halben Eimer leer.
    await tippeGlaeser(tester, '46');
    expect(hakenStand(tester), isFalse);
    expect(find.textContaining('2 kg bleiben'), findsOneWidget);
  });

  testWidgets('gebucht wird der Rest, und der Eimer ist leer', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    await tippeGlaeser(tester, '48');
    expect(hakenStand(tester), isTrue);

    await tester.tap(find.widgetWithText(ElevatedButton, '48 Gläser'));
    await wartenAuf(tester, find.textContaining('Gläser im Lager'),
        warum: 'die Rückmeldung nach dem Buchen');

    final zeilen = await tester.runAsync(() => db.query('honey_bucket_events',
        where: 'kind IN (?, ?)',
        whereArgs: [HoneyEventKinds.bottling, HoneyEventKinds.remainder]));
    final jeArt = {
      for (final r in zeilen!) r['kind'] as String: r['removed_kg'] as num
    };
    expect(jeArt, {
      HoneyEventKinds.bottling: 24.0,
      HoneyEventKinds.remainder: 1.0,
    }, reason: '24 kg in Gläsern, ein Kilo Tara – getrennt gebucht');

    final eimer = await tester.runAsync(() => db.query('honey_buckets'));
    expect(eimer!.single['state'], HoneyStates.empty);

    // Die Rückmeldung sagt es auch: sonst stünde er vor einem Eimer, von
    // dem er nicht weiß, ob er noch im Keller wartet.
    expect(find.textContaining('Eimer leer'), findsOneWidget);
  });

  testWidgets('ohne Haken bleibt der Eimer stehen', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    await tippeGlaeser(tester, '24');
    expect(hakenStand(tester), isFalse);

    await tester.tap(find.widgetWithText(ElevatedButton, '24 Gläser'));
    await wartenAuf(tester, find.textContaining('Gläser im Lager'),
        warum: 'die Rückmeldung nach dem Buchen');

    final rest = await tester.runAsync(() => db.query('honey_bucket_events',
        where: 'kind = ?', whereArgs: [HoneyEventKinds.remainder]));
    expect(rest, isEmpty);
    final eimer = await tester.runAsync(() => db.query('honey_buckets'));
    expect(eimer!.single['state'], HoneyStates.readyToBottle);
  });

  testWidgets('Rückgängig im Verlauf gibt die Kilo zurück', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    await tippeGlaeser(tester, '48');
    await tester.tap(find.widgetWithText(ElevatedButton, '48 Gläser'));
    await wartenAuf(tester, find.textContaining('Gläser im Lager'),
        warum: 'die Rückmeldung nach dem Buchen');

    // Die Abfüllzeile steht im Verlauf, mit ihrem ⋮. Gesucht wird das ⋮ in
    // genau dieser Zeile: über der Abfüllung liegen der Rest und das „leer",
    // und die tragen dasselbe Symbol.
    await wartenAuf(tester, find.text('48 Gläser · 24 kg'),
        warum: 'die Abfüllung im Verlauf');
    final abfuellzeile = find
        .ancestor(of: find.text('48 Gläser · 24 kg'), matching: find.byType(Row))
        .first;
    await tester.tap(find.descendant(
        of: abfuellzeile, matching: find.byIcon(Icons.more_vert)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rückgängig'));
    await tester.pump();

    // Die Rückfrage sagt vorher, was passiert – und listet die Lagerzeile,
    // die mitgeht.
    await wartenAuf(tester, find.textContaining('24 kg kommen zurück'),
        warum: 'der Satz in der Rückfrage');
    expect(find.text('Diese Lagerbuchungen mit zurücknehmen'), findsOneWidget);
    expect(find.textContaining('Honig Sommerblüte 500 g'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Zurücknehmen'));
    await wartenBisWeg(tester, find.text('48 Gläser · 24 kg'),
        warum: 'die Abfüllzeile nach dem Rückgängig');

    final zeilen = await tester.runAsync(() => db.query('stock_movements'));
    expect(zeilen, isEmpty, reason: 'die Gläser sind wieder aus dem Lager');
    final ereignisse = await tester.runAsync(() => db.query(
        'honey_bucket_events',
        where: 'kind = ?',
        whereArgs: [HoneyEventKinds.bottling]));
    expect(ereignisse, isEmpty);
  });

  testWidgets('nachträglich: der Knopf am Eimer bucht den Rest weg',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    // Erst abfüllen, ohne den Haken.
    await tippeGlaeser(tester, '48');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, '48 Gläser'));
    await wartenAuf(tester, find.textContaining('Gläser im Lager'),
        warum: 'die Rückmeldung nach dem Buchen');

    // Jetzt steht der Eimer mit einem Kilo da – und trägt den Griff.
    await wartenAuf(tester, find.text('Eimer ist leer'),
        warum: 'der Knopf an der Mengen-Karte');
    await tester.tap(find.text('Eimer ist leer'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Leer buchen'));
    // Der Knopf verschwindet, sobald nichts mehr drin ist – daran ist zu
    // sehen, dass gebucht und neu geladen wurde.
    await wartenBisWeg(tester, find.text('Eimer ist leer'),
        warum: 'der Knopf nach dem Leerbuchen');

    final eimer = await tester.runAsync(() => db.query('honey_buckets'));
    expect(eimer!.single['state'], HoneyStates.empty);
    final rest = await tester.runAsync(() => db.query('honey_bucket_events',
        where: 'kind = ?', whereArgs: [HoneyEventKinds.remainder]));
    expect(rest!.single['removed_kg'], 1.0);
  });
}
