import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Der Block oben auf dem Start-Bildschirm: links die Arbeit und der
/// Honig, rechts die Völker je Art.
///
/// Vorher standen dort acht verschiebbare Kacheln mit Umsatz, Kunden und
/// Entwürfen – Zahlen, die in ihren eigenen Tabs besser stehen. Hier steht
/// fest, was der Block zeigt: Zahlen, die zu einer Arbeit führen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 11, 20, 9);

  Future<void> seed(
    WidgetTester tester, {
    List<Map<String, Object?>> dokumente = const [],
    List<CustomerModel> kunden = const [],
    List<HiveModel> voelker = const [],
    List<HoneyBucketModel> eimer = const [],
    List<StockItemModel> posten = const [],
    Map<String, double> bestand = const {},
  }) async {
    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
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
      for (final k in kunden) {
        await datenbank.insertCustomer(k);
      }
      for (final d in dokumente) {
        await db.insert('invoices', d);
      }
      for (final v in voelker) {
        await datenbank.insertHive(v);
      }
      for (final e in eimer) {
        await datenbank.insertHoneyBucket(e);
      }
      for (final p in posten) {
        await datenbank.insertStockItem(p);
      }
      var nummer = 0;
      for (final eintrag in bestand.entries) {
        await datenbank.insertStockMovement(StockMovementModel(
          id: 'm${nummer++}',
          itemId: eintrag.key,
          date: jetzt,
          quantity: eintrag.value,
          reason: StockReasons.bottling,
          createdAt: jetzt,
        ));
      }
    });
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 150; i++) {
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

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump();
  }

  /// Die Zahl rechts in einer Zeile des Blocks – nur in dieser Zeile
  /// gesucht, sonst fände sie sich irgendwo sonst auf dem Bildschirm.
  Finder zahlNeben(String titel) => find.descendant(
        of: find.ancestor(of: find.text(titel), matching: find.byType(Row)).first,
        matching: find.byType(Text),
      );

  void erwarteZeile(String titel, String zahl) {
    final texte = zahlNeben(titel)
        .evaluate()
        .map((e) => (e.widget as Text).data)
        .toList();
    expect(texte, contains(zahl),
        reason: 'in der Zeile „$titel" sollte $zahl stehen, da steht $texte');
  }

  HiveModel volk(String id, {String? art, String stand = 'aktiv'}) =>
      HiveModel(
        id: id,
        number: int.parse(id.substring(1)),
        kind: art,
        qrId: 'hive-$id',
        location: 'Hausstand',
        status: stand,
        createdAt: jetzt,
      );

  StockItemModel glasPosten(String id, String sorte, int groesse) =>
      StockItemModel(
        id: id,
        name: '',
        category: StockCategories.honey,
        unit: StockCategories.piece,
        variety: sorte,
        jarSizeG: groesse,
        createdAt: jetzt,
      );

  group('Die Zeile „Rechnungen gestellt"', () {
    testWidgets('zählt nur gestellte Rechnungen', (tester) async {
      await seed(tester, dokumente: [
        dokumentZeile(
            id: 'r1', nummer: 'RE-1', typ: 'invoice', stand: 'sent', summe: 10),
        dokumentZeile(
            id: 'r2', nummer: 'RE-2', typ: 'invoice', stand: 'sent', summe: 20),
        // Bezahlt ist nicht mehr gestellt – die wartet auf nichts.
        dokumentZeile(
            id: 'r3', nummer: 'RE-3', typ: 'invoice', stand: 'paid', summe: 30),
        // Ein Entwurf ist noch nicht heraus.
        dokumentZeile(
            id: 'r4',
            nummer: 'RE-4',
            typ: 'invoice',
            stand: 'draft',
            summe: 40),
        // Und ein verschicktes Angebot ist keine Rechnung.
        dokumentZeile(
            id: 'a1', nummer: 'AN-1', typ: 'quote', stand: 'sent', summe: 50),
      ]);
      await oeffne(tester);

      await wartenAuf(tester, find.text('Rechnungen gestellt'),
          warum: 'die Zeile im Block');
      erwarteZeile('Rechnungen gestellt', '2');
    });
  });

  group('Der Abschnitt „Offene Rechnungen"', () {
    testWidgets('nennt den Kunden, der noch zahlen muss, auf einer eigenen '
        'Zeile', (tester) async {
      // Die Frage an einer offenen Rechnung ist „wer schuldet noch?".
      // Standen Nummer und Name zusammen auf einer Zeile, schnitt die
      // Kürzung genau den Namen weg.
      await seed(
        tester,
        kunden: [
          CustomerModel(
            id: 'kunde-1',
            name: 'Hofladen Meyer am langen Weg',
            street: 'Straße 2',
            zipcode: '54321',
            city: 'Stadt',
            createdAt: jetzt,
          ),
        ],
        dokumente: [
          dokumentZeile(
              id: 'r1',
              nummer: 'RE-2026-001',
              typ: 'invoice',
              stand: 'sent',
              summe: 120),
        ],
      );
      await oeffne(tester);

      await wartenAuf(tester, find.text('Offene Rechnungen (1)'),
          warum: 'der Abschnitt');
      final name = find.text('Hofladen Meyer am langen Weg');
      expect(name, findsOneWidget,
          reason: 'der Name steht ungekürzt und für sich');
      // Und die Nummer steht weiterhin da, nur klein darunter.
      final zeile =
          find.ancestor(of: name, matching: find.byType(InkWell)).first;
      expect(
          find.descendant(
              of: zeile, matching: find.textContaining('RE-2026-001')),
          findsOneWidget);
    });
  });

  group('Die Honig-Tabelle', () {
    testWidgets('zeigt je Sorte die kg im Eimer und die Gläser im Lager',
        (tester) async {
      await seed(
        tester,
        eimer: [
          HoneyBucketModel(
            id: 'e1',
            code: 'FR-001',
            number: 1,
            variety: HoneyVarieties.spring,
            harvestDate: jetzt,
            filledKg: 70,
            state: HoneyStates.readyToBottle,
            createdAt: jetzt,
          ),
          HoneyBucketModel(
            id: 'e2',
            code: 'SO-001',
            number: 2,
            variety: HoneyVarieties.summer,
            harvestDate: jetzt,
            filledKg: 24.5,
            state: HoneyStates.readyToBottle,
            createdAt: jetzt,
          ),
        ],
        posten: [
          glasPosten('p1', HoneyVarieties.spring, 500),
          glasPosten('p2', HoneyVarieties.spring, 250),
        ],
        bestand: {'p1': 70, 'p2': 20},
      );
      await oeffne(tester);

      await wartenAuf(tester, find.text('Frühjahrsblüte'),
          warum: 'die Honig-Tabelle');
      expect(find.text('Eimer'), findsOneWidget);
      expect(find.text('Gläser'), findsOneWidget);
      // Beide Glasgrößen derselben Sorte in einer Zahl: 70 × 500 g und
      // 20 × 250 g sind 90 Gläser Frühjahrsblüte.
      erwarteZeile('Frühjahrsblüte', '70 kg');
      erwarteZeile('Frühjahrsblüte', '90');
      // Von der Sommerblüte ist noch kein Glas abgefüllt.
      erwarteZeile('Sommerblüte', '24,5 kg');
      erwarteZeile('Sommerblüte', '–');
    });

    testWidgets('ohne Honig im Haus steht keine leere Tabelle da',
        (tester) async {
      await seed(tester, voelker: [volk('v1', art: HiveKinds.production)]);
      await oeffne(tester);

      await wartenAuf(tester, find.text('Völker'), warum: 'der Block');
      expect(find.text('Eimer'), findsNothing,
          reason: 'eine Tabelle ohne Zeilen ist keine Auskunft');
      expect(find.text('Gläser'), findsNothing);
    });
  });

  group('Die Völker', () {
    testWidgets('zählen je Art, abgegebene bleiben draußen', (tester) async {
      await seed(tester, voelker: [
        volk('v1', art: HiveKinds.production),
        volk('v2', art: HiveKinds.production),
        volk('v3', art: HiveKinds.nucleus),
        volk('v4'),
        volk('v5', art: HiveKinds.production, stand: 'abgegeben'),
      ]);
      await oeffne(tester);

      await wartenAuf(tester, find.text('Völker'), warum: 'die Völker-Spalte');
      // Vier aktive – das abgegebene steht nicht mehr im Stand.
      erwarteZeile('Völker', '4');
      // Die Kurzform nur für die drei bekannten Arten.
      erwarteZeile('WV', '2');
      erwarteZeile('Ableger', '1');
      erwarteZeile(HiveKinds.unset, '1');
    });

    testWidgets('eine eigene Art steht ungekürzt da', (tester) async {
      await seed(tester, voelker: [volk('v1', art: 'Zuchtvolk')]);
      await oeffne(tester);

      await wartenAuf(tester, find.text('Zuchtvolk'),
          warum: 'die selbst eingetragene Art');
      erwarteZeile('Zuchtvolk', '1');
    });

    testWidgets('ohne Volk sagt es die Spalte', (tester) async {
      await seed(tester);
      await oeffne(tester);

      await wartenAuf(tester, find.text('noch keine'),
          warum: 'der Hinweis in der leeren Spalte');
      erwarteZeile('Völker', '0');
    });
  });
}
