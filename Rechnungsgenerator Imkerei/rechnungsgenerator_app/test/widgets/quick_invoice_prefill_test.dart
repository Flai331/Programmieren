import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/quick_invoice_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/widget_fixtures.dart';

/// Die Schnellrechnung, geöffnet von einem Schnellknopf auf dem
/// Startbildschirm.
///
/// Der Knopf **legt nichts an**: Kunde und Posten stehen schon darauf, und
/// der Imker sieht die Rechnung noch einmal, bevor sie entsteht. Hier steht
/// fest, dass die Vorbelegung ankommt – und dass sie nicht gilt, wenn der
/// Kunde inzwischen gelöscht ist.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  Future<void> seed(WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      await datenbank.insertCustomer(CustomerModel(
        id: 'k1',
        name: 'Hofladen Meyer',
        street: 'Weg 1',
        zipcode: '26123',
        city: 'Oldenburg',
        createdAt: DateTime(2026, 1, 1),
      ));
      // Zwei vergangene Rechnungen – daraus kommen die üblichen Posten.
      for (var i = 1; i <= 2; i++) {
        await datenbank.insertInvoice(beleg(
            id: 'r$i',
            kunde: 'k1',
            datum: DateTime(2026, 5, i),
            stand: 'paid'));
        await datenbank.insertInvoiceItem(posten(
            beleg: 'r$i', text: 'Sommerblüte 500 g', menge: 12));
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

  Future<void> oeffne(WidgetTester tester, Widget bildschirm) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: bildschirm));
    await tester.pump();
  }

  testWidgets('vom Schnellknopf stehen Kunde und Menge schon da',
      (tester) async {
    await seed(tester);
    await oeffne(
      tester,
      QuickInvoiceScreen(
        startCustomerId: 'k1',
        startItemKey: QuickItem.keyOf('Sommerblüte 500 g', 'Stk'),
        startQuantity: 12,
      ),
    );

    await wartenAuf(tester, find.text('Hofladen Meyer'),
        warum: 'der Kunde aus dem Widget');
    // Keine Kundenfrage: Der Kunde steht schon, und ein Dialog davor wäre
    // ein Schritt, den der Knopf gerade erspart.
    expect(find.text('Kunde wählen'), findsNothing);
    // Die Menge steht am Posten – also ist der Knopf gewählt.
    expect(find.text('12 Stk'), findsOneWidget,
        reason: 'die Menge aus dem Widget');
  });

  testWidgets('ein gelöschter Kunde führt zurück zur Kundenfrage',
      (tester) async {
    // Lieber nachfragen als eine Rechnung auf einen Namen schreiben, den es
    // nicht mehr gibt.
    await seed(tester);
    await oeffne(
      tester,
      QuickInvoiceScreen(
        startCustomerId: 'weg',
        startItemKey: QuickItem.keyOf('Sommerblüte 500 g', 'Stk'),
        startQuantity: 12,
      ),
    );

    await wartenAuf(tester, find.text('Kunde wählen'),
        warum: 'die Frage nach dem Kunden');
    expect(find.text('Hofladen Meyer'), findsNothing);
  });

  testWidgets('ein Posten, den es nicht mehr gibt, legt keine Menge',
      (tester) async {
    // Gezählt wird beim Anlegen über die angezeigten Knöpfe. Eine Menge
    // ohne Knopf wäre eine Zahl, die niemand sieht.
    await seed(tester);
    await oeffne(
      tester,
      QuickInvoiceScreen(
        startCustomerId: 'k1',
        startItemKey: QuickItem.keyOf('Gibt es nicht', 'Stk'),
        startQuantity: 12,
      ),
    );

    await wartenAuf(tester, find.text('Hofladen Meyer'),
        warum: 'der Kunde aus dem Widget');
    expect(find.text('12 Stk'), findsNothing);
  });
}
