import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/booking_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';
import 'package:beebrain/widgets/bottling_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Abfüll-Dialog, nachdem er aus dem Eimer-Bildschirm ausgezogen ist.
///
/// Der Anlass: bis Build 49 stand er mitten in `honey_bucket_screen.dart`.
/// Der Abfüllplatz am Aufkleber braucht denselben Dialog, und zweimal
/// hingeschrieben wäre er zweimal zu pflegen – die Buchungsliste, der Haken
/// „Eimer ist leer" und der Satz danach müssen an beiden Wegen dasselbe
/// sagen.
///
/// Geprüft wird darum beides: die Regeln, die beide Wege teilen
/// ([bottlingBlocked], [BottlingOutcome.sentence]), und dass der Dialog
/// genau das bucht, was in ihm stand.

HoneyBucketModel _eimer({
  String state = HoneyStates.readyToBottle,
  double filledKg = 25,
}) =>
    HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: filledKg,
      state: state,
      createdAt: DateTime(2026, 7, 14, 18),
    );

HoneyBucketStatus _stand({
  String state = HoneyStates.readyToBottle,
  double filledKg = 25,
  double bottledKg = 0,
}) =>
    HoneyBucketStatus(
      bucket: _eimer(state: state, filledKg: filledKg),
      bottledKg: bottledKg,
    );

StockItemModel _posten({
  String id = 'p-glas',
  String name = 'Honigglas 500 g Sommerblüte',
  String category = StockCategories.honey,
  String? variety = HoneyVarieties.summer,
  int? jarSizeG = 500,
}) =>
    StockItemModel(
      id: id,
      name: name,
      category: category,
      unit: 'Stk',
      variety: variety,
      jarSizeG: jarSizeG,
      createdAt: DateTime(2026, 3, 1),
    );

PlannedBooking _zeile({
  required String key,
  bool zugang = false,
  bool mitPosten = true,
  double menge = 50,
}) =>
    PlannedBooking(
      key: key,
      item: mitPosten ? _posten(id: 'p-$key') : null,
      label: key,
      quantity: menge,
      isInbound: zugang,
      reason: 'Abfüllen',
    );

void main() {
  group('Was nicht abgefüllt wird', () {
    test('ein leerer Eimer wird nicht gefragt', () {
      // Nichts mehr drin: alle 25 kg sind schon in Gläsern.
      expect(bottlingBlocked(_stand(bottledKg: 25)), 'Der Eimer ist leer');
    });

    test('auch der rechnerisch überzogene Eimer gilt als leer', () {
      // Mehr abgefüllt als eingewogen – das kommt von einer Korrektur und
      // ist ein eigener Fehler. Abfüllen lässt sich daraus trotzdem nichts.
      expect(bottlingBlocked(_stand(bottledKg: 30)), 'Der Eimer ist leer');
    });

    test('Honig neben der Kette geht nicht in Gläser', () {
      final grund = bottlingBlocked(_stand(state: HoneyStates.feedHoney));
      expect(grund, isNotNull);
      expect(grund, contains('geht nicht in Gläser'),
          reason: 'der Satz muss sagen, warum der Dialog nicht aufgeht');
      expect(grund, contains(HoneyStates.labelOf(HoneyStates.feedHoney)),
          reason: 'und als was der Eimer dasteht');
    });

    test('ein Eimer mit Inhalt in der Kette wird abgefüllt', () {
      expect(bottlingBlocked(_stand()), isNull);
    });
  });

  group('Der Satz danach', () {
    test('nur Gläser, wenn nichts weiter zu sagen ist', () {
      const plan = BottlingPlan(jars: 50, kg: 25, jarSizeG: 500);
      final ergebnis = BottlingOutcome(
          plan: plan, bookings: [_zeile(key: 'glas', zugang: true)],
          emptied: false);
      expect(ergebnis.sentence, '✓ 50 Gläser im Lager');
    });

    test('Abgänge werden gezählt, Zugänge nicht', () {
      const plan = BottlingPlan(jars: 50, kg: 25, jarSizeG: 500);
      final ergebnis = BottlingOutcome(
        plan: plan,
        bookings: [
          _zeile(key: 'glas', zugang: true),
          _zeile(key: 'leergut'),
          _zeile(key: 'etikett'),
        ],
        emptied: false,
      );
      expect(ergebnis.bookedOut, 2);
      expect(ergebnis.sentence, '✓ 50 Gläser im Lager · 2 Abgänge gebucht');
    });

    test('Zeilen ohne Posten stehen im Satz', () {
      // Still übergehen wäre genau der Fehler, der den Etikettenbestand
      // jahrelang falsch gehalten hat.
      const plan = BottlingPlan(jars: 50, kg: 25, jarSizeG: 500);
      final ergebnis = BottlingOutcome(
        plan: plan,
        bookings: [
          _zeile(key: 'glas', zugang: true),
          _zeile(key: 'etikett', mitPosten: false),
        ],
        emptied: true,
      );
      expect(ergebnis.withoutItem, 1);
      expect(ergebnis.sentence,
          '✓ 50 Gläser im Lager · 1 ohne Posten · Eimer leer');
    });

    test('weniger als ein Glas sagt, was aus dem Eimer heraus ist', () {
      // 0,3 kg in 500-g-Gläser: es wird abgerundet, also kommt kein Glas
      // ins Regal – die Menge ist aber gebucht und aus dem Eimer heraus.
      // Jede Buchungszeile steht dann mit einer Menge von null da, obwohl
      // ihr Posten sehr wohl angelegt ist.
      const plan = BottlingPlan(jars: 0, kg: 0.3, jarSizeG: 500);
      final ergebnis = BottlingOutcome(
        plan: plan,
        bookings: [
          _zeile(key: 'glas', zugang: true, menge: 0),
          _zeile(key: 'leergut', menge: 0),
        ],
        emptied: false,
      );
      expect(ergebnis.bookedOut, 0, reason: 'ohne Menge wird nichts gebucht');
      expect(ergebnis.withoutItem, 0,
          reason: 'die Posten stehen ja da – es fehlt nur die Menge');
      expect(ergebnis.sentence, '✓ 0,3 kg heraus, kein volles Glas',
          reason: '„0 Gläser im Lager" verschwiege, dass Honig heraus ist');
    });
  });

  group('Der Dialog', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    final datenbank = DatabaseService();

    Future<Database> seede() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 25));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;

      await datenbank.insertHoneyBucket(_eimer());
      // Das gefüllte Glas dieser Sorte – daran hängt die Vorauswahl der
      // Größe, und darauf buchen die Gläser zu.
      await datenbank.insertStockItem(_posten());
      // Das Leergut, das dabei draufgeht.
      await datenbank.insertStockItem(_posten(
        id: 'p-leergut',
        name: 'Leeres Glas 500 g',
        category: StockCategories.jars,
        variety: null,
      ));
      return db;
    }

    /// Den Dialog öffnen und das Ergebnis festhalten.
    Future<BottlingOutcome?> oeffne(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(700, 1800);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      BottlingOutcome? ergebnis;
      var fertig = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                ergebnis = await askForBottling(ctx, stand: _stand());
                fertig = true;
              },
              child: const Text('los'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('los'));

      // Der Dialog liest erst Posten und Regeln – das braucht echte
      // Zeitscheiben, nicht nur ein `pump`.
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
        if (fertig || find.text('Abfüllen').evaluate().isNotEmpty) break;
      }
      return fertig ? ergebnis : null;
    }

    /// Wartet, bis der Dialog zu ist und [askForBottling] geantwortet hat.
    Future<void> warten(WidgetTester tester) async {
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byType(AlertDialog).evaluate().isEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('kg wird in Gläser gerechnet und genau das gebucht',
        (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      // Die Einwaage steht vorbelegt da, und daneben die Gläser dazu:
      // 25 kg in 500-g-Gläsern sind fünfzig.
      expect(find.text('Im Eimer SO-26-042: 25 kg'), findsOneWidget);
      expect(find.text('50'), findsOneWidget,
          reason: 'die gerechnete Seite zieht nach');
      expect(find.text('50 Gläser'), findsOneWidget,
          reason: 'der Knopf sagt, was gebucht wird');

      await tester.tap(find.text('50 Gläser'));
      await warten(tester);

      final abgefuellt = await tester.runAsync(
          () => DatabaseService().getBottledKgPerBucket());
      expect(abgefuellt!['b1'], 25, reason: 'die ganze Einwaage ist heraus');

      final glaeser = await tester
          .runAsync(() => DatabaseService().getStockMovements('p-glas'));
      expect(glaeser!.length, 1);
      expect(glaeser.first.quantity, 50,
          reason: 'fünfzig gefüllte Gläser kommen ins Lager');
    });

    testWidgets('getippte Gläser rechnen die kg zurück', (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      // Der Imker zählt die Gläser, die dastehen, und tippt sie ein: zehn
      // 500-g-Gläser sind fünf Kilo. Gebucht wird dann, was er getippt hat,
      // und nicht die vorbelegte Einwaage.
      await tester.enterText(find.byType(TextField).last, '10');
      await tester.pump();

      expect(find.text('5'), findsOneWidget,
          reason: 'die kg-Seite zieht nach');
      expect(find.text('10 Gläser'), findsOneWidget);

      await tester.tap(find.text('10 Gläser'));
      await warten(tester);

      final abgefuellt = await tester.runAsync(
          () => DatabaseService().getBottledKgPerBucket());
      expect(abgefuellt!['b1'], 5,
          reason: 'fünf Kilo heraus, nicht die ganzen fünfundzwanzig');
      final glaeser = await tester
          .runAsync(() => DatabaseService().getStockMovements('p-glas'));
      expect(glaeser!.first.quantity, 10);
    });

    testWidgets('Abbrechen bucht nichts', (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      await tester.tap(find.text('Abbrechen'));
      await warten(tester);

      final abgefuellt = await tester.runAsync(
          () => DatabaseService().getBottledKgPerBucket());
      expect(abgefuellt!['b1'], isNull,
          reason: 'ein abgebrochener Dialog hinterlässt keine Buchung');
      final glaeser = await tester
          .runAsync(() => DatabaseService().getStockMovements('p-glas'));
      expect(glaeser!, isEmpty);
    });

    // Gemeldet aus Build 59: Auf dem Start-Bildschirm stand „1 Eimer drin,
    // FR-26-005 ist durch" für einen Eimer, der längst abgefüllt war. Der
    // Dialog ist der Weg, auf dem fast jeder Eimer leer wird – darum hängt
    // die Abnahme hier und nicht in einem der Bildschirme.
    testWidgets('abgefüllt und leer: der Wärmeschrank ist aus dem Spiel',
        (tester) async {
      final gerufen = <MethodCall>[];
      WarmerAlarms().available = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
        gerufen.add(ruf);
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(WarmerAlarms.channel, null);
        WarmerAlarms().available = false;
      });

      await tester.runAsync(seede);
      await tester.runAsync(() async {
        final honig = HoneyService(datenbank);
        await honig.startWarmer(_eimer(),
            hours: 48, at: DateTime(2026, 11, 20, 8));
        expect(await honig.runningWarmers(), hasLength(1));
      });
      gerufen.clear();

      await oeffne(tester);
      await tester.tap(find.text('50 Gläser'));
      await warten(tester);

      // Die Buchung läuft noch, wenn der Dialog schon zu ist: Rest buchen,
      // Zustand nachziehen und die Uhren schließen sind weitere Runden an
      // die Datenbank, und die brauchen echte Zeitscheiben.
      final honig = HoneyService(datenbank);
      for (var i = 0; i < 80; i++) {
        final fertig = await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return gerufen.any((r) => r.method == 'cancel');
        });
        await tester.pump(const Duration(milliseconds: 20));
        if (fertig == true) break;
      }

      await tester.runAsync(() async {
        expect((await honig.bucketById('b1'))!.isEmpty, isTrue,
            reason: 'alles abgefüllt heißt leer');
        expect(await honig.runningWarmers(), isEmpty,
            reason: 'der Eimer ist leer, also steht er nicht im Schrank');
        final raus = (await datenbank.getHoneyEvents('b1'))
            .where((e) => e.kind == HoneyEventKinds.warmerOut);
        expect(raus, hasLength(1));
        expect(raus.single.note, 'Eimer ist leer');
      });
      expect(gerufen.map((r) => r.method), contains('cancel'),
          reason: 'die Weckzeiten müssen vom Gerät weg');
    });
  });
}
