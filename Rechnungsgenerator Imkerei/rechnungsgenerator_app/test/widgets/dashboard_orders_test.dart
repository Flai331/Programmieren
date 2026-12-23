import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/screens/main_navigation_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/home_widget_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Die Bestellungen auf dem Start-Bildschirm.
///
/// Gezählt und gezeigt werden die **Merkzettel** aus `orders` – wer will was
/// bis wann. Die Bestell-**Belege** aus `invoices` kommen hier nicht mehr
/// vor: die haben Preise und eine Nummer und stehen in der Belegliste.
/// Die Zeile oben und der Abschnitt darunter zeigen dieselbe Zahl, denn die
/// Zeile öffnet genau diese Liste.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Ohne diese Naht fragt die Navigationsleiste beim Start den
    // Android-Kanal nach einem wartenden Schnellknopf-Tipp, bekommt eine
    // MissingPluginException und schreibt eine Fehlermeldung – und die
    // legt einen echten Zeitgeber an, der den Test unter Last mit
    // „A Timer is still pending" scheitern lässt.
    HomeWidgetService.takeTapFn = () async => null;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seed(
    WidgetTester tester, {
    List<Map<String, Object?>> dokumente = const [],
    List<OrderModel> merkzettel = const [],
    Map<String, List<OrderItemModel>> zeilen = const {},
  }) async {
    await tester.runAsync(() async {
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
      // Über das Modell, nicht roh: der Kundenname soll an der Zeile
      // stehen, und dafür muss ihn `getAllCustomers` auch lesen können.
      await datenbank.insertCustomer(CustomerModel(
        id: 'kunde-1',
        name: 'Hofladen Meyer',
        street: 'Straße 2',
        zipcode: '54321',
        city: 'Stadt',
        createdAt: DateTime(2026, 1, 1),
      ));
      for (final d in dokumente) {
        await db.insert('invoices', d);
      }
      for (final m in merkzettel) {
        await datenbank.insertOrder(m);
        await datenbank.replaceOrderItems(m.id, zeilen[m.id] ?? const []);
      }
    });
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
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

  /// Lässt auslaufen, was im Hintergrund noch liest.
  ///
  /// Wer zum Start-Bildschirm zurückkehrt, stößt dort ein neues Laden an.
  /// Endet der Test, während die Abfrage noch läuft, hängt in sqflite noch
  /// der Zeitgeber für die Sperre (10 Sekunden) – und der Test fällt mit
  /// „A Timer is still pending“ aus, obwohl nichts kaputt ist. Also erst
  /// zu Ende lesen lassen, dann aufhören.
  Future<void> auslaufenLassen(WidgetTester tester) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  OrderItemModel zeile(String id, String orderId, String sorte, int groesse,
          int anzahl) =>
      OrderItemModel(
        id: id,
        orderId: orderId,
        variety: sorte,
        jarSizeG: groesse,
        jars: anzahl,
        createdAt: DateTime(2026, 11, 20),
      );

  /// Zwei Merkzettel: einer offen, einer schon abgerechnet – dazu die
  /// Rechnung, die auf den zweiten zeigt. Und ein alter Bestell-Beleg, der
  /// hier nichts mehr zu suchen hat.
  final offener = OrderModel(
    id: 'best-1',
    customerId: 'kunde-1',
    wantedBy: DateTime(2026, 12, 6),
    createdAt: DateTime(2026, 11, 20, 9),
  );
  final abgerechneter = OrderModel(
    id: 'best-2',
    customerId: 'kunde-1',
    wantedBy: DateTime(2026, 12, 20),
    createdAt: DateTime(2026, 11, 21, 9),
  );

  List<Map<String, Object?>> dieRechnungDazu() => [
        dokumentZeile(
            id: 're-9',
            nummer: 'RE-2026-009',
            typ: 'invoice',
            stand: 'sent',
            summe: 24.0,
            quelle: 'best-2'),
      ];

  Future<void> zweiMerkzettel(WidgetTester tester,
          {List<Map<String, Object?>> extra = const []}) =>
      seed(
        tester,
        dokumente: [...dieRechnungDazu(), ...extra],
        merkzettel: [offener, abgerechneter],
        zeilen: {
          'best-1': [
            zeile('z1', 'best-1', HoneyVarieties.summer, 500, 24),
            zeile('z2', 'best-1', HoneyVarieties.rape, 250, 12),
          ],
          'best-2': [zeile('z3', 'best-2', HoneyVarieties.lime, 500, 6)],
        },
      );

  group('Der Abschnitt „Offene Bestellungen“', () {
    testWidgets('zeigt Kunde, Zeilen und Termin', (tester) async {
      await zweiMerkzettel(tester);
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Offene Bestellungen (1)'),
          warum: 'der Abschnitt');
      // Die Zeilen in Worten – das ist, was der Imker abfüllen muss.
      final posten = find.text('24 × Sommerblüte 500 g · 12 × Raps 250 g');
      expect(posten, findsOneWidget);
      // Der Name wird in genau dieser Zeile gesucht: Derselbe Kunde steht
      // auch an der offenen Rechnung weiter oben.
      final zeile =
          find.ancestor(of: posten, matching: find.byType(InkWell)).first;
      expect(
          find.descendant(of: zeile, matching: find.text('Hofladen Meyer')),
          findsOneWidget,
          reason: 'der Kunde gehört an die Zeile');
      expect(find.textContaining('06.12.2026'), findsOneWidget,
          reason: 'bis wann der Kunde sie spätestens haben will');
      // Kein Betrag an dieser Zeile: auf dem Merkzettel steht kein Preis.
      expect(find.descendant(of: zeile, matching: find.textContaining('€')),
          findsNothing);
    });

    testWidgets('lässt den abgerechneten Merkzettel weg', (tester) async {
      await zweiMerkzettel(tester);
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Offene Bestellungen (1)'));
      // „Abgerechnet" ist abgeleitet: RE-2026-009 zeigt auf best-2. Niemand
      // hat irgendwo einen Stand gesetzt.
      expect(find.text('6 × Linde 500 g'), findsNothing,
          reason: 'RE-2026-009 zeigt auf ihn, damit ist er vom Tisch');
    });

    testWidgets('lässt den von Hand abgehakten weg', (tester) async {
      await seed(
        tester,
        merkzettel: [
          offener,
          OrderModel(
            id: 'best-3',
            customerId: 'kunde-1',
            doneAt: DateTime(2026, 11, 25),
            createdAt: DateTime(2026, 11, 22),
          ),
        ],
        zeilen: {
          'best-1': [zeile('z1', 'best-1', HoneyVarieties.summer, 500, 24)],
          'best-3': [zeile('z4', 'best-3', HoneyVarieties.forest, 250, 3)],
        },
      );
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Offene Bestellungen (1)'));
      expect(find.text('3 × Wald 250 g'), findsNothing,
          reason: 'der Direktverkauf ist erledigt, auch ohne Rechnung');
    });

    testWidgets('der ausgelieferte zählt mit und sagt, was fehlt',
        (tester) async {
      // Ausgeliefert heißt nicht abgerechnet: Er bleibt in der Kachel
      // stehen – sonst verschwände mit ihm die Erinnerung an die Rechnung.
      await seed(
        tester,
        merkzettel: [
          offener,
          OrderModel(
            id: 'best-4',
            customerId: 'kunde-1',
            wantedBy: DateTime(2026, 12, 2),
            deliveredAt:
                DateTime.now().subtract(const Duration(days: 6)),
            createdAt: DateTime(2026, 11, 22),
          ),
        ],
        zeilen: {
          'best-1': [zeile('z1', 'best-1', HoneyVarieties.summer, 500, 24)],
          'best-4': [zeile('z5', 'best-4', HoneyVarieties.forest, 250, 3)],
        },
      );
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Offene Bestellungen (2)'),
          warum: 'der ausgelieferte zählt mit');
      expect(find.text('3 × Wald 250 g'), findsOneWidget);
      // Derselbe Satz wie in der Bestellliste – er steht nur einmal im
      // Quelltext (OrderService.invoiceWaitLabel).
      expect(find.text('Rechnung fehlt seit 6 Tagen'), findsOneWidget);
      // Und der Termin ist nicht mehr der Wunsch, sondern der Liefertag.
      expect(find.textContaining('02.12.2026'), findsNothing,
          reason: 'der zugesagte Tag hat sich mit der Lieferung erledigt');
      expect(find.textContaining('ausgeliefert'), findsOneWidget);
    });

    testWidgets('ein alter Bestell-Beleg steht hier nicht mehr',
        (tester) async {
      await zweiMerkzettel(tester, extra: [
        dokumentZeile(
            id: 'alt-1',
            nummer: 'BE-2026-001',
            typ: 'order',
            stand: 'ready',
            summe: 53.5,
            liefertermin: '2026-12-06T00:00:00.000'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Offene Bestellungen (1)'));
      // Er ist nicht verloren – er liegt in der Belegliste, mit seinen
      // Preisen und seinem PDF. Auf dem Start-Bildschirm stehen die
      // Merkzettel.
      expect(find.textContaining('BE-2026-001'), findsNothing);
    });

    testWidgets('sagt es, wenn keine offen ist', (tester) async {
      await seed(tester,
          dokumente: dieRechnungDazu(), merkzettel: [abgerechneter]);
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Keine offenen Bestellungen'),
          warum: 'der Hinweis im leeren Abschnitt');
      expect(find.text('Offene Bestellungen (0)'), findsOneWidget);
    });
  });

  group('Die Zeile „Bestellungen offen“', () {
    testWidgets('zählt die offenen Merkzettel', (tester) async {
      await zweiMerkzettel(tester, extra: [
        dokumentZeile(
            id: 'alt-1',
            nummer: 'BE-2026-001',
            typ: 'order',
            stand: 'ready',
            summe: 53.5),
      ]);
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Bestellungen offen'),
          warum: 'die Zeile oben');
      final zeile = find.ancestor(
          of: find.text('Bestellungen offen'), matching: find.byType(Row));
      // Einer von zwei Merkzetteln ist offen, der alte Beleg zählt nicht
      // mehr mit. Die Zeile öffnet diese Liste – und was sie zählt, muss
      // dort auch stehen.
      expect(find.descendant(of: zeile.first, matching: find.text('1')),
          findsOneWidget,
          reason: 'die Zeile zeigt, was offen ist');
    });

    testWidgets('öffnet die Bestellungen', (tester) async {
      // Der ganze Weg, nicht nur der Rückruf: tippen, und der Merkzettel
      // muss in der Liste stehen.
      await zweiMerkzettel(tester);
      await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));

      await wartenAuf(tester, find.text('Bestellungen offen'),
          warum: 'die Zeile auf dem Start-Bildschirm');
      await tester.tap(find.text('Bestellungen offen'));
      await tester.pump(const Duration(milliseconds: 20));

      await wartenAuf(tester, find.text('offen (1)'),
          warum: 'der Filter-Chip der Bestellungen');
      expect(find.text('alle (2)'), findsOneWidget,
          reason: 'der abgerechnete ist noch da, nur nicht offen');
      expect(find.text('Rechnung daraus machen'), findsOneWidget,
          reason: 'der Weg zur Rechnung gehört an den offenen Merkzettel');
    });

    testWidgets('und die Leiste holt die Rechnungen zurück', (tester) async {
      // Die Bestellungen liegen jetzt über dem Start-Bildschirm, nicht im
      // Rechnungs-Tab: zurück führt der Zurück-Pfeil, und die Leiste zeigt
      // weiter die Rechnungen.
      await zweiMerkzettel(tester);
      await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));

      await wartenAuf(tester, find.text('Bestellungen offen'),
          warum: 'die Zeile auf dem Start-Bildschirm');
      await tester.tap(find.text('Bestellungen offen'));
      await tester.pump(const Duration(milliseconds: 20));
      await wartenAuf(tester, find.text('offen (1)'),
          warum: 'die Liste der Bestellungen');

      // Zurück – und warten, bis die Seite wirklich weg ist. Solange sie
      // noch ausläuft, liegt sie über der Leiste und fängt den Tipp ab.
      await tester.pageBack();
      for (var i = 0; i < 40 && find.text('offen (1)').evaluate().isNotEmpty;
          i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text('offen (1)'), findsNothing,
          reason: 'der Zurück-Pfeil führt vom Merkzettel zurück');

      await tester.tap(find.text('Rechng.'));
      await tester.pump(const Duration(milliseconds: 20));

      await wartenAuf(tester, find.text('RE-2026-009'),
          warum: 'die Rechnung in der Liste');
      expect(find.text('offen (1)'), findsNothing,
          reason: 'die Leiste zeigt die Belege, nicht die Merkzettel');

      await auslaufenLassen(tester);
    });
  });
}
