import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_item_screen.dart';
import 'package:beebrain/screens/stock_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Name eines Lagerpostens in der Maske: freiwillig, und sonst gerechnet.
///
/// Der Anlass, in seinen Worten: „Ich muss jedem Lagerposten ja einen Namen
/// geben, aber da ist Glas und 500 g genau der Name sowie Honigglas 500 g
/// auch."
///
/// Hier wird der Weg geprüft, den er wirklich geht: Maske öffnen, nichts in
/// das Namensfeld tippen, speichern – und danach in der Lagerliste
/// nachsehen, ob der Posten einen brauchbaren Namen trägt. Dazu der Chip
/// „ohne Sorte", über den er die Sortenetiketten loswird.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seede({List<StockItemModel> posten = const []}) async {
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
    for (final p in posten) {
      await datenbank.insertStockItem(p);
    }
  }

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

  /// Das Fenster ist viel größer als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt. Wie die Maske auf dem Gerät aussieht, sagt
  /// dieser Test darum nicht.
  void grossesFenster(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  /// Öffnet die Postenmaske.
  ///
  /// Der Navigator-Schlüssel entsteht je Aufruf neu: ein über die Tests
  /// geteilter trägt die Route des vorigen mit, und dann stehen zwei
  /// Schwebeknöpfe in einem Baum.
  Future<void> oeffne(WidgetTester tester, {String? itemId}) async {
    grossesFenster(tester);
    final schluessel = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Start')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => StockItemScreen(itemId: itemId),
    ));
    await wartenAuf(tester, find.text('Warengruppe'), warum: 'die Maske');
  }

  Future<void> oeffneLager(WidgetTester tester) async {
    grossesFenster(tester);
    await tester.pumpWidget(const MaterialApp(home: StockScreen()));
    await wartenAuf(tester, find.text('Lager'), warum: 'das Lager');
  }

  Future<void> tippe(WidgetTester tester, String text) async {
    await tester.tap(find.widgetWithText(ChoiceChip, text));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> speichere(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));
    await wartenAuf(tester, find.text('✓ Posten gespeichert'),
        warum: 'die Bestätigung');
  }

  testWidgets('ohne Namen gespeichert, mit Namen angezeigt', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Gläser (Leergut)');
    await tippe(tester, '500 g');
    await speichere(tester);

    final gespeichert = await tester.runAsync(datenbank.getAllStockItems);
    expect(gespeichert, hasLength(1));
    expect(gespeichert!.single.name, '',
        reason: 'gespeichert wird nichts – sonst stünde da ein Name, der '
            'beim nächsten Ändern der Größe falsch wäre');
    expect(gespeichert.single.displayName, 'Gläser (Leergut) 500 g');
    expect(gespeichert.single.jarSizeG, 500);
  });

  testWidgets('die Vorschau im Feld zieht mit der Größe mit', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Gläser (Leergut)');
    await tippe(tester, '500 g');
    expect(find.text('Gläser (Leergut) 500 g'), findsWidgets,
        reason: 'der Imker muss sehen, wie der Posten heißen wird');

    await tippe(tester, '250 g');
    expect(find.text('Gläser (Leergut) 250 g'), findsWidgets);
    // Die Mutation, die das fangen soll: die Vorschau einmal berechnen und
    // stehen lassen. Dann versprach sie etwas anderes als das Ergebnis.
    expect(find.text('Gläser (Leergut) 500 g'), findsNothing);
  });

  testWidgets('die Vorschau nennt auch die Sorte – und lässt sie weg',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Honig');
    await tippe(tester, '500 g');
    await tippe(tester, 'Sommerblüte');
    expect(find.textContaining('Honig Sommerblüte 500 g'), findsWidgets,
        reason: 'mit Sorte gehört sie in den Namen');

    await tippe(tester, 'ohne Sorte');
    expect(find.textContaining('Honig 500 g'), findsWidgets);
    // Die Mutation, die das fangen soll: die Vorschau ohne die Sorte
    // rechnen. Dann verspräche sie „Honig 500 g" und gespeichert würde
    // „Honig Sommerblüte 500 g".
    expect(find.textContaining('Sommerblüte 500 g'), findsNothing);
  });

  testWidgets('ein getippter Name bleibt stehen', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tippe(tester, 'Gläser (Leergut)');
    await tippe(tester, '500 g');
    await tester.enterText(
        find.widgetWithText(TextField, 'Name'), 'Einheitsglas TO82');
    await tester.pump(const Duration(milliseconds: 400));
    await speichere(tester);

    final gespeichert = await tester.runAsync(datenbank.getAllStockItems);
    expect(gespeichert!.single.name, 'Einheitsglas TO82');
    expect(gespeichert.single.displayName, 'Einheitsglas TO82');
  });

  testWidgets('„ohne Sorte" nimmt die Sorte vom Etikett', (tester) async {
    // Sein Weg aus den Sortenetiketten heraus. Vorher ging die Sorte nur
    // weg, indem man den markierten Chip noch einmal antippte – das
    // verrät kein Bildschirm.
    await tester.runAsync(() => seede(posten: [
          StockItemModel(
            id: 'et-so-500',
            name: 'Etikett Sommerblüte 500 g',
            category: StockCategories.labels,
            unit: 'Stk',
            variety: HoneyVarieties.summer,
            jarSizeG: 500,
            createdAt: DateTime(2026, 6, 1),
          ),
        ]));
    await oeffne(tester, itemId: 'et-so-500');

    expect(find.widgetWithText(ChoiceChip, 'ohne Sorte'), findsOneWidget,
        reason: 'dass die Sorte freiwillig ist, muss dastehen');

    await tippe(tester, 'ohne Sorte');
    await tester.enterText(
        find.widgetWithText(TextField, 'Name'), '');
    await tester.pump(const Duration(milliseconds: 400));
    await speichere(tester);

    final gespeichert = await tester.runAsync(datenbank.getAllStockItems);
    expect(gespeichert!.single.variety, isNull);
    expect(gespeichert.single.displayName, 'Etiketten 500 g',
        reason: 'ohne Sorte und ohne eigenen Namen heißt es nach der Größe');
  });

  testWidgets('ein doppelter Name wird gemeldet, nicht verboten',
      (tester) async {
    await tester.runAsync(() => seede(posten: [
          StockItemModel(
            id: 'alt',
            name: '',
            category: StockCategories.jars,
            unit: 'Stk',
            jarSizeG: 500,
            createdAt: DateTime(2026, 6, 1),
          ),
        ]));
    await oeffne(tester);

    await tippe(tester, 'Gläser (Leergut)');
    await tippe(tester, '500 g');
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));
    await wartenAuf(tester, find.text('Name schon vergeben'),
        warum: 'die Rückfrage');

    // Erst einmal zurück: nichts gespeichert.
    await tester.tap(find.widgetWithText(TextButton, 'Zurück'));
    await tester.pump(const Duration(milliseconds: 400));
    var jetzt = await tester.runAsync(datenbank.getAllStockItems);
    expect(jetzt, hasLength(1), reason: '„Zurück" heißt: nicht gespeichert');

    // Und dann trotzdem: erlaubt ist es.
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));
    await wartenAuf(tester, find.text('Name schon vergeben'),
        warum: 'die Rückfrage noch einmal');
    await tester.tap(find.widgetWithText(TextButton, 'Trotzdem speichern'));
    await wartenAuf(tester, find.text('✓ Posten gespeichert'),
        warum: 'die Bestätigung');

    jetzt = await tester.runAsync(datenbank.getAllStockItems);
    expect(jetzt, hasLength(2),
        reason: 'zwei Lieferanten für dasselbe darf es geben');
  });

  testWidgets('einen Posten ändern meldet keinen doppelten Namen',
      (tester) async {
    // Die Mutation, die das fangen soll: beim Abgleich den eigenen Posten
    // mitzählen. Dann käme die Rückfrage bei jedem Speichern.
    await tester.runAsync(() => seede(posten: [
          StockItemModel(
            id: 'alt',
            name: 'Karton 12er',
            category: StockCategories.other,
            unit: 'Stk',
            createdAt: DateTime(2026, 6, 1),
          ),
        ]));
    await oeffne(tester, itemId: 'alt');

    await speichere(tester);
    expect(find.text('Name schon vergeben'), findsNothing);
  });

  testWidgets('in der Lagerliste steht der gerechnete Name', (tester) async {
    await tester.runAsync(() => seede(posten: [
          StockItemModel(
            id: 'leer-500',
            name: '',
            category: StockCategories.jars,
            unit: 'Stk',
            jarSizeG: 500,
            createdAt: DateTime(2026, 6, 1),
          ),
          StockItemModel(
            id: 'glas-so-500',
            name: '',
            category: StockCategories.honey,
            unit: 'Stk',
            variety: HoneyVarieties.summer,
            jarSizeG: 500,
            createdAt: DateTime(2026, 6, 1),
          ),
        ]));
    await oeffneLager(tester);
    await wartenAuf(tester, find.text('Gläser (Leergut) 500 g'),
        warum: 'das Leergut in der Liste');

    // Genau sein Fall: beide hätte er „500 g" genannt. So stehen sie
    // auseinander.
    expect(find.text('Gläser (Leergut) 500 g'), findsOneWidget);
    expect(find.text('Honig Sommerblüte 500 g'), findsOneWidget);
  });

  testWidgets('bei eigenem Namen stehen Größe und Sorte darunter',
      (tester) async {
    await tester.runAsync(() => seede(posten: [
          StockItemModel(
            id: 'glas',
            name: 'Mein Lieblingsglas',
            category: StockCategories.honey,
            unit: 'Stk',
            variety: HoneyVarieties.summer,
            jarSizeG: 500,
            createdAt: DateTime(2026, 6, 1),
          ),
        ]));
    await oeffneLager(tester);
    await wartenAuf(tester, find.text('Mein Lieblingsglas'),
        warum: 'der Posten in der Liste');

    expect(find.text('Honig · 500 g · Sommerblüte'), findsOneWidget,
        reason: 'in einem eigenen Namen steckt die Größe nicht – dann muss '
            'sie darunter stehen');
  });
}
