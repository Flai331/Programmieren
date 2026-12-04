import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_item_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Posten-Bildschirm bei vergrößerter Systemschrift.
///
/// Eine Buchung hat zwei Zeilen Herkunft: Datum, Grund und Notiz. Bei
/// doppelter Schrift wurde die Notiz nach wenigen Wörtern mit „…"
/// abgeschnitten – welcher Verkauf es war, blieb unklar. Dazu kamen der
/// Knopf „Inventur" als blankes Symbol und ein Polster unten, das sich nicht
/// mit der Schrift vergrößerte, sodass der Schwebeknopf „Speichern" die
/// unterste Buchung zudeckte. Hier steht, dass nichts abgeschnitten wird,
/// nichts verdeckt wird und nichts über den Rand läuft.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  const postenId = 'posten-1';
  const postenName = 'Leergläser 500 g';
  const notiz = 'Direktverkauf Hofladen Meier';
  const menge = '-24 Stk';

  /// Ein Posten mit zwei Buchungen: ein Zugang und ein Verkauf mit langer
  /// Notiz. Der Verkauf ist die Zeile, die abgeschnitten wurde.
  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    await datenbank.insertStockItem(StockItemModel(
      id: postenId,
      name: postenName,
      category: StockCategories.jars,
      unit: 'Stk',
      createdAt: DateTime(2026, 12, 1, 9),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-zugang',
      itemId: postenId,
      date: DateTime(2026, 12, 1),
      quantity: 60,
      reason: StockReasons.purchase,
      createdAt: DateTime(2026, 12, 1, 9),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-verkauf',
      itemId: postenId,
      date: DateTime(2026, 12, 3),
      quantity: -24,
      reason: StockReasons.sale,
      note: notiz,
      createdAt: DateTime(2026, 12, 3, 17),
    ));
  }

  /// Ein Handy-Schirm, keine Tafel: 360 breit, wie Klaas' Gerät.
  Future<void> oeffne(WidgetTester tester, {double schrift = 1.0}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: schrift,
        maxScaleFactor: schrift,
        child: child!,
      ),
      home: const StockItemScreen(itemId: postenId),
    ));
    // Der Bildschirm liest Posten und Buchungen – das braucht echte
    // Zeitscheiben, sonst bleibt das Rädchen stehen.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Die Liste baut ihre Zeilen erst beim Scrollen auf: Die Buchungen liegen
  /// unter dem Schirm und sind vorher gar nicht im Baum. Also bis zur
  /// Notiz scrollen – dann steht die Buchung da.
  Future<void> zurBuchung(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.textContaining(notiz),
      120,
      // Die Liste selbst ist der erste Scrollbereich im Baum; die Textfelder
      // darin haben eigene, die hier nicht gemeint sind.
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('bei gewöhnlicher Schrift steht die Herkunft einzeilig, '
      'die Menge rechts daneben', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await zurBuchung(tester);

    final herkunft = find.textContaining(notiz);
    final mengeText = find.text(menge);
    expect(herkunft, findsOneWidget);
    expect(mengeText, findsOneWidget);

    expect(tester.widget<Text>(herkunft).maxLines, 1,
        reason: 'die Herkunft bleibt eine Zeile – nebeneinander ist der '
            'Platz knapp');

    final h = tester.getRect(herkunft);
    final m = tester.getRect(mengeText);
    expect(m.left, greaterThanOrEqualTo(h.right),
        reason: 'die Menge steht rechts von der Herkunft');
    expect(m.top < h.bottom && m.bottom > h.top, isTrue,
        reason: 'Menge und Herkunft stehen auf gleicher Höhe');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bei großer Schrift darf die Herkunft umbrechen und steht '
      'unter dem Grund', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.8);
    await zurBuchung(tester);

    final herkunft = find.textContaining(notiz);
    final grund = find.text(StockReasons.labelOf(StockReasons.sale));
    expect(herkunft, findsOneWidget);
    expect(grund, findsOneWidget);

    expect(tester.widget<Text>(herkunft).maxLines, isNull,
        reason: 'ohne Obergrenze wird die Notiz nicht mehr mit „…" gekürzt');
    expect(tester.getRect(herkunft).top,
        greaterThan(tester.getRect(grund).bottom),
        reason: 'gestapelt steht die Herkunft unter dem Grund der Buchung');
    expect(tester.takeException(), isNull,
        reason: 'gestapelt läuft nichts über den Rand');
  });

  testWidgets('bei großer Schrift hat die Bestandskarte den Knopf „Inventur" '
      'mit Beschriftung', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.8);

    expect(find.widgetWithText(OutlinedButton, 'Inventur'), findsOneWidget,
        reason: 'untereinander ist Platz für die Beschriftung');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bei gewöhnlicher Schrift gibt es die Beschriftung „Inventur" '
      'nicht – nur das Symbol', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Inventur'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Inventur'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('das untere Polster der Liste wächst mit der Schrift',
      (tester) async {
    await tester.runAsync(seede);

    await oeffne(tester);
    final polsterNormal = (tester.widget<ListView>(find.byType(ListView))
            .padding! as EdgeInsets)
        .bottom;

    // Den Bildschirm ganz abbauen, damit die große Schrift frisch gerechnet
    // wird und nichts vom kleinen Lauf übrig bleibt.
    await tester.pumpWidget(const SizedBox());
    await oeffne(tester, schrift: 1.8);
    final polsterGross = (tester.widget<ListView>(find.byType(ListView))
            .padding! as EdgeInsets)
        .bottom;

    expect(polsterGross, greaterThan(polsterNormal),
        reason: 'der Schwebeknopf „Speichern" wird mit der Schrift größer – '
            'das Polster muss mitwachsen, sonst deckt er die unterste '
            'Buchung zu');
    expect(tester.takeException(), isNull);
  });
}
