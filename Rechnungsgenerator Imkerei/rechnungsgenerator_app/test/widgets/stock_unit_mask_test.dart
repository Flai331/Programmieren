import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_item_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Einheit in der Postenmaske: vorgeschlagen, antippbar, überschreibbar.
///
/// Der Anlass stand als „24 l" an einem Glas Blütenhonig auf dem Bildschirm.
/// Darum wird hier nicht nur geprüft, was in der Maske steht, sondern auch,
/// was am Ende in der Datenbank landet.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  /// Eine leere Datenbank, auf Wunsch mit einem vorhandenen Posten.
  Future<void> seede({StockItemModel? posten}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 13));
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
    if (posten != null) await datenbank.insertStockItem(posten);
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die mit
  /// echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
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

  /// Öffnet die Postenmaske.
  ///
  /// Das Fenster ist viel größer als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt: die Warengruppen-Chips liefen sonst über,
  /// obwohl sie auf dem Gerät passen. Wie die Maske auf dem Handy aussieht,
  /// sagt dieser Test darum nicht.
  Future<void> oeffne(WidgetTester tester, {String? itemId}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Lager')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => StockItemScreen(itemId: itemId),
    ));
    await wartenAuf(tester, find.text('Warengruppe'), warum: 'die Maske');
  }

  /// Was im Feld „Einheit" steht.
  String einheit(WidgetTester tester) => tester
      .widget<TextField>(find.widgetWithText(TextField, 'Einheit'))
      .controller!
      .text;

  Future<void> tippe(WidgetTester tester, String text) async {
    await tester.tap(find.widgetWithText(ChoiceChip, text));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('die Glasgröße macht aus Kilo Stück', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Honig');
    expect(einheit(tester), 'kg',
        reason: 'ohne Glasgröße ist es Honig im Eimer');

    await tippe(tester, '500 g');
    expect(einheit(tester), 'Stk',
        reason: 'der gemeldete Fall: 24 Gläser, nicht 24 l');

    await tippe(tester, 'kein Glas (Eimer, Hobbock)');
    expect(einheit(tester), 'kg', reason: 'und zurück');
  });

  testWidgets('jede Warengruppe bringt ihre Einheit mit', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Futter');
    expect(einheit(tester), 'kg');

    await tippe(tester, 'Behandlungsmittel');
    expect(einheit(tester), 'ml');

    await tippe(tester, 'Mittelwände');
    expect(einheit(tester), 'kg', reason: 'Mittelwände werden gewogen');

    await tippe(tester, 'Waben & Rähmchen');
    expect(einheit(tester), 'Stk', reason: 'Rähmchen werden gezählt');
  });

  testWidgets('Leergut bleibt Stück, auch mit Glasgröße', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Gläser (Leergut)');
    expect(einheit(tester), 'Stk');
    await tippe(tester, '500 g');
    expect(einheit(tester), 'Stk',
        reason: 'die Größe sagt, wofür das Glas ist – nicht wieviel');
  });

  testWidgets('Selbstgeschriebenes bleibt stehen', (tester) async {
    // Wer „Eimer" eingetragen hat, soll es wiederfinden. Eine Vorgabe, die
    // sich darüberschreibt, nimmt dem Freitextfeld seinen Sinn.
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Honig');
    await tester.enterText(find.widgetWithText(TextField, 'Einheit'), 'Eimer');
    await tester.pump(const Duration(milliseconds: 400));

    await tippe(tester, '500 g');
    expect(einheit(tester), 'Eimer');
    await tippe(tester, 'Futter');
    expect(einheit(tester), 'Eimer');
  });

  testWidgets('die Knöpfe setzen die Einheit', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Honig');
    await tippe(tester, 'g');
    expect(einheit(tester), 'g',
        reason: 'antippbar – damit man „g" nicht tippen muss');
  });

  testWidgets('gespeichert wird, was in der Maske steht', (tester) async {
    // Der Weg bis in die Datenbank: eine Maske, die „Stk" zeigt und „l"
    // speichert, hätte den gemeldeten Fehler nicht behoben.
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'Name'), 'Blütenhonig');
    await tippe(tester, 'Honig');
    await tippe(tester, '500 g');
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));
    await wartenAuf(tester, find.text('✓ Posten gespeichert'),
        warum: 'die Bestätigung');

    final gespeichert = await tester.runAsync(datenbank.getAllStockItems);
    expect(gespeichert!.single.name, 'Blütenhonig');
    expect(gespeichert.single.unit, 'Stk');
    expect(gespeichert.single.jarSizeG, 500);
  });

  testWidgets('ein vorhandener Posten behält seine Einheit', (tester) async {
    // Die Maske ist kein Ort, an dem bestehende Daten stillschweigend
    // umgeschrieben werden – das macht einmalig die Migration.
    await tester.runAsync(() => seede(
        posten: StockItemModel(
          id: 'alt-1',
          name: 'Blütenhonig',
          category: StockCategories.honey,
          unit: 'Gläser',
          jarSizeG: 500,
          createdAt: DateTime(2026, 1, 1),
        )));
    await oeffne(tester, itemId: 'alt-1');

    expect(einheit(tester), 'Gläser');
  });
}
