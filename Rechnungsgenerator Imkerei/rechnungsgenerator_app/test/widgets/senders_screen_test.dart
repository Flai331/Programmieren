import 'package:beebrain/models/sender_model.dart';
import 'package:beebrain/screens/senders_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Absenderanschriften: von wo ein Beleg kommt.
///
/// Zwei Dinge hängen allein an diesem Bildschirm: Eine Anschrift ist nur
/// ganz oder gar nicht brauchbar — eine halbe auf dem Umschlag ist
/// schlimmer als keine —, und beim Löschen muss dastehen, was mit den
/// Belegen geschieht, die ihn tragen. Beides wird hier getippt, nicht
/// gerechnet.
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

  Future<void> absenderAnlegen(
    String id,
    String name, {
    String strasse = 'Dorfstraße 3',
    String plz = '31275',
    String ort = 'Lehrte',
  }) => datenbank.insertSender(SenderModel(
        id: id,
        name: name,
        street: strasse,
        zipcode: plz,
        city: ort,
        createdAt: DateTime(2026, 3, 1),
      ));

  /// Eine Rechnung auf [absenderId] ausstellen — damit der Absender zählt.
  Future<void> rechnungMit(String absenderId) => db.insert('invoices', {
        'id': 'r-$absenderId',
        'invoice_number': 'RE-2026-001',
        'customer_id': 'k1',
        'date': DateTime(2026, 5, 2).toIso8601String(),
        'sender_id': absenderId,
        'created_at': DateTime(2026, 5, 2).toIso8601String(),
      });

  /// Baut die Liste auf, nachdem [vorher] gesät hat.
  ///
  /// Gelesen wird wirklich von der Platte: Bei gestellter Uhr käme das
  /// Laden nie zurück und es bliebe beim Ladekringel.
  Future<void> aufbauen(
    WidgetTester tester, [
    Future<void> Function()? vorher,
  ]) async {
    await tester.runAsync(() async {
      if (vorher != null) await vorher();
      await tester.pumpWidget(const MaterialApp(home: SendersScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    await tester.pump();
  }

  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.tap(was);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() async {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump();
      });
    }
    await tester.pump();
  }

  Future<List<SenderModel>> absender(WidgetTester tester) async {
    var alle = const <SenderModel>[];
    await tester.runAsync(() async => alle = await datenbank.getAllSenders());
    return alle;
  }

  Future<void> schreiben(WidgetTester tester, String feld, String text) =>
      tester.enterText(find.widgetWithText(TextField, feld), text);

  group('Die leere Liste', () {
    testWidgets('sagt, dass der Normalfall keine Zeile braucht', (
      tester,
    ) async {
      await aufbauen(tester);

      expect(
        find.textContaining('Noch keine abweichende Anschrift'),
        findsOneWidget,
      );
      // Ohne Auswahl nimmt jeder Beleg die Betriebsanschrift — das muss
      // dastehen, sonst legt er hier seine eigene noch einmal an.
      expect(
        find.textContaining('nimmt jede Rechnung'),
        findsOneWidget,
      );
      // Konto und Steuernummer bleiben die des Betriebs.
      expect(find.textContaining('dasselbe Konto'), findsOneWidget);
    });
  });

  group('Die Liste mit Anschriften', () {
    testWidgets('zeigt die Anschrift in einer Zeile', (tester) async {
      await aufbauen(
        tester,
        () => absenderAnlegen('a1', 'Imkerei am Deich'),
      );

      expect(find.text('Imkerei am Deich'), findsOneWidget);
      expect(find.text('Dorfstraße 3 · 31275 Lehrte'), findsOneWidget);
    });

    testWidgets('zählt, auf wie vielen Belegen er steht', (tester) async {
      await aufbauen(tester, () async {
        await absenderAnlegen('a1', 'Imkerei am Deich');
        await absenderAnlegen('a2', 'Marktstand');
        await rechnungMit('a2');
      });

      expect(find.text('auf keinem Beleg'), findsOneWidget);
      expect(find.text('auf 1 Beleg'), findsOneWidget);
    });
  });

  group('Einen Absender anlegen', () {
    Future<void> maskeAufmachen(WidgetTester tester) => tippen(
          tester,
          find.widgetWithText(FloatingActionButton, 'Absender'),
        );

    testWidgets('legt ihn mit allen vier Angaben an', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Name', 'Imkerei am Deich');
      await schreiben(tester, 'Straße und Nummer', 'Dorfstraße 3');
      await schreiben(tester, 'PLZ', '31275');
      await schreiben(tester, 'Ort', 'Lehrte');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      final alle = await absender(tester);
      expect(alle.single.name, 'Imkerei am Deich');
      expect(alle.single.street, 'Dorfstraße 3');
      expect(alle.single.zipcode, '31275');
      expect(alle.single.city, 'Lehrte');
      expect(find.text('Imkerei am Deich'), findsOneWidget);
    });

    testWidgets('legt keine halbe Anschrift an', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      // Name und Ort, aber keine Straße und keine Postleitzahl: So käme der
      // Brief nicht zurück.
      await schreiben(tester, 'Name', 'Marktstand');
      await schreiben(tester, 'Ort', 'Lehrte');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(
        find.textContaining('müssen alle dastehen'),
        findsOneWidget,
      );
      expect(await absender(tester), isEmpty);
    });

    testWidgets('zählt Leerzeichen nicht als Angabe', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Name', 'Marktstand');
      await schreiben(tester, 'Straße und Nummer', '   ');
      await schreiben(tester, 'PLZ', '31275');
      await schreiben(tester, 'Ort', 'Lehrte');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.textContaining('müssen alle dastehen'), findsOneWidget);
      expect(await absender(tester), isEmpty);
    });

    testWidgets('speichert die vier Angaben ohne die Leerzeichen am Rand', (
      tester,
    ) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      // Getippt wird im Stehen, oft mit Handschuh: Ein Leerzeichen zu viel
      // stünde sonst auf jedem Umschlag mit.
      await schreiben(tester, 'Name', '  Imkerei am Deich  ');
      await schreiben(tester, 'Straße und Nummer', ' Dorfstraße 3 ');
      await schreiben(tester, 'PLZ', ' 31275 ');
      await schreiben(tester, 'Ort', ' Lehrte ');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      final a = (await absender(tester)).single;
      expect(
        [a.name, a.street, a.zipcode, a.city],
        ['Imkerei am Deich', 'Dorfstraße 3', '31275', 'Lehrte'],
      );
    });

    testWidgets('nimmt die Meldung weg, sobald getippt wird', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));
      expect(find.textContaining('müssen alle dastehen'), findsOneWidget);

      await schreiben(tester, 'Name', 'M');
      await tester.pump();

      expect(find.textContaining('müssen alle dastehen'), findsNothing);
    });
  });

  group('Einen Absender ändern', () {
    testWidgets('speichert die neue Anschrift', (tester) async {
      await aufbauen(
        tester,
        () => absenderAnlegen('a1', 'Imkerei am Deich'),
      );

      await tippen(tester, find.text('Imkerei am Deich'));
      await schreiben(tester, 'Straße und Nummer', 'Dorfstraße 5');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Speichern'));

      final alle = await absender(tester);
      expect(alle.single.street, 'Dorfstraße 5');
      expect(find.text('Dorfstraße 5 · 31275 Lehrte'), findsOneWidget);
    });

    testWidgets('sagt beim Löschen, dass er auf keinem Beleg steht', (
      tester,
    ) async {
      await aufbauen(
        tester,
        () => absenderAnlegen('a1', 'Imkerei am Deich'),
      );

      await tippen(tester, find.text('Imkerei am Deich'));
      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));

      expect(find.text('Er steht auf keinem Beleg.'), findsOneWidget);

      await tippen(tester, find.widgetWithText(TextButton, 'Löschen').last);
      expect(await absender(tester), isEmpty);
    });

    testWidgets('sagt beim Löschen, was aus den Belegen wird', (tester) async {
      await aufbauen(tester, () async {
        await absenderAnlegen('a1', 'Marktstand');
        await rechnungMit('a1');
      });

      await tippen(tester, find.text('Marktstand'));
      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));

      // Die Belege bleiben und kommen wieder mit der Betriebsanschrift —
      // nicht mit einer leeren. Das muss vorher dastehen.
      // Zweimal „auf 1 Beleg": in der Zeile darunter und im Satz der
      // Rückfrage.
      expect(find.textContaining('auf 1 Beleg'), findsNWidgets(2));
      expect(
        find.textContaining('mit der Betriebsanschrift'),
        findsOneWidget,
      );
    });

    testWidgets('bricht das Löschen ab, ohne etwas wegzunehmen', (
      tester,
    ) async {
      await aufbauen(
        tester,
        () => absenderAnlegen('a1', 'Imkerei am Deich'),
      );

      await tippen(tester, find.text('Imkerei am Deich'));
      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));
      await tippen(tester, find.widgetWithText(TextButton, 'Abbrechen').last);

      expect(await absender(tester), hasLength(1));
    });
  });
}
