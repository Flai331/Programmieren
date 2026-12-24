import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/address_book_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Adressbuch: die Kunden, die auf den Rechnungen stehen.
///
/// Die Kundennummer ist das Stück, an dem hier am meisten hängt: Sie wird
/// von der App vergeben, wenn das Feld leer bleibt, und sie steht danach
/// auf jeder Rechnung. Zwei Kunden mit derselben Nummer fallen erst auf dem
/// Papier auf. Was der Dienst darunter rechnet, steht in
/// `customer_number_test`; hier wird geprüft, dass der Bildschirm ihn
/// richtig fragt und seine Antwort auch zeigt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late Database db;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 44),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  });

  Future<void> kundeAnlegen(
    String id,
    String name, {
    int? nummer,
    String strasse = '',
    String plz = '',
    String ort = '',
  }) => datenbank.insertCustomer(CustomerModel(
        id: id,
        customerNumber: nummer,
        name: name,
        street: strasse,
        zipcode: plz,
        city: ort,
        createdAt: DateTime(2026, 3, 1),
      ));

  /// Baut das Adressbuch auf, nachdem [vorher] gesät hat.
  ///
  /// Gelesen wird wirklich von der Platte: Bei gestellter Uhr käme das
  /// Laden nie zurück und es bliebe beim Ladekringel.
  Future<void> aufbauen(
    WidgetTester tester, [
    Future<void> Function()? vorher,
  ]) async {
    await tester.runAsync(() async {
      if (vorher != null) await vorher();
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AddressBookScreen())),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    await tester.pump();
  }

  /// Tippt und wartet, bis die Datenbank geantwortet und die Oberfläche
  /// sich fertig aufgefahren hat.
  ///
  /// Die Uhr muss dabei mitlaufen: Ein Menü, das noch aufklappt, ist für
  /// einen Fingertipp noch nicht da.
  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.tap(was);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() async {
        await tester.pump(const Duration(milliseconds: 60));
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
    }
    await tester.pump();
  }

  Future<List<CustomerModel>> kunden(WidgetTester tester) async {
    var alle = const <CustomerModel>[];
    await tester.runAsync(() async => alle = await datenbank.getAllCustomers());
    return alle;
  }

  Future<void> schreiben(WidgetTester tester, String feld, String text) =>
      tester.enterText(find.widgetWithText(TextField, feld), text);

  group('Das leere Adressbuch', () {
    testWidgets('bietet den Knopf an, mit dem es anfängt', (tester) async {
      await aufbauen(tester);

      expect(find.text('Adressbuch ist leer'), findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Adresse hinzufügen'),
        findsOneWidget,
      );
    });
  });

  group('Die Liste', () {
    testWidgets('zeigt Nummer, Straße und Ort unter dem Namen', (
      tester,
    ) async {
      await aufbauen(
        tester,
        () => kundeAnlegen(
          'k1',
          'Hofladen Meyer',
          nummer: 7,
          strasse: 'Dorfstraße 3',
          plz: '31275',
          ort: 'Lehrte',
        ),
      );

      expect(find.text('Hofladen Meyer'), findsOneWidget);
      expect(
        find.text('Kd.-Nr. 7\nDorfstraße 3\n31275 Lehrte'),
        findsOneWidget,
      );
      // Der Kreis trägt den ersten Buchstaben.
      expect(find.text('H'), findsOneWidget);
    });

    testWidgets('kommt ohne Anschrift aus', (tester) async {
      await aufbauen(tester, () => kundeAnlegen('k1', 'Marktkunde'));

      // Keine Straße, kein Ort: Es darf keine Zeile aus Leerzeichen
      // dastehen, nur die Nummer.
      expect(find.text('Kd.-Nr. 1'), findsOneWidget);
    });

    testWidgets('zählt eine Straße aus Leerzeichen nicht als Zeile', (
      tester,
    ) async {
      await aufbauen(
        tester,
        () => kundeAnlegen('k1', 'Marktkunde', strasse: '   '),
      );

      // Aus einem älteren Build können solche Zeilen in der Datenbank
      // stehen: Sie dürfen in der Liste keine leere Zeile aufmachen.
      expect(find.text('Kd.-Nr. 1'), findsOneWidget);
    });
  });

  group('Einen Kunden anlegen', () {
    Future<void> maskeAufmachen(WidgetTester tester) => tippen(
          tester,
          find.widgetWithText(ElevatedButton, 'Adresse hinzufügen'),
        );

    testWidgets('vergibt die Kundennummer selbst', (tester) async {
      await aufbauen(tester, () => kundeAnlegen('k1', 'Hofladen Meyer'));

      await tippen(tester, find.byType(FloatingActionButton));
      await schreiben(tester, 'Firma / Name *', 'Imkerverein');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      final alle = await kunden(tester);
      expect(alle, hasLength(2));
      // Der erste bekam die 1, der zweite muss die 2 bekommen — nicht noch
      // einmal die 1.
      expect(
        {for (final k in alle) k.name: k.customerNumber},
        {'Hofladen Meyer': 1, 'Imkerverein': 2},
      );
    });

    testWidgets('nimmt eine selbst getippte Nummer', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Kundennummer', '42');
      await schreiben(tester, 'Firma / Name *', 'Hofladen Meyer');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect((await kunden(tester)).single.customerNumber, 42);
    });

    testWidgets('legt keinen Kunden ohne Namen an', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.text('Name erforderlich'), findsOneWidget);
      expect(await kunden(tester), isEmpty);
    });

    testWidgets('zählt Leerzeichen nicht als Namen', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      // Ein Kunde, dessen Name aus Leerzeichen besteht, stünde in der Liste
      // als leere Zeile und auf der Rechnung als leerer Empfänger.
      await schreiben(tester, 'Firma / Name *', '   ');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.text('Name erforderlich'), findsOneWidget);
      expect(await kunden(tester), isEmpty);
    });

    testWidgets('speichert den Namen ohne die Leerzeichen am Rand', (
      tester,
    ) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Firma / Name *', '  Hofladen Meyer  ');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect((await kunden(tester)).single.name, 'Hofladen Meyer');
    });
  });

  group('Einen Kunden ändern', () {
    Future<void> menue(WidgetTester tester, String eintrag) async {
      await tippen(tester, find.byType(PopupMenuButton<String>));
      await tippen(tester, find.text(eintrag).last);
    }

    testWidgets('speichert die geänderte Anschrift', (tester) async {
      await aufbauen(
        tester,
        () => kundeAnlegen('k1', 'Hofladen Meyer', nummer: 7),
      );
      await menue(tester, 'Bearbeiten');

      await schreiben(tester, 'Straße & Hausnummer', 'Dorfstraße 3');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Speichern'));

      final alle = await kunden(tester);
      expect(alle.single.street, 'Dorfstraße 3');
      // Die Nummer bleibt, was sie war: Sie steht schon auf Rechnungen.
      expect(alle.single.customerNumber, 7);
      expect(find.textContaining('Dorfstraße 3'), findsOneWidget);
    });

    testWidgets('fragt vor dem Löschen und nennt den Namen', (tester) async {
      await aufbauen(tester, () => kundeAnlegen('k1', 'Hofladen Meyer'));
      await menue(tester, 'Löschen');

      expect(
        find.text('„Hofladen Meyer“ wirklich löschen?'),
        findsOneWidget,
      );
      expect(await kunden(tester), hasLength(1));
    });

    testWidgets('nimmt ihn erst nach dem zweiten Tippen weg', (tester) async {
      await aufbauen(tester, () => kundeAnlegen('k1', 'Hofladen Meyer'));
      await menue(tester, 'Löschen');

      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));

      expect(await kunden(tester), isEmpty);
      expect(find.text('Adressbuch ist leer'), findsOneWidget);
    });

    testWidgets('bricht das Löschen ab, ohne etwas wegzunehmen', (
      tester,
    ) async {
      await aufbauen(tester, () => kundeAnlegen('k1', 'Hofladen Meyer'));
      await menue(tester, 'Löschen');

      await tippen(tester, find.widgetWithText(TextButton, 'Abbrechen'));

      expect(await kunden(tester), hasLength(1));
      expect(find.text('Hofladen Meyer'), findsOneWidget);
    });
  });
}
