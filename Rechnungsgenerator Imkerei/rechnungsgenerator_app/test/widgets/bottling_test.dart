import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Abfüll-Dialog: was dasteht, wird gebucht.
///
/// Das ist der eigentliche Beweis dieses Umbaus. Die Liste im Dialog und die
/// Zeilen in `stock_movements` kommen aus derselben Rechnung
/// ([HoneyService.planBookings]) – dieser Test hält sie gegeneinander, damit
/// sie nicht auseinanderlaufen können. Zwei getrennte Rechnungen, eine fürs
/// Anzeigen und eine fürs Buchen, wären genau die Art Fehler, die niemand
/// bemerkt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  StockItemModel posten({
    required String id,
    required String name,
    required String gruppe,
    String? sorte,
    int? groesse,
  }) =>
      StockItemModel(
        id: id,
        name: name,
        category: gruppe,
        unit: 'Stk',
        variety: sorte,
        jarSizeG: groesse,
        createdAt: DateTime(2026, 3, 1),
      );

  /// Ein Eimer Sommerblüte mit 60 kg, das Lager dazu und die Vorgabe für
  /// 500 g. [mitEtikett] false lässt den Etiketten-Posten weg – so entsteht
  /// die Lücke, über die der Dialog reden muss.
  Future<Database> seede({bool mitEtikett = true}) async {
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
      bucketSizeKg: 60,
      filledKg: 60,
      waterContent: 17.2,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 7, 14, 18),
    ));

    await datenbank.insertStockItem(posten(
        id: 'glas-so-500',
        name: 'Sommerblüte 500 g',
        gruppe: StockCategories.honey,
        sorte: HoneyVarieties.summer,
        groesse: 500));
    await datenbank.insertStockItem(posten(
        id: 'leer-500',
        name: 'Leergläser 500 g',
        gruppe: StockCategories.jars,
        groesse: 500));
    if (mitEtikett) {
      await datenbank.insertStockItem(posten(
          id: 'et-so-500',
          name: 'Etikett Sommerblüte 500 g',
          gruppe: StockCategories.labels,
          sorte: HoneyVarieties.summer,
          groesse: 500));
    }
    await datenbank.insertStockItem(posten(
        id: 'vs-500',
        name: 'Gewährverschluss 500 g',
        gruppe: StockCategories.seals,
        groesse: 500));

    await datenbank.replaceBookingRules(
        BookingActions.bottling, 500, HoneyService.suggestedRules(500));
    // Eine zweite Vorgabe, die hier nichts zu suchen hat: abgefüllt werden
    // 500er. Stünden ihre Zeilen im Dialog, gälte die Vorgabe der falschen
    // Größe – und für 250 g gibt es nicht einen passenden Posten.
    await datenbank.replaceBookingRules(
        BookingActions.bottling, 250, HoneyService.suggestedRules(250));
    return db;
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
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

  /// Öffnet den Eimer mit dem Abfüll-Dialog, wie nach einer Code-Lesung.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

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

  testWidgets('die Liste im Dialog ist das, was im Lager landet',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    // 60 kg in 500-g-Gläser: 120 Gläser, und je Glas eine Zeile der Vorgabe.
    expect(find.text('Sommerblüte 500 g'), findsOneWidget);
    expect(find.text('Leergläser 500 g'), findsOneWidget);
    expect(find.text('Etikett Sommerblüte 500 g'), findsOneWidget);
    expect(find.text('Gewährverschluss 500 g'), findsOneWidget);
    expect(find.text('+ 120'), findsOneWidget, reason: 'die gefüllten Gläser');
    expect(find.text('− 120'), findsNWidgets(3),
        reason: 'Leergut, Etikett, Verschluss');
    expect(find.textContaining('⚠'), findsNothing,
        reason: 'alles da, nichts zu melden');

    await tester.tap(find.widgetWithText(ElevatedButton, '120 Gläser'));
    await wartenAuf(tester, find.textContaining('Gläser im Lager'),
        warum: 'die Rückmeldung nach dem Buchen');

    final reihen = await tester
        .runAsync(() => db.query('stock_movements', orderBy: 'created_at'));
    final gebucht = {
      for (final r in reihen!) r['item_id'] as String: r['quantity'] as num
    };
    expect(gebucht, {
      'glas-so-500': 120,
      'leer-500': -120,
      'et-so-500': -120,
      'vs-500': -120,
    }, reason: 'genau die vier Zeilen aus der Liste, mit ihrem Vorzeichen');
  });

  testWidgets('ein fehlender Posten steht mit Hinweis da und wird nicht '
      'gebucht', (tester) async {
    final db = await tester.runAsync(() => seede(mitEtikett: false))
        as Database;
    await oeffne(tester);

    expect(find.textContaining('⚠'), findsOneWidget);
    expect(find.textContaining('fehlt im Lager'), findsOneWidget);
    expect(find.text('anlegen'), findsOneWidget,
        reason: 'der Weg aus der Lücke heraus muss im Dialog stehen');
    expect(find.text('Etiketten 500 g'), findsOneWidget,
        reason: 'der Dialog muss sagen, *welches* Etikett fehlt – und die '
            'Vorgabe sucht es über die Größe, nicht über die Sorte');
    expect(find.text('− 120'), findsNWidgets(3),
        reason: 'die fehlende Zeile steht mit ihrer Menge da, nicht als 0');

    await tester.tap(find.widgetWithText(ElevatedButton, '120 Gläser'));
    await wartenAuf(tester, find.textContaining('Gläser im Lager'),
        warum: 'die Rückmeldung nach dem Buchen');

    final reihen = await tester.runAsync(() => db.query('stock_movements'));
    expect(reihen, hasLength(3));
    expect(reihen!.map((r) => r['item_id']), isNot(contains('et-so-500')));
    expect(
        reihen.map((r) => r['item_id']),
        containsAll(<String>['glas-so-500', 'leer-500', 'vs-500']),
        reason: 'die übrigen Zeilen werden trotz der Lücke gebucht');
  });

  testWidgets('„anlegen" öffnet den Posten mit genau dem, wonach gesucht '
      'wurde', (tester) async {
    await tester.runAsync(() => seede(mitEtikett: false));
    await oeffne(tester);

    await tester.tap(find.text('anlegen'));
    await wartenAuf(tester, find.text('Welches Etikett?'),
        warum: 'der Lagerposten-Editor für ein Etikett');

    // Der Name steht schon im Feld – Warengruppe und Größe kommen aus der
    // Lücke und müssen nicht noch einmal eingetippt werden. Gesucht wird im
    // Feld und nicht im Bildschirm, weil derselbe Satz auch unter dem
    // Editor im Abfüll-Dialog stehen bleibt.
    expect(find.widgetWithText(TextField, 'Etiketten 500 g'), findsOneWidget);

    // Und sie sind wirklich gesetzt, nicht nur in den Namen geschrieben.
    final gewaehlt = tester
        .widgetList<ChoiceChip>(find.byType(ChoiceChip))
        .where((c) => c.selected)
        .map((c) => (c.label as Text).data)
        .toList();
    expect(gewaehlt, containsAll(<String>['Etiketten', '500 g']),
        reason: 'Warengruppe und Füllgewicht kommen aus der Lücke');
    expect(gewaehlt, isNot(contains('Sommerblüte')),
        reason: 'die Vorgabe sucht das Etikett ohne Sorte – ein Posten mit '
            'Sorte wäre eine Falle: er würde beim nächsten Honig nicht '
            'mehr gefunden. Wer Sortenetiketten führt, setzt den Haken '
            '„Sorte aus dem Vorgang übernehmen", und dann steht die Sorte '
            'auch hier.');
  });
}
