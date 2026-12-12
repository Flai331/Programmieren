import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Die eigenen Schritte eines Gangs – gegen die echte Datenbank.
///
/// Die Schritte sind das Einzige am Saisonplan, das gespeichert wird: Alles
/// andere wird aus Völkern und Maßnahmen gerechnet. Zwei Dinge sind hier zu
/// beweisen, und beide würde man erst im Frühjahr am Gerät bemerken:
///
/// * Ein Haken gilt nur für **ein** Saisonjahr. Der Gang kommt jedes Jahr
///   wieder; wer im letzten Frühjahr „Beuten reinigen" abgehakt hat, hat es
///   im nächsten noch nicht getan.
/// * Fremdschlüssel sind in dieser Datenbank AUS. Ein gelöschter Schritt
///   nimmt seine Haken nicht von selbst mit – das Aufräumen von Hand muss
///   stimmen, sonst zählt ein Haken bei einem späteren Schritt mit derselben
///   Kennung wieder mit.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  /// Eine frische Datenbank im Speicher, die der Dienst benutzt.
  Future<void> frischeDb() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 35));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
  }

  BundleChore schritt(
    String id, {
    String bundleId = 'fruehjahr',
    String title = 'Beuten reinigen',
    String hint = '',
    int position = 0,
    DateTime? angelegt,
  }) =>
      BundleChore(
        id: id,
        bundleId: bundleId,
        title: title,
        hint: hint,
        position: position,
        createdAt: angelegt ?? DateTime(2026, 2, 1, 9),
      );

  BundleChoreMark haken(String id, String choreId, int jahr) => BundleChoreMark(
        id: id,
        choreId: choreId,
        seasonYear: jahr,
        doneAt: DateTime(2026, 4, 2, 10),
      );

  group('Ein Schritt wird gespeichert und gelesen', () {
    test('ein Schritt kommt mit allen Feldern zurück', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt(
        'b1',
        title: 'Futter bestellen',
        hint: 'Zwei Wochen vorher',
        position: 3,
        angelegt: DateTime(2026, 2, 5, 8, 30),
      ));

      final gelesen = await datenbank.getBundleChores();

      expect(gelesen, hasLength(1));
      final s = gelesen.single;
      expect(s.id, 'b1');
      expect(s.bundleId, 'fruehjahr');
      expect(s.title, 'Futter bestellen');
      expect(s.hint, 'Zwei Wochen vorher');
      expect(s.position, 3);
      expect(s.createdAt, DateTime(2026, 2, 5, 8, 30));
    });

    test('getBundleChores(bundleId:) gibt nur die Schritte dieses Gangs',
        () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('frueh-1'));
      await datenbank.insertBundleChore(schritt('frueh-2'));
      await datenbank.insertBundleChore(
          schritt('herbst-1', bundleId: 'einwintern'));

      final frueh = await datenbank.getBundleChores(bundleId: 'fruehjahr');

      expect(frueh.map((s) => s.id), unorderedEquals(['frueh-1', 'frueh-2']),
          reason: 'die Schritte des Herbst-Gangs gehören nicht in den '
              'Frühjahrsgang');
      // Ohne Gang kommen alle heraus.
      expect(await datenbank.getBundleChores(), hasLength(3));
    });

    test('die Reihenfolge ist position, dann created_at', () async {
      await frischeDb();
      // Einfügereihenfolge: spät, mitte, früh – die erwartete Reihenfolge
      // ist die umgekehrte.
      await datenbank.insertBundleChore(schritt('spaet',
          position: 2, angelegt: DateTime(2026, 2, 1)));
      await datenbank.insertBundleChore(schritt('mitte',
          position: 1, angelegt: DateTime(2026, 2, 3)));
      await datenbank.insertBundleChore(schritt('frueh',
          position: 1, angelegt: DateTime(2026, 2, 2)));

      final gelesen = await datenbank.getBundleChores(bundleId: 'fruehjahr');

      expect(gelesen.map((s) => s.id), ['frueh', 'mitte', 'spaet'],
          reason: 'position zuerst; bei gleicher position entscheidet die '
              'Anlagezeit, nicht die Einfügereihenfolge');
    });

    test('bei gleicher position und Anlagezeit entscheidet die Kennung',
        () async {
      await frischeDb();
      final zeit = DateTime(2026, 2, 1);
      await datenbank.insertBundleChore(
          schritt('b-zweite', position: 1, angelegt: zeit));
      await datenbank.insertBundleChore(
          schritt('a-erste', position: 1, angelegt: zeit));

      final gelesen = await datenbank.getBundleChores(bundleId: 'fruehjahr');

      expect(gelesen.map((s) => s.id), ['a-erste', 'b-zweite'],
          reason: 'die Kennung ist der letzte Maßstab, damit die Reihenfolge '
              'bei jedem Öffnen dieselbe bleibt');
    });

    test('updateBundleChore ändert Titel und Hinweis', () async {
      await frischeDb();
      final alt = schritt('b1', title: 'Beuten reinigen', hint: 'alt');
      await datenbank.insertBundleChore(alt);

      await datenbank.updateBundleChore(
          alt.copyWith(title: 'Beuten desinfizieren', hint: 'mit Sodalauge'));

      final gelesen = (await datenbank.getBundleChores()).single;
      expect(gelesen.title, 'Beuten desinfizieren');
      expect(gelesen.hint, 'mit Sodalauge');
      expect(gelesen.position, alt.position,
          reason: 'die Reihenfolge bleibt, wenn nur Text geändert wird');
    });
  });

  group('Haken je Saison', () {
    test('deleteBundleChore löscht den Schritt UND seine Haken', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.markBundleChore(haken('h1', 'b1', 2026));
      await datenbank.markBundleChore(haken('h2', 'b1', 2027));

      await datenbank.deleteBundleChore('b1');

      expect(await datenbank.getBundleChores(), isEmpty);
      expect(await datenbank.getBundleChoreMarks(), isEmpty,
          reason: 'Fremdschlüssel sind in dieser Datenbank aus, ein '
              'ON DELETE CASCADE würde nie feuern – die Haken müssen von '
              'Hand mit');
    });

    test('ein gelöschter Schritt gibt seine Haken nicht an einen neuen weiter',
        () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.markBundleChore(haken('h1', 'b1', 2026));
      await datenbank.deleteBundleChore('b1');

      // Ein neuer Schritt mit derselben Kennung darf nicht schon erledigt
      // aussehen.
      await datenbank.insertBundleChore(schritt('b1', title: 'Neu'));

      expect(await datenbank.getBundleChoreMarks(seasonYear: 2026), isEmpty);
    });

    test('markBundleChore setzt einen Haken, nur für sein Jahr', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));

      await datenbank.markBundleChore(haken('h1', 'b1', 2026));

      final jahr2026 = await datenbank.getBundleChoreMarks(seasonYear: 2026);
      expect(jahr2026, hasLength(1));
      expect(jahr2026.single.choreId, 'b1');
      expect(jahr2026.single.seasonYear, 2026);
      expect(await datenbank.getBundleChoreMarks(seasonYear: 2027), isEmpty,
          reason: 'ein Haken aus 2026 zählt nicht für 2027');
    });

    test('zweimal abhaken in einem Jahr gibt genau eine Zeile', () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));

      await datenbank.markBundleChore(haken('h1', 'b1', 2026));
      await datenbank.markBundleChore(BundleChoreMark(
        id: 'h2',
        choreId: 'b1',
        seasonYear: 2026,
        doneAt: DateTime(2026, 4, 9, 16),
      ));

      final alle = await datenbank.getBundleChoreMarks();
      expect(alle, hasLength(1),
          reason: 'UNIQUE (chore_id, season_year): zweimal abhaken ist kein '
              'zweiter Haken');
      expect(alle.single.doneAt, DateTime(2026, 4, 9, 16),
          reason: 'das Datum wird neuer, der Haken bleibt einer');
    });

    test('derselbe Schritt kann in zwei Jahren je einen Haken haben',
        () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));

      await datenbank.markBundleChore(haken('h1', 'b1', 2026));
      await datenbank.markBundleChore(haken('h2', 'b1', 2027));

      expect(await datenbank.getBundleChoreMarks(), hasLength(2));
      expect(await datenbank.getBundleChoreMarks(seasonYear: 2026),
          hasLength(1));
      expect(await datenbank.getBundleChoreMarks(seasonYear: 2027),
          hasLength(1));
    });

    test('unmarkBundleChore nimmt nur den Haken des genannten Jahres zurück',
        () async {
      await frischeDb();
      await datenbank.insertBundleChore(schritt('b1'));
      await datenbank.markBundleChore(haken('h1', 'b1', 2026));
      await datenbank.markBundleChore(haken('h2', 'b1', 2027));

      await datenbank.unmarkBundleChore('b1', 2026);

      expect(await datenbank.getBundleChoreMarks(seasonYear: 2026), isEmpty);
      final uebrig = await datenbank.getBundleChoreMarks();
      expect(uebrig, hasLength(1));
      expect(uebrig.single.seasonYear, 2027,
          reason: 'der Haken von 2027 bleibt stehen');
    });
  });
}
