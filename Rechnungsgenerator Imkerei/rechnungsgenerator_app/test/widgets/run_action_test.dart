// Dieser Test braucht die Testhaken der Datenbank.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/run_action_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Handlung ausführen": eintippen, die Buchungen sehen, buchen.
///
/// Der Bildschirm stand bisher nur im Aufbautest – er ging auf, und das war
/// alles, was geprüft wurde. Gebucht wird hier aber ins Lager, und zwar
/// genau das, was in der Liste steht. Dass Liste und Buchung dasselbe sagen,
/// ist die Zusage dieses Bildschirms; geprüft war sie nicht.
///
/// Geprüft wird darum der ganze Weg: welche Handlungen angeboten werden, was
/// gefragt wird (Größe nur, wenn eine Regel sie verlangt), was in der Liste
/// steht, was bei einer Lücke dasteht, wen die App fragt, wenn mehrere
/// Posten passen – und was am Ende wirklich im Lager gebucht ist.
///
/// **Alles, was die Platte anfasst, läuft in [WidgetTester.runAsync].** Das
/// gilt hier auch für die Saat und den Aufbau: Im Testkörper steht die Uhr
/// still, und was dort an echtem Datei-I/O angestoßen wird, kommt nie
/// zurück – der Bildschirm bliebe für immer auf dem Ladekringel stehen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  /// Eine Handlung, die es in der Werkseinstellung nicht gibt.
  ///
  /// Die App liefert nur das Abfüllen mit, und das steht hier mit Absicht
  /// nicht zur Wahl – es braucht einen Eimer. Alles, was dieser Bildschirm
  /// kann, hängt also an einer selbst angelegten Handlung.
  const kerzen = 'kerzen';

  /// Die Handlung ins Verzeichnis schreiben, damit sie eine Beschriftung hat.
  void handlungAnlegen() {
    BookingActions.catalog.apply(const [
      CatalogEntry(
        catalog: Catalogs.bookingAction,
        key: BookingActions.bottling,
        label: 'Abfüllen',
        sortOrder: 0,
        builtIn: true,
      ),
      CatalogEntry(
        catalog: Catalogs.bookingAction,
        key: kerzen,
        label: 'Kerzen ziehen',
        sortOrder: 1,
      ),
    ]);
  }

  Future<void> postenAnlegen({
    required String id,
    required String name,
    required String gruppe,
    String? sorte,
    int? groesse,
  }) =>
      datenbank.insertStockItem(StockItemModel(
        id: id,
        name: name,
        category: gruppe,
        unit: 'Stk',
        variety: sorte,
        jarSizeG: groesse,
        createdAt: DateTime(2026, 3, 1),
      ));

  /// Eine Regel-Zeile für „Kerzen ziehen".
  Future<void> regelAnlegen(
    Database db, {
    required String id,
    required String gruppe,
    int? groesse,
    bool mitGroesse = false,
    bool mitSorte = false,
    double jeStueck = 1,
    bool zugang = false,
    int reihenfolge = 0,
  }) =>
      db.insert(
        'booking_rules',
        BookingRuleModel(
          id: id,
          action: kerzen,
          scopeSizeG: groesse,
          targetKind: BookingTargets.category,
          category: gruppe,
          matchSize: mitGroesse,
          matchVariety: mitSorte,
          quantity: jeStueck,
          isInbound: zugang,
          sortOrder: reihenfolge,
          createdAt: DateTime(2026, 3, 1),
        ).toMap(),
      );

  /// Säen und den Bildschirm aufbauen – beides mit echter Uhr.
  Future<Database> starten(
    WidgetTester tester, {
    String? handlung,
    Future<void> Function(Database db)? saat,
  }) async {
    late Database db;
    await tester.runAsync(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      if (saat != null) await saat(db);
    });
    addTearDown(() async {
      BookingActions.catalog.useDefaults();
      datenbank.databaseForTests = null;
      await db.close();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: RunActionScreen(action: handlung),
      ));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));
    return db;
  }

  /// Tippt auf etwas und lässt die Platte danach zu Wort kommen.
  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.runAsync(() async {
      await tester.tap(was);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Die Lagerbuchungen, gelesen mit echter Uhr.
  ///
  /// Gelesen wird roh aus der Tabelle: Der Dienst holt Buchungen nur je
  /// Posten, und damit ließe sich „es wurde gar nichts gebucht" nicht
  /// prüfen.
  Future<List<StockMovementModel>> buchungen(
      WidgetTester tester, Database db) async {
    var alle = const <StockMovementModel>[];
    await tester.runAsync(() async {
      final zeilen = await db.query('stock_movements');
      alle = zeilen.map(StockMovementModel.fromMap).toList(growable: false);
    });
    return alle;
  }

  group('Die Auswahl der Handlung', () {
    testWidgets('ohne eigene Handlung steht da, wo man eine anlegt',
        (tester) async {
      await starten(tester);

      expect(find.textContaining('noch keine eigene Handlung angelegt'),
          findsOneWidget);
      expect(find.textContaining('Handlungen am Lager'), findsOneWidget);
      // Ohne Handlung kein Knopf, der nichts tun könnte.
      expect(find.text('Buchen'), findsNothing);
    });

    testWidgets('das Abfüllen steht nicht zur Wahl', (tester) async {
      handlungAnlegen();
      await starten(tester);

      expect(find.text('Kerzen ziehen'), findsOneWidget);
      expect(find.text('Abfüllen'), findsNothing);
    });
  });

  group('Die Liste der Buchungen', () {
    testWidgets('zeigt Abgang und Zugang mit Menge', (tester) async {
      handlungAnlegen();
      await starten(tester, handlung: kerzen, saat: (db) async {
        await postenAnlegen(
            id: 'wachs', name: 'Wachs', gruppe: StockCategories.other);
        await postenAnlegen(
            id: 'docht', name: 'Docht', gruppe: StockCategories.cartons);
        await regelAnlegen(db,
            id: 'r1', gruppe: StockCategories.other, jeStueck: 2);
        await regelAnlegen(db,
            id: 'r2',
            gruppe: StockCategories.cartons,
            zugang: true,
            reihenfolge: 1);
      });

      await tester.enterText(find.byType(TextField).first, '3');
      await tester.pump();

      expect(find.text('− 6'), findsOneWidget);
      expect(find.text('+ 3'), findsOneWidget);
      expect(find.text('Wachs'), findsOneWidget);
      expect(find.text('Docht'), findsOneWidget);
    });

    testWidgets('sagt es, wenn für die Handlung keine Regel steht',
        (tester) async {
      // Die Handlung steht im Verzeichnis, aber keine Zeile sagt, was bei
      // ihr abgeht oder entsteht.
      handlungAnlegen();
      await starten(tester, handlung: kerzen);

      expect(find.textContaining('keine Regel'), findsOneWidget);
    });

    testWidgets('fragt nach der Größe nur, wenn eine Zeile sie verlangt',
        (tester) async {
      handlungAnlegen();
      await starten(tester, handlung: kerzen, saat: (db) async {
        await regelAnlegen(db, id: 'r1', gruppe: StockCategories.other);
      });

      expect(find.text('Welche Größe?'), findsNothing);
      expect(find.text('Welche Sorte?'), findsNothing);
    });

    testWidgets('fragt nach Größe und Sorte, wenn die Haken stehen',
        (tester) async {
      handlungAnlegen();
      await starten(tester, handlung: kerzen, saat: (db) async {
        await postenAnlegen(
            id: 'glas500',
            name: '',
            gruppe: StockCategories.jars,
            groesse: 500);
        await regelAnlegen(db,
            id: 'r1',
            gruppe: StockCategories.jars,
            mitGroesse: true,
            mitSorte: true);
      });

      expect(find.text('Welche Größe?'), findsOneWidget);
      expect(find.text('Welche Sorte?'), findsOneWidget);
    });
  });

  group('Was fehlt, steht dabei', () {
    testWidgets('eine Zeile ohne Posten lässt ihn anlegen', (tester) async {
      handlungAnlegen();
      await starten(tester, handlung: kerzen, saat: (db) async {
        await regelAnlegen(db, id: 'r1', gruppe: StockCategories.other);
      });

      // Kein Posten dieser Gruppe: die Zeile steht da und sagt, was fehlt.
      expect(find.text('anlegen'), findsOneWidget);
    });

    testWidgets('ohne buchbare Zeile wird nicht gebucht', (tester) async {
      handlungAnlegen();
      final db = await starten(tester, handlung: kerzen, saat: (db) async {
        await regelAnlegen(db, id: 'r1', gruppe: StockCategories.other);
      });

      await tippen(tester, find.text('Buchen'));

      expect(find.textContaining('Keine Zeile lässt sich buchen'),
          findsOneWidget);
      expect(await buchungen(tester, db), isEmpty);
    });

    testWidgets('mehrere passende Posten werden gefragt, nicht geraten',
        (tester) async {
      handlungAnlegen();
      final db = await starten(tester, handlung: kerzen, saat: (db) async {
        await postenAnlegen(
            id: 'w1', name: 'Wachs hell', gruppe: StockCategories.other);
        await postenAnlegen(
            id: 'w2', name: 'Wachs dunkel', gruppe: StockCategories.other);
        await regelAnlegen(db, id: 'r1', gruppe: StockCategories.other);
      });

      // Beide stehen als Frage da – und keiner ist vorausgewählt.
      expect(find.text('Wachs hell'), findsOneWidget);
      expect(find.text('Wachs dunkel'), findsOneWidget);

      await tippen(tester, find.text('Wachs dunkel'));
      await tippen(tester, find.text('Buchen'));

      final gebucht = await buchungen(tester, db);
      expect(gebucht.length, 1);
      expect(gebucht.first.itemId, 'w2');
    });
  });

  group('Buchen', () {
    testWidgets('bucht genau das, was in der Liste stand', (tester) async {
      handlungAnlegen();
      final db = await starten(tester, handlung: kerzen, saat: (db) async {
        await postenAnlegen(
            id: 'wachs', name: 'Wachs', gruppe: StockCategories.other);
        await postenAnlegen(
            id: 'kerze', name: 'Kerze', gruppe: StockCategories.cartons);
        await regelAnlegen(db,
            id: 'r1', gruppe: StockCategories.other, jeStueck: 2);
        await regelAnlegen(db,
            id: 'r2',
            gruppe: StockCategories.cartons,
            zugang: true,
            reihenfolge: 1);
      });

      await tester.enterText(find.byType(TextField).first, '4');
      await tester.pump();
      await tippen(tester, find.text('Buchen'));

      final gebucht = await buchungen(tester, db);
      expect(gebucht.length, 2);
      final wachs = gebucht.firstWhere((b) => b.itemId == 'wachs');
      final kerze = gebucht.firstWhere((b) => b.itemId == 'kerze');
      expect(wachs.quantity, -8);
      expect(kerze.quantity, 4);
    });

    testWidgets('ohne Stückzahl ist der Knopf aus', (tester) async {
      handlungAnlegen();
      await starten(tester, handlung: kerzen, saat: (db) async {
        await postenAnlegen(
            id: 'wachs', name: 'Wachs', gruppe: StockCategories.other);
        await regelAnlegen(db, id: 'r1', gruppe: StockCategories.other);
      });

      await tester.enterText(find.byType(TextField).first, '0');
      await tester.pump();

      final knopf = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Buchen'));
      expect(knopf.onPressed, isNull);
    });
  });
}
