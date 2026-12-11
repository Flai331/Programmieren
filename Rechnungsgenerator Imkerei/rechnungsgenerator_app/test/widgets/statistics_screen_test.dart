import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/statistics_screen.dart';
import 'package:beebrain/services/cash_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Auswertung, wie sie auf dem Bildschirm steht.
///
/// Drei Sachen standen hier bis Build 40 falsch da: „Top Kunden" waren drei
/// fest eingebaute Zeilen („Kunde 1 – €1.234,56"), die grüne Zahl über
/// „Bezahlt" war die Summe der **überfälligen** Rechnungen, und der
/// Monatsumsatz wurde gerechnet und nie gezeigt. Hier steht, dass die Seite
/// jetzt die Zahlen zeigt, die sie behauptet.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  /// Das laufende Jahr – die Seite macht damit auf, und die Rechnungen
  /// liegen darum darin.
  final jahr = DateTime.now().year;

  InvoiceModel rechnung(String id,
          {required DateTime datum,
          required double total,
          String status = 'draft',
          String kunde = 'kunde-1',
          String typ = 'invoice'}) =>
      InvoiceModel(
        id: id,
        invoiceNumber: id,
        companyId: 'firma-1',
        customerId: kunde,
        date: datum,
        paymentTerms: 14,
        taxRate: 7,
        subtotal: total,
        vat: 0,
        total: total,
        status: status,
        documentType: typ,
        createdAt: datum,
      );

  /// Eine bezahlte Rechnung über 100 € und eine offene über 40 €, beide mit
  /// längst vorbeigegangenem Zahlungsziel. Genau hier log die alte Seite:
  /// Sie schrieb die 40 € über „Bezahlt".
  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 20));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    await datenbank.insertCustomer(CustomerModel(
      id: 'kunde-1',
      name: 'Hofladen Meyer',
      street: 'Straße 2',
      zipcode: '54321',
      city: 'Stadt',
      createdAt: DateTime(jahr, 1, 1),
    ));
    await datenbank.insertCustomer(CustomerModel(
      id: 'kunde-2',
      name: 'Café Sonne',
      street: 'Platz 1',
      zipcode: '54321',
      city: 'Stadt',
      createdAt: DateTime(jahr, 1, 1),
    ));
    await datenbank.insertInvoice(rechnung('r1',
        datum: DateTime(jahr, 2, 1), total: 100, status: 'paid'));
    await datenbank.insertInvoice(rechnung('r2',
        datum: DateTime(jahr, 3, 1),
        total: 40,
        status: 'sent',
        kunde: 'kunde-2'));
    return db;
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 100; i++) {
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

  /// Hoch und breit, weil die Testschrift jedes Zeichen als Quadrat setzt.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 3400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: StatisticsScreen()));
    await wartenAuf(tester, find.text('Zusammen'), warum: 'die geladene Seite');
  }

  String euro(double betrag) => AppUtils.formatCurrency(betrag);

  testWidgets('bezahlt ist bezahlt, und überfällig steht unter offen',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('bezahlt'), findsOneWidget);
    expect(find.text(euro(100)), findsWidgets,
        reason: 'die bezahlte Rechnung – nicht die überfällige');
    expect(find.text('offen'), findsOneWidget);
    expect(find.text('davon überfällig: ${euro(40)}'), findsOneWidget);
  });

  testWidgets('die Top Kunden sind echt', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Hofladen Meyer'), findsOneWidget);
    expect(find.text('Café Sonne'), findsOneWidget);
    expect(find.text('1 Rechnung'), findsNWidgets(2));
    // Die drei erfundenen Zeilen der alten Seite.
    expect(find.text('Kunde 1'), findsNothing);
    expect(find.textContaining('1.234'), findsNothing);
  });

  testWidgets('die Monate stehen da, alle zwölf', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Je Monat'), findsOneWidget);
    expect(find.text('Jan'), findsOneWidget);
    expect(find.text('Dez'), findsOneWidget);
    // Februar: die bezahlte Rechnung. Die Zahl wurde bis Build 40 gerechnet
    // und weggeworfen.
    expect(find.text(euro(100)), findsWidgets);
  });

  testWidgets('eine Einnahme eintragen – sie steht in der Liste und in der '
      'Summe', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Noch nichts eingetragen.'), findsOneWidget);
    expect(find.text(euro(140)), findsNWidgets(3),
        reason: '„Zusammen", „Rechnungen" und die Fortschreibung auf die '
            'gleichen Monate im nächsten Jahr – die Kasse ist noch leer');

    await tester.tap(find.text('Einnahme eintragen'));
    await wartenAuf(tester, find.text('Betrag (€)'), warum: 'das Blatt');
    await tester.enterText(find.byType(TextField).first, '182,50');
    await tester.tap(find.text('Eintragen'));
    await wartenAuf(tester, find.text(euro(322.5)),
        warum: 'die neue Summe aus Rechnungen und Kasse');

    expect(find.text('Kasse'), findsOneWidget);
    expect(find.text(euro(182.5)), findsWidgets);
    expect(find.text('Noch nichts eingetragen.'), findsNothing);
    // Und sie liegt wirklich in der Datenbank, nicht nur auf dem Schirm.
    final gespeichert = await tester.runAsync(CashService(datenbank).loadAll);
    expect(gespeichert!.single.amount, 182.5);
    expect(gespeichert.single.source, CashSources.cash);
  });

  /// Ein Volk mit einer Wiegung in diesem und einer im letzten Jahr.
  Future<void> seedeVolk({double kg = 17}) async {
    HiveTargetWeights.apply('20');
    addTearDown(HiveTargetWeights.useDefaults);
    await datenbank.insertHive(HiveModel(
      id: 'v1',
      number: 7,
      qrId: 'hive-abc',
      location: 'Hausstand',
      createdAt: DateTime(jahr, 1, 1),
    ));
    await datenbank.insertHiveAction(HiveActionModel(
      id: 'w1',
      hiveId: 'v1',
      date: DateTime(jahr, 9, 20),
      type: HiveActionTypes.weighing,
      amount: kg,
      unit: 'kg',
      createdAt: DateTime(jahr, 9, 20),
    ));
  }

  testWidgets('das Stockgewicht des Jahres steht in der Auswertung',
      (tester) async {
    await tester.runAsync(() async {
      await seede();
      await seedeVolk();
    });
    await oeffne(tester);

    expect(find.text('Stockgewicht'), findsOneWidget);
    expect(find.text('1 Volk gewogen'), findsOneWidget);
    expect(find.text('17 kg im Schnitt'), findsOneWidget);
    expect(find.text('unter dem Ziel'), findsOneWidget);
    // Je Volk: die Zahl, das Ziel und was fehlt – dieselbe Regel wie an
    // der Stockkarte.
    expect(find.text('17 kg · Ziel 20 kg · 3 kg fehlen'), findsOneWidget);
  });

  testWidgets('ein ungewogenes Volk steht mit „nicht gewogen" da',
      (tester) async {
    await tester.runAsync(() async {
      await seede();
      await seedeVolk();
      await datenbank.insertHive(HiveModel(
        id: 'v2',
        number: 8,
        qrId: 'hive-def',
        location: 'Hausstand',
        createdAt: DateTime(jahr, 1, 1),
      ));
    });
    await oeffne(tester);

    // Eine leere Stelle sähe aus wie ein Volk ohne Gewicht statt wie
    // eines, das nicht auf der Waage war.
    expect(find.text('nicht gewogen'), findsOneWidget);
    expect(find.text('1 Volk kam in diesem Jahr nicht auf die Waage.'),
        findsOneWidget);
    // Das Mittel bleibt beim gewogenen Volk.
    expect(find.text('17 kg im Schnitt'), findsOneWidget);
  });

  testWidgets('ein Jahr, in dem nur gewogen wurde, steht in der Leiste',
      (tester) async {
    await tester.runAsync(() async {
      await seede();
      await seedeVolk();
      // Drei Jahre zurück: keine Rechnung, keine Kasse, kein Eimer, kein
      // Einkauf – nur diese Wiegung. Ohne die Wiegejahre fehlte das Jahr.
      await datenbank.insertHiveAction(HiveActionModel(
        id: 'w-alt',
        hiveId: 'v1',
        date: DateTime(jahr - 3, 9, 20),
        type: HiveActionTypes.weighing,
        amount: 15,
        unit: 'kg',
        createdAt: DateTime(jahr - 3, 9, 20),
      ));
    });
    await oeffne(tester);

    expect(find.widgetWithText(ChoiceChip, '${jahr - 3}'), findsOneWidget);
  });

  testWidgets('ohne Wiegung sagt der Abschnitt das und rechnet nichts',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('Stockgewicht'), findsOneWidget);
    expect(find.text('In diesem Jahr ist kein Volk gewogen.'),
        findsOneWidget);
    expect(find.text('am Ziel'), findsNothing);
  });

  testWidgets('ein Betrag, der nicht geht, lässt das Blatt offen',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('Einnahme eintragen'));
    await wartenAuf(tester, find.text('Betrag (€)'), warum: 'das Blatt');
    await tester.tap(find.text('Eintragen'));
    await tester.pump(const Duration(milliseconds: 400));

    // Wer eine Zahl nachtragen soll, braucht das Feld noch.
    expect(find.text('Eintragen'), findsOneWidget);
    expect(find.textContaining('Wie viel'), findsOneWidget);
    final gespeichert = await tester.runAsync(CashService(datenbank).loadAll);
    expect(gespeichert, isEmpty);
  });
}
