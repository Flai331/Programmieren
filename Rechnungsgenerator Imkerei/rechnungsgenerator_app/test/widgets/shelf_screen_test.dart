import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/shelf_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Regal am Aufkleber.
///
/// Hier steht, was am Regal sichtbar ist: welche Eimer dort stehen, welches
/// Material da ist – und vor allem, dass Material am Regal nur entnommen,
/// nie zugebucht wird. Der Zugang läuft über die Lieferung, sonst steht die
/// Ware doppelt im Bestand.
///
/// Seit Build 64 zählt jeder Ort seinen eigenen Bestand: Gezeigt wird, was
/// **hier** liegt, nicht, was das Haus hat. Material, das hier nicht
/// geführt wird, erreicht man über „Anderes Material entnehmen" – sonst
/// wäre das Regal eine Sackgasse.
///
/// Der Ort ist der Name (`location`), das Fach die Nummer (`placeNumber`)
/// am Eimer. Ein Schild am ganzen Regal zeigt alles darin; ein Schild mit
/// Fach zeigt nur dieses Fach.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 8, 1, 10);

  HoneyBucketModel eimer({
    required String id,
    required String code,
    required int number,
    String? location,
    int? placeNumber,
  }) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: number,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        location: location,
        placeNumber: placeNumber,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  Future<void> seede({bool mitEimern = true}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 27));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    if (mitEimern) {
      // Steht am Regal 2, ohne Fach.
      await datenbank.insertHoneyBucket(eimer(
          id: 'b1',
          code: 'SO-26-042',
          number: 42,
          location: 'Regal 2'));
      // Steht am Regal 2, Fach 3: der Ort zählt, das Fach nur, wenn das
      // Schild eines nennt.
      await datenbank.insertHoneyBucket(eimer(
          id: 'b2',
          code: 'RA-26-041',
          number: 41,
          location: 'Regal 2',
          placeNumber: 3));
      // Steht im Keller-Regal, Fach 1 – nicht hier.
      await datenbank.insertHoneyBucket(eimer(
          id: 'b3',
          code: 'LI-26-040',
          number: 40,
          location: 'Keller Regal',
          placeNumber: 1));
    }

    // Ein Posten, der am Regal 2 geführt wird, mit 40 Stk dort …
    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Gläser 500 g',
      category: StockCategories.jars,
      unit: 'Stk',
      createdAt: jetzt,
    ));
    await datenbank.insertStockItemPlace(StockItemPlaceModel(
      id: 'ort-1',
      itemId: 'lager-1',
      place: 'Regal 2',
      createdAt: jetzt,
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-1',
      itemId: 'lager-1',
      date: jetzt,
      quantity: 40,
      reason: StockReasons.purchase,
      place: 'Regal 2',
      createdAt: jetzt,
    ));
    // … und ein zweiter, der hier nicht geführt wird.
    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-2',
      name: 'Etiketten',
      category: StockCategories.labels,
      unit: 'Stk',
      createdAt: jetzt,
    ));
  }

  Future<void> oeffne(
    WidgetTester tester, {
    String place = 'Regal 2',
    int? number,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
        home: ShelfScreen(place: place, number: number)));
    // Der Bildschirm liest erst Eimer und Lager – das braucht echte
    // Zeitscheiben.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('nur die Eimer, die hier stehen, werden gelistet',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Eimer (2)'), findsOneWidget);
    expect(find.textContaining('SO-26-042'), findsOneWidget,
        reason: 'steht am Regal 2');
    expect(find.textContaining('RA-26-041'), findsOneWidget,
        reason: 'steht am Regal 2, Fach 3 – der Ort zählt');
    expect(find.textContaining('LI-26-040'), findsNothing,
        reason: 'steht im Keller-Regal, nicht hier');
  });

  testWidgets('ein Schild mit Fach zeigt nur dieses Fach', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, number: 3);

    expect(find.text('Eimer (1)'), findsOneWidget);
    expect(find.textContaining('RA-26-041'), findsOneWidget,
        reason: 'steht in Fach 3');
    expect(find.textContaining('SO-26-042'), findsNothing,
        reason: 'steht am Regal 2, aber ohne Fach – nicht in Fach 3');
  });

  testWidgets('ohne Eimer hier steht der Satz dazu', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, place: 'Dachboden');

    expect(find.textContaining('Hier steht gerade kein Eimer.'),
        findsOneWidget);
    expect(find.textContaining('SO-26-042'), findsNothing);
    expect(find.textContaining('RA-26-041'), findsNothing);
  });

  testWidgets('gezeigt wird, was hier liegt – nicht das ganze Lager',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Material (1)'), findsOneWidget,
        reason: 'nur der Posten, der an diesem Ort geführt wird');
    expect(find.text('Gläser 500 g'), findsOneWidget);
    expect(find.textContaining('40 Stk'), findsOneWidget);
    expect(find.text('Etiketten'), findsNothing,
        reason: 'die Etiketten werden hier nicht geführt');
    expect(find.textContaining('Anderes Material entnehmen'), findsOneWidget,
        reason: 'sonst wäre das Regal für die Etiketten eine Sackgasse');
  });

  testWidgets('wo hier noch nichts geführt wird, steht der Satz dazu',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, place: 'Dachboden');

    expect(find.text('Material (0)'), findsOneWidget);
    expect(find.textContaining('Hier wird noch kein Material geführt'),
        findsOneWidget);
  });

  testWidgets('ein Schild mit Fach zeigt denselben Bestand wie das Regal',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, number: 3);

    expect(find.text('Material (1)'), findsOneWidget,
        reason: 'gezählt wird je Ort, nicht je Fach');
    expect(find.textContaining('40 Stk'), findsOneWidget);
  });

  testWidgets('Material wird ohne Zugang gebucht – nur die Lieferung führt hin',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.textContaining('Lieferung eintragen'), findsOneWidget,
        reason: 'der Weg zum Zugang ist die Lieferung');
    expect(find.textContaining('Zugang läuft über die Lieferung'),
        findsOneWidget,
        reason: 'der Satz sagt, warum es hier keinen Zugang gibt');
    // Kein Knopf mit „Zugang" – nur der Hinweistext darf das Wort tragen.
    expect(
      find.ancestor(
          of: find.textContaining('Zugang'),
          matching: find.byType(ButtonStyleButton)),
      findsNothing,
      reason: 'am Regal wird Material nur entnommen, nie zugebucht',
    );
  });

  testWidgets('der Satz sagt, dass hier je Ort gezählt wird', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.textContaining('je Ort, nicht je Fach'), findsOneWidget);
  });

  /// Nach einem Antippen muss die Datenbank antworten können – das geht nur
  /// mit echten Zeitscheiben, nicht mit der virtuellen Uhr allein.
  Future<void> ruhen(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('hinstellen zieht den Lagerplatz des Eimers mit',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('Eimer hierher stellen'));
    await ruhen(tester);

    // Zur Wahl steht nur, was nicht schon hier steht – und daneben, wo es
    // gerade steht, sonst wählt man blind.
    expect(find.textContaining('steht: Keller Regal · 1'), findsOneWidget);
    expect(find.textContaining('SO-26-042'), findsOneWidget,
        reason: 'der Eimer von hier steht in der Liste, nicht in der Auswahl');

    await tester.tap(find.textContaining('LI-26-040').last);
    await ruhen(tester);

    final eimer = await tester.runAsync(() => datenbank.getHoneyBucket('b3'));
    expect(eimer!.location, 'Regal 2',
        reason: 'der Aufkleber ist der Ort, und der Eimer steht jetzt dort');
    expect(eimer.placeNumber, isNull,
        reason: 'der Aufkleber nennt kein Fach – „Fach 1" im Keller-Regal '
            'gilt nicht weiter');
    expect(find.text('Eimer (3)'), findsOneWidget);
  });

  testWidgets('wegnehmen lässt den Eimer nirgends stehen', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.textContaining('SO-26-042'));
    await ruhen(tester);
    expect(find.textContaining('wegnehmen?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Wegnehmen'));
    await ruhen(tester);

    final eimer = await tester.runAsync(() => datenbank.getHoneyBucket('b1'));
    expect(eimer!.location, isNull);
    expect(eimer.placeNumber, isNull);
    expect(find.text('Eimer (1)'), findsOneWidget);
    // Aus der Liste ist er raus. In der Meldung darüber steht sein Name
    // weiterhin – die sagt ja gerade, was mit ihm geschehen ist.
    expect(
      find.descendant(
          of: find.byType(Card), matching: find.textContaining('SO-26-042')),
      findsNothing,
    );
    expect(find.text('SO-26-042 steht jetzt nirgends.'), findsOneWidget);
  });

  testWidgets('abgebrochen heißt abgebrochen', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.textContaining('SO-26-042'));
    await ruhen(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
    await ruhen(tester);

    final eimer = await tester.runAsync(() => datenbank.getHoneyBucket('b1'));
    expect(eimer!.location, 'Regal 2',
        reason: 'ein Abbruch darf den Eimer nicht wegstellen');
    expect(find.text('Eimer (2)'), findsOneWidget);
  });

  /// Den Entnahme-Dialog aufmachen und eine Menge eintippen.
  Future<void> entnimm(WidgetTester tester, String menge) async {
    await tester.tap(find.text('Gläser 500 g'));
    await ruhen(tester);
    await tester.enterText(find.byType(TextField), menge);
    await tester.tap(find.widgetWithText(TextButton, 'Entnehmen'));
    await ruhen(tester);
  }

  testWidgets('die Entnahme bucht ab und sagt, was weg ist', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.textContaining('40 Stk'), findsOneWidget);
    await entnimm(tester, '12');

    expect(find.text('12 Stk Gläser 500 g entnommen.'), findsOneWidget);
    expect(find.textContaining('28 Stk'), findsOneWidget,
        reason: 'die Zeile zeigt den neuen Bestand des Ortes sofort');

    final buchungen =
        await tester.runAsync(() => datenbank.getStockMovements('lager-1'));
    expect(buchungen!, hasLength(2));
    final entnahme = buchungen.firstWhere((b) => b.id != 'bew-1');
    expect(entnahme.quantity, -12, reason: 'entnommen, nicht zugebucht');
    expect(entnahme.reason, StockReasons.consumption);
    expect(entnahme.place, 'Regal 2',
        reason: 'daraus rechnet sich der Bestand dieses Ortes');
    expect(entnahme.note, 'Entnahme am Regal');
  });

  testWidgets('eine Entnahme über 0 wird abgewiesen', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await entnimm(tester, '0');

    expect(find.text('Eine Entnahme über 0 ist keine Entnahme.'),
        findsOneWidget);
    expect(find.textContaining('40 Stk'), findsOneWidget,
        reason: 'nichts gebucht');
    expect(await tester.runAsync(() => datenbank.getStockMovements('lager-1')),
        hasLength(1));
  });

  testWidgets('was keine Zahl ist, wird nicht stillschweigend verworfen',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await entnimm(tester, 'abc');

    // Der Knopf darf nicht aussehen wie „abgebrochen": Wer tippt und drückt,
    // bekommt zu hören, warum nichts passiert ist.
    expect(find.text('„abc" ist keine Menge.'), findsOneWidget);
    expect(find.textContaining('40 Stk'), findsOneWidget);
    expect(await tester.runAsync(() => datenbank.getStockMovements('lager-1')),
        hasLength(1));
  });
}
