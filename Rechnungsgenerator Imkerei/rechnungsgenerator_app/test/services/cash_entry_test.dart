import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/cash_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Geld, das ohne Rechnung hereingekommen ist.
///
/// Seine Worte: „Würde immer mal wieder die Summe aus der Kasse und PayPal
/// eintragen." Umsatz war in dieser App bis hierher ausschließlich die
/// Summe der Rechnungen; was am Hoftor und auf dem Markt in die Kasse ging,
/// stand nirgends.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final dienst = CashService(datenbank);

  Future<void> frisch() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 20));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  // ── Das Modell ──────────────────────────────────────────────────

  group('Das Modell', () {
    test('Hin und zurück bleibt alles stehen', () {
      final eintrag = CashEntryModel(
        id: 'e1',
        date: DateTime(2026, 7, 4),
        amount: 182.5,
        source: CashSources.paypal,
        note: 'Markt Samstag',
        createdAt: DateTime(2026, 7, 4, 19, 30),
      );

      final zurueck = CashEntryModel.fromMap(eintrag.toMap());

      expect(zurueck.id, 'e1');
      expect(zurueck.date, DateTime(2026, 7, 4));
      expect(zurueck.amount, 182.5);
      expect(zurueck.source, CashSources.paypal);
      expect(zurueck.note, 'Markt Samstag');
      expect(zurueck.createdAt, DateTime(2026, 7, 4, 19, 30));
    });

    test('Eine unbekannte Quelle liest sich als „Sonstiges"', () {
      // Lieber eine Einnahme mit vager Quelle als eine, die beim Laden
      // umkippt: Der Betrag ist das, was zählt.
      final zurueck = CashEntryModel.fromMap({
        'id': 'e1',
        'date': DateTime(2026, 7, 4).toIso8601String(),
        'amount': 20.0,
        'source': 'ebay',
        'note': null,
        'created_at': DateTime(2026, 7, 4).toIso8601String(),
      });

      expect(zurueck.source, CashSources.other);
      expect(zurueck.sourceLabel, 'Sonstiges');
      expect(zurueck.amount, 20);
    });

    test('Die Beschriftung nennt Quelle und Notiz', () {
      CashEntryModel mit(String? notiz) => CashEntryModel(
            id: 'e1',
            date: DateTime(2026, 7, 4),
            amount: 20,
            source: CashSources.cash,
            note: notiz,
            createdAt: DateTime(2026, 7, 4),
          );

      expect(mit('Markt Samstag').label, 'Kasse · Markt Samstag');
      expect(mit(null).label, 'Kasse');
      expect(mit('  ').label, 'Kasse', reason: 'kein Trenner ohne Notiz');
    });
  });

  // ── Die Regel ───────────────────────────────────────────────────

  group('Welcher Betrag geht', () {
    test('Ein Betrag über null geht', () {
      expect(CashService.warumKeinBetrag(0.01), isNull);
      expect(CashService.warumKeinBetrag(182.5), isNull);
    });

    test('Nichts eingetippt – die Frage steht da', () {
      expect(CashService.warumKeinBetrag(null), contains('Wie viel'));
    });

    test('Null und Minus gehen nicht', () {
      // Eine Rückzahlung ist keine Einnahme mit Minus: Sie wird am Eintrag
      // berichtigt, den sie betrifft. Eine negative Einnahme wäre in jeder
      // Summe anders gemeint.
      expect(CashService.warumKeinBetrag(0), contains('größer als null'));
      expect(CashService.warumKeinBetrag(-20), contains('größer als null'));
      expect(CashService.warumKeinBetrag(-20), contains('Rückzahlung'));
    });
  });

  // ── An der Datenbank ────────────────────────────────────────────

  group('Eintragen, ändern, löschen', () {
    test('Eine Einnahme landet in der Datenbank', () async {
      await frisch();

      final eintrag = await dienst.add(
        date: DateTime(2026, 7, 4),
        amount: 182.5,
        source: CashSources.paypal,
        note: ' Markt Samstag ',
      );

      expect(eintrag.amount, 182.5);
      expect(eintrag.note, 'Markt Samstag', reason: 'ohne Leerzeichen');

      final alle = await dienst.loadAll();
      expect(alle, hasLength(1));
      expect(alle.single.id, eintrag.id);
      expect(alle.single.source, CashSources.paypal);
    });

    test('Die jüngste steht oben', () async {
      await frisch();
      await dienst.add(
          date: DateTime(2026, 3, 1), amount: 10, source: CashSources.cash);
      await dienst.add(
          date: DateTime(2026, 9, 1), amount: 20, source: CashSources.cash);
      await dienst.add(
          date: DateTime(2026, 6, 1), amount: 30, source: CashSources.cash);

      final alle = await dienst.loadAll();
      expect(alle.map((e) => e.amount), [20, 30, 10]);
    });

    test('Ein Betrag, der nicht geht, schreibt nichts', () async {
      await frisch();

      await expectLater(
        dienst.add(
            date: DateTime(2026, 7, 4), amount: 0, source: CashSources.cash),
        throwsA(isA<CashInputException>()),
      );
      await expectLater(
        dienst.add(
            date: DateTime(2026, 7, 4),
            amount: null,
            source: CashSources.cash),
        throwsA(isA<CashInputException>()),
      );

      expect(await dienst.loadAll(), isEmpty);
    });

    test('Eine leere Quelle wird „Sonstiges", nicht leer', () async {
      await frisch();
      final eintrag = await dienst.add(
          date: DateTime(2026, 7, 4), amount: 20, source: '');
      expect(eintrag.source, CashSources.other);
    });

    test('Ändern schreibt die neuen Zahlen – und löscht die leere Notiz',
        () async {
      await frisch();
      final eintrag = await dienst.add(
        date: DateTime(2026, 7, 4),
        amount: 182.5,
        source: CashSources.paypal,
        note: 'Markt Samstag',
      );

      final neu = await dienst.update(
        eintrag,
        date: DateTime(2026, 7, 5),
        amount: 190,
        source: CashSources.cash,
        note: '   ',
      );

      expect(neu.id, eintrag.id, reason: 'derselbe Eintrag, nicht ein zweiter');
      final gelesen = (await dienst.loadAll()).single;
      expect(gelesen.date, DateTime(2026, 7, 5));
      expect(gelesen.amount, 190);
      expect(gelesen.source, CashSources.cash);
      expect(gelesen.note, isNull);
    });

    test('Ein Betrag, der nicht geht, ändert nichts', () async {
      await frisch();
      final eintrag = await dienst.add(
          date: DateTime(2026, 7, 4), amount: 182.5, source: CashSources.cash);

      await expectLater(
        dienst.update(eintrag,
            date: DateTime(2026, 7, 4), amount: -5, source: CashSources.cash),
        throwsA(isA<CashInputException>()),
      );

      expect((await dienst.loadAll()).single.amount, 182.5);
    });

    test('Löschen nimmt genau einen mit', () async {
      await frisch();
      final eins = await dienst.add(
          date: DateTime(2026, 7, 4), amount: 10, source: CashSources.cash);
      await dienst.add(
          date: DateTime(2026, 7, 5), amount: 20, source: CashSources.cash);

      await dienst.delete(eins);

      final alle = await dienst.loadAll();
      expect(alle, hasLength(1));
      expect(alle.single.amount, 20);
    });

    test('„Alle Daten löschen" leert auch die Einnahmen', () async {
      // Die Lücke, die das fangen soll: eine neue Tabelle, die in
      // `clearAllData` fehlt. Dann stünde nach dem Löschen noch Geld da.
      await frisch();
      await dienst.add(
          date: DateTime(2026, 7, 4), amount: 182.5, source: CashSources.cash);

      await datenbank.clearAllData();

      expect(await dienst.loadAll(), isEmpty);
    });
  });
}
