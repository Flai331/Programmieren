import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/home_widget_service.dart';

import '../support/widget_fixtures.dart';

void main() {
  group('HomeWidgetTap.fromMap', () {
    test('liest Kunde, Posten und Menge', () {
      final tipp = HomeWidgetTap.fromMap(const {
        'customerId': 'k1',
        'itemKey': 'raps 250 g|stk',
        'quantity': 12.0,
      });
      expect(tipp, isNotNull);
      expect(tipp!.customerId, 'k1');
      expect(tipp.itemKey, 'raps 250 g|stk');
      expect(tipp.quantity, 12);
    });

    test('ohne Tipp kommt nichts zurück', () {
      expect(HomeWidgetTap.fromMap(null), isNull);
    });

    test('ohne Kunde oder Posten kommt nichts zurück', () {
      // Lieber nichts öffnen als die Schnellrechnung mit halben Angaben.
      expect(HomeWidgetTap.fromMap(const {'itemKey': 'raps 250 g|stk'}), isNull);
      expect(HomeWidgetTap.fromMap(const {'customerId': 'k1'}), isNull);
      expect(
          HomeWidgetTap.fromMap(
              const {'customerId': '', 'itemKey': 'raps 250 g|stk'}),
          isNull);
      expect(
          HomeWidgetTap.fromMap(const {'customerId': 'k1', 'itemKey': ''}),
          isNull);
    });

    test('eine fehlende oder unbrauchbare Menge wird eine', () {
      // Eine Menge null wäre eine Nullzeile auf der Rechnung.
      expect(
          HomeWidgetTap.fromMap(
                  const {'customerId': 'k1', 'itemKey': 'raps 250 g|stk'})!
              .quantity,
          1);
      expect(
          HomeWidgetTap.fromMap(const {
            'customerId': 'k1',
            'itemKey': 'raps 250 g|stk',
            'quantity': 0,
          })!
              .quantity,
          1);
      expect(
          HomeWidgetTap.fromMap(const {
            'customerId': 'k1',
            'itemKey': 'raps 250 g|stk',
            'quantity': -3,
          })!
              .quantity,
          1);
      expect(
          HomeWidgetTap.fromMap(const {
            'customerId': 'k1',
            'itemKey': 'raps 250 g|stk',
            'quantity': 'viel',
          })!
              .quantity,
          1);
    });

    test('eine ganze Zahl von Android wird eine Menge', () {
      // Android gibt bei runden Mengen ein int herüber.
      final tipp = HomeWidgetTap.fromMap(const {
        'customerId': 'k1',
        'itemKey': 'raps 250 g|stk',
        'quantity': 6,
      });
      expect(tipp!.quantity, 6);
    });
  });

  group('HomeWidgetService.takeTap', () {
    tearDown(() => HomeWidgetService.takeTapFn = null);

    test('gibt den wartenden Tipp heraus', () async {
      HomeWidgetService.takeTapFn = () async => const {
            'customerId': 'k1',
            'itemKey': 'raps 250 g|stk',
            'quantity': 6,
          };
      final tipp = await HomeWidgetService.takeTap();
      expect(tipp!.customerId, 'k1');
      expect(tipp.quantity, 6);
    });

    test('ein Fehler auf der Android-Seite bricht nichts ab', () async {
      // Ein Widget, das nicht antwortet, darf die App nicht aufhalten.
      HomeWidgetService.takeTapFn = () async => throw Exception('kaputt');
      expect(await HomeWidgetService.takeTap(), isNull);
    });
  });

  group('HomeWidgetService.refresh', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });

    final datenbank = DatabaseService();

    Future<void> frischeDb() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 36));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
    }

    tearDown(() => HomeWidgetService.pushFn = null);

    test('legt die Zahlen und die Knöpfe als JSON ab', () async {
      await frischeDb();
      await datenbank.insertCustomer(CustomerModel(
        id: 'k1',
        name: 'Hofladen Meyer',
        street: 'Weg 1',
        zipcode: '26123',
        city: 'Oldenburg',
        createdAt: DateTime(2026, 1, 1),
      ));
      await datenbank.insertInvoice(beleg(
          id: 'r1',
          kunde: 'k1',
          datum: DateTime(2026, 6, 1),
          stand: 'sent',
          summe: 120));
      await datenbank.insertInvoiceItem(posten(
          beleg: 'r1', text: 'Sommerblüte 500 g', menge: 12));

      String? abgelegt;
      HomeWidgetService.pushFn = (zustand) async => abgelegt = zustand;
      await HomeWidgetService.refresh(db: datenbank);

      expect(abgelegt, isNotNull, reason: 'Android bekommt den Zustand');
      final karte = jsonDecode(abgelegt!) as Map<String, Object?>;
      expect(karte['openCount'], 1);
      expect(karte['openTotalLabel'], '120,00\u00A0€');
      expect(karte['openNames'], ['Hofladen Meyer']);
      final knoepfe = karte['buttons'] as List;
      expect(knoepfe, hasLength(1));
      expect((knoepfe.first as Map)['label'], '12 × Sommerblüte 500 g');
      expect((knoepfe.first as Map)['customerName'], 'Hofladen Meyer');
    });

    test('eine gespeicherte Rechnung legt die Zahlen von selbst ab', () async {
      // Die Regel sitzt in der Datenbank-Schicht: Acht Stellen schreiben
      // Rechnungen, und in jeder daran zu denken wäre eine zu viel.
      await frischeDb();
      var rufe = 0;
      DatabaseService.onInvoicesChanged = () => rufe++;
      addTearDown(() => DatabaseService.onInvoicesChanged = null);

      await datenbank.insertInvoice(beleg(
          id: 'r1',
          kunde: 'k1',
          datum: DateTime(2026, 6, 1),
          stand: 'draft'));
      expect(rufe, 1, reason: 'angelegt');
      await datenbank.updateInvoiceStatus('r1', 'sent');
      expect(rufe, 2, reason: 'Stand gewechselt');
      // Bearbeiten geht über denselben Weg wie Anlegen: `insertInvoice`
      // ersetzt die Zeile mit derselben Kennung. Zwei Wege zum selben Ziel
      // gab es bis Build 92, benutzt wurde nur dieser.
      await datenbank.insertInvoice(beleg(
          id: 'r1',
          kunde: 'k1',
          datum: DateTime(2026, 6, 1),
          stand: 'sent',
          summe: 150));
      expect(rufe, 3, reason: 'geändert');
      await datenbank.deleteInvoice('r1');
      expect(rufe, 4, reason: 'gelöscht');
    });

    test('ein Fehler beim Ablegen bricht nichts ab', () async {
      // Sonst stünde nach einer gespeicherten Rechnung eine Fehlermeldung
      // da, deren Grund das Widget ist.
      await frischeDb();
      HomeWidgetService.pushFn = (zustand) async => throw Exception('kaputt');
      await HomeWidgetService.refresh(db: datenbank);
    });
  });
}
