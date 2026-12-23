import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/bloom_calendar_screen.dart';
import 'package:beebrain/services/bloom_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Den eingetragenen Zeitraum wieder wegnehmen.
///
/// `BloomService.deleteSpan` stand bis Build 105 ohne Aufrufer da: Eine im
/// Winter getippte Zahl ließ sich ändern, aber nicht zurücknehmen. Geprüft
/// wird hier, was dabei stimmen muss:
///
/// * Die Beobachtungen bleiben stehen — sie sind draußen gesehen worden.
/// * Der Knopf steht nur an der Zeile, an der der Zeitraum **hängt**. Am
///   Stand, der auf den Eintrag für alle Stände zurückfällt, nähme er ihn
///   allen Ständen weg.
/// * Die Rückfrage sagt, was danach im Kalender steht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  late Database db;

  /// Zeiträume und Beobachtungen, die der Test mitbringt.
  Future<void> saee({
    required List<BloomSpan> zeitraeume,
    List<BloomSighting> beobachtungen = const [],
  }) async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 9),
    );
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

    for (final z in zeitraeume) {
      await db.insert('bloom_spans', z.toMap());
    }
    for (final b in beobachtungen) {
      await db.insert('bloom_sightings', b.toMap());
    }
  }

  Future<void> oeffne(
    WidgetTester tester, {
    required List<BloomSpan> zeitraeume,
    List<BloomSighting> beobachtungen = const [],
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(
      () => saee(zeitraeume: zeitraeume, beobachtungen: beobachtungen),
    );
    await tester.pumpWidget(const MaterialApp(home: BloomCalendarScreen()));
  }

  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> durchlaufen(WidgetTester tester, [int runden = 40]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Antippen, ohne auf Ruhe zu warten: Hinter dem Tipp lädt etwas, und
  /// solange sich der Kringel dreht, kommt `pumpAndSettle` nie zurück.
  Future<void> tippeUndWeiter(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Das Blatt zu einer Zeile des Kalenders aufschlagen.
  Future<void> blattZu(WidgetTester tester, String beschriftung) async {
    await wartenAuf(
      tester,
      find.textContaining('Wann welche Tracht'),
      warum: 'der geladene Blühkalender',
    );
    await tippeUndWeiter(tester, find.text(beschriftung));
    await wartenAuf(
      tester,
      find.widgetWithText(TextButton, 'Fertig'),
      warum: 'das Blatt zur Pflanze',
    );
  }

  Future<List<Map<String, Object?>>> zeilen(
    WidgetTester tester,
    String tabelle,
  ) async {
    late List<Map<String, Object?>> gefunden;
    await tester.runAsync(() async {
      gefunden = await db.query(tabelle);
    });
    return gefunden;
  }

  BloomSpan zeitraum({
    required String id,
    required String plant,
    String? location,
    required YearDay from,
    required YearDay to,
  }) => BloomSpan(
    id: id,
    plant: plant,
    location: location,
    from: from,
    to: to,
    createdAt: DateTime(2026, 1, 1),
  );

  BloomSighting beobachtung({
    required String id,
    required String plant,
    required String location,
    required String kind,
    required DateTime seenOn,
  }) => BloomSighting(
    id: id,
    plant: plant,
    location: location,
    kind: kind,
    seenOn: seenOn,
    createdAt: DateTime(2026, 1, 1),
  );

  testWidgets('den Zeitraum wegnehmen lässt die Beobachtungen stehen', (
    tester,
  ) async {
    await oeffne(
      tester,
      zeitraeume: [
        zeitraum(
          id: 'z-1',
          plant: 'Robinie',
          from: const YearDay(month: 5, day: 20),
          to: const YearDay(month: 6, day: 10),
        ),
      ],
      beobachtungen: [
        beobachtung(
          id: 'b-1',
          plant: 'Robinie',
          location: 'Hausstand',
          kind: BloomSighting.begins,
          seenOn: DateTime(2026, 5, 24),
        ),
      ],
    );

    // Die Zeile ohne Stand: Dort hängt der eingetragene Zeitraum.
    await blattZu(tester, 'Robinie');
    await tippe(tester, find.text('Eingetragenen Zeitraum wegnehmen'));

    expect(
      find.text('Zeitraum wegnehmen?'),
      findsOneWidget,
      reason: 'erst gefragt, dann gelöscht',
    );
    await tippe(tester, find.text('Wegnehmen'));
    await durchlaufen(tester);

    expect(await zeilen(tester, 'bloom_spans'), isEmpty);
    expect(
      await zeilen(tester, 'bloom_sightings'),
      hasLength(1),
      reason:
          'was draußen gesehen wurde, bleibt – nur die getippte Zahl geht '
          'weg',
    );
  });

  testWidgets('Abbrechen lässt den Zeitraum stehen', (tester) async {
    await oeffne(
      tester,
      zeitraeume: [
        zeitraum(
          id: 'z-1',
          plant: 'Robinie',
          from: const YearDay(month: 5, day: 20),
          to: const YearDay(month: 6, day: 10),
        ),
      ],
    );

    await blattZu(tester, 'Robinie');
    await tippe(tester, find.text('Eingetragenen Zeitraum wegnehmen'));
    await tippe(tester, find.text('Abbrechen'));
    await durchlaufen(tester, 10);

    expect(await zeilen(tester, 'bloom_spans'), hasLength(1));
  });

  testWidgets('ohne eigenen Zeitraum steht der Knopf nicht da', (tester) async {
    await oeffne(
      tester,
      zeitraeume: const [],
      beobachtungen: [
        beobachtung(
          id: 'b-1',
          plant: 'Robinie',
          location: 'Hausstand',
          kind: BloomSighting.begins,
          seenOn: DateTime(2026, 5, 24),
        ),
        beobachtung(
          id: 'b-2',
          plant: 'Robinie',
          location: 'Hausstand',
          kind: BloomSighting.ends,
          seenOn: DateTime(2026, 6, 8),
        ),
      ],
    );

    await blattZu(tester, 'Robinie\nHausstand');
    expect(
      find.text('Eingetragenen Zeitraum wegnehmen'),
      findsNothing,
      reason:
          'ein Knopf, der nichts wegnehmen kann, ist ein falsches '
          'Versprechen',
    );
    expect(
      find.text('Pflanze aus dem Kalender nehmen'),
      findsOneWidget,
      reason: 'der Weg zum Löschen bleibt',
    );
  });

  testWidgets('am Stand ohne eigenen Zeitraum steht der Knopf auch nicht da', (
    tester,
  ) async {
    // Der Eintrag gilt für alle Stände; am Stand selbst steht keiner.
    // Ihn von hier wegzunehmen nähme ihn allen Ständen weg.
    await oeffne(
      tester,
      zeitraeume: [
        zeitraum(
          id: 'z-alle',
          plant: 'Robinie',
          from: const YearDay(month: 5, day: 20),
          to: const YearDay(month: 6, day: 10),
        ),
      ],
      beobachtungen: [
        beobachtung(
          id: 'b-1',
          plant: 'Robinie',
          location: 'Hausstand',
          kind: BloomSighting.begins,
          seenOn: DateTime(2026, 5, 24),
        ),
      ],
    );

    await blattZu(tester, 'Robinie\nHausstand');
    expect(find.text('Eingetragenen Zeitraum wegnehmen'), findsNothing);

    await tippe(tester, find.widgetWithText(TextButton, 'Fertig'));
    await durchlaufen(tester, 10);
    expect(
      await zeilen(tester, 'bloom_spans'),
      hasLength(1),
      reason: 'der Eintrag für alle Stände steht noch',
    );
  });

  testWidgets('die Rückfrage sagt, was danach im Kalender steht', (
    tester,
  ) async {
    // Am Stand ein eigener Zeitraum, dazu der für alle Stände: Nimmt er den
    // eigenen weg, gilt hier wieder der allgemeine — und das muss dastehen.
    await oeffne(
      tester,
      zeitraeume: [
        zeitraum(
          id: 'z-alle',
          plant: 'Robinie',
          from: const YearDay(month: 5, day: 20),
          to: const YearDay(month: 6, day: 10),
        ),
        zeitraum(
          id: 'z-stand',
          plant: 'Robinie',
          location: 'Hausstand',
          from: const YearDay(month: 6, day: 1),
          to: const YearDay(month: 6, day: 20),
        ),
      ],
    );

    await blattZu(tester, 'Robinie\nHausstand');
    await tippe(tester, find.text('Eingetragenen Zeitraum wegnehmen'));

    expect(
      find.textContaining('aus dem Eintrag für alle Stände'),
      findsOneWidget,
      reason: 'sonst weiß er nicht, ob die Pflanze verschwindet oder bleibt',
    );
    expect(
      find.textContaining('20. Mai bis 10. Juni'),
      findsOneWidget,
      reason: 'die Tage, die danach dastehen',
    );

    await tippe(tester, find.text('Wegnehmen'));
    await durchlaufen(tester);

    final uebrig = await zeilen(tester, 'bloom_spans');
    expect(uebrig, hasLength(1), reason: 'nur der eigene geht weg');
    expect(uebrig.single['id'], 'z-alle');
  });

  testWidgets('ohne Beobachtung und ohne allgemeinen Eintrag sagt sie das', (
    tester,
  ) async {
    await oeffne(
      tester,
      zeitraeume: [
        zeitraum(
          id: 'z-1',
          plant: 'Robinie',
          from: const YearDay(month: 5, day: 20),
          to: const YearDay(month: 6, day: 10),
        ),
      ],
    );

    await blattZu(tester, 'Robinie');
    await tippe(tester, find.text('Eingetragenen Zeitraum wegnehmen'));

    expect(
      find.textContaining('kein Zeitraum mehr im Kalender'),
      findsOneWidget,
      reason: 'dann verschwindet die Pflanze – das muss er vorher wissen',
    );
  });

  testWidgets('deleteSpan nimmt nur den einen Zeitraum', (tester) async {
    // Ohne Oberfläche: Der Dienst darf nicht mehr löschen, als ihm gesagt
    // wurde — sonst nähme der Knopf mehr mit, als die Rückfrage ankündigt.
    await tester.runAsync(() async {
      await saee(
        zeitraeume: [
          zeitraum(
            id: 'z-1',
            plant: 'Robinie',
            from: const YearDay(month: 5, day: 20),
            to: const YearDay(month: 6, day: 10),
          ),
          zeitraum(
            id: 'z-2',
            plant: 'Linde',
            from: const YearDay(month: 6, day: 25),
            to: const YearDay(month: 7, day: 15),
          ),
        ],
      );
      await BloomService(db: datenbank).deleteSpan('z-1');
      final uebrig = await db.query('bloom_spans');
      expect(uebrig, hasLength(1));
      expect(uebrig.single['plant'], 'Linde');
    });
  });
}
