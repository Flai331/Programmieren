import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/places_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// Die Liste der Orte.
///
/// Ein Ort ist ein **Verweis**: Sein Name steht am Eimer, am Schild und in
/// den Verlaufszeilen. Darum ist hier jede Änderung mehr als eine Zeile —
/// umbenennen zieht mit, löschen ist gesperrt, solange etwas darauf liegt,
/// und die beiden Haken dürfen nicht beide aus sein. Was der Dienst
/// darunter rechnet, steht in `place_service_test`; hier wird geprüft, dass
/// der Bildschirm ihn richtig fragt und seine Antwort auch zeigt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late PlaceService dienst;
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
    dienst = PlaceService();
  });

  Future<void> ortAnlegen(
    String name, {
    bool liegt = true,
    String? ablauf,
    String? notiz,
  }) async {
    final problem = await dienst.create(
      name: name,
      stores: liegt,
      flow: ablauf,
      note: notiz,
    );
    expect(problem, isNull, reason: 'die Saat muss durchkommen');
  }

  /// Einen Eimer an [ort] stellen — damit der Ort als benutzt gilt.
  Future<void> eimerHinstellen(String ort) => datenbank.insertHoneyBucket(
        HoneyBucketModel(
          id: const Uuid().v4(),
          code: 'SO-26-001',
          number: 1,
          variety: HoneyVarieties.summer,
          harvestDate: DateTime(2026, 6, 1),
          bucketSizeKg: 25,
          filledKg: 25,
          state: HoneyStates.extracted,
          location: ort,
          createdAt: DateTime(2026, 6, 1),
        ),
      );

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
      await tester.pumpWidget(const MaterialApp(home: PlacesScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    await tester.pump();
  }

  /// Tippen und danach warten, bis die Datenbank geantwortet hat.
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

  /// Warten, bis das Neuladen nach einer Änderung durch ist.
  ///
  /// Nach dem Speichern fragt der Bildschirm jeden Ort noch einmal nach
  /// seiner Benutzung. Endet der Test vorher, läuft diese Frage gegen eine
  /// geschlossene Datenbank.
  Future<void> nachlaufen(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
  }

  Future<List<PlaceModel>> orte(WidgetTester tester) async {
    var alle = const <PlaceModel>[];
    await tester.runAsync(() async => alle = await dienst.all());
    return alle;
  }

  Future<List<HoneyBucketModel>> eimer(WidgetTester tester) async {
    var alle = const <HoneyBucketModel>[];
    await tester.runAsync(
      () async => alle = await datenbank.getAllHoneyBuckets(),
    );
    return alle;
  }

  /// Wartet, bis etwas auf dem Bildschirm steht — für Rückfragen, die erst
  /// aufklappen müssen.
  Future<void> bisDaSteht(
    WidgetTester tester,
    Finder finder, {
    required String warum,
  }) async {
    for (var i = 0; i < 100; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
    fail('nicht aufgetaucht: $warum');
  }

  /// Wartet, bis in der Datenbank steht, was dort stehen soll.
  ///
  /// Eine feste Zahl von Runden reicht nicht: Speichern schreibt den Ort und
  /// zieht den Namen danach über Eimer, Schilder und Verlaufszeilen — auf
  /// einem langsamen Läufer dauert das länger als auf diesem Rechner. Gefragt
  /// wird, bis es stimmt, statt eine Weile zu warten und zu hoffen.
  Future<void> bisDieDatenbank(
    WidgetTester tester,
    Future<bool> Function() stimmt, {
    required String warum,
  }) async {
    for (var i = 0; i < 100; i++) {
      if (await stimmt()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
    fail('nicht eingetreten: $warum');
  }

  group('Die leere Liste', () {
    testWidgets('sagt, wofür ein Ort gut ist', (tester) async {
      await aufbauen(tester);

      expect(
        find.textContaining('Noch kein Ort. Leg einen an'),
        findsOneWidget,
      );
      // Die Bienenstände haben ihre eigene Liste — der Verweis muss stehen,
      // sonst legt er sie hier an.
      expect(
        find.textContaining('Bienenstände stehen nicht hier'),
        findsOneWidget,
      );
    });
  });

  group('Die Liste mit Orten', () {
    testWidgets('zeigt die Haken und den Ablauf in der Unterzeile', (
      tester,
    ) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Keller Regal', notiz: 'hinten links');
      });

      expect(find.text('Keller Regal'), findsOneWidget);
      expect(find.text('hier liegt was · unbenutzt'), findsOneWidget);
      expect(find.text('hinten links'), findsOneWidget);
    });

    testWidgets('nennt den Ablauf beim Namen', (tester) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Wärmeschrank', ablauf: PlaceFlows.warmer);
        await ortAnlegen(
          'Abfüllplatz',
          liegt: false,
          ablauf: PlaceFlows.bottling,
        );
      });

      expect(
        find.text('hier liegt was · Wärmeschrank · unbenutzt'),
        findsOneWidget,
      );
      // Am Abfüllplatz liegt nichts — der erste Hinweis fehlt dort.
      expect(find.text('Abfüllplatz · unbenutzt'), findsOneWidget);
    });

    testWidgets('zählt, was auf dem Ort liegt', (tester) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Keller Regal');
        await eimerHinstellen('Keller Regal');
      });

      expect(find.textContaining('unbenutzt'), findsNothing);
      expect(
        find.textContaining(RegExp('hier liegt was · .*Eimer')),
        findsOneWidget,
      );
    });

    testWidgets('behält eine neue Reihenfolge', (tester) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Keller Regal');
        await ortAnlegen('Wärmeschrank', ablauf: PlaceFlows.warmer);
        await ortAnlegen('Scheune');
      });

      // Den dritten eine Stelle nach oben ziehen. Die Reihenfolge ist die,
      // in der die Auswahl am Eimer erscheint — sie muss das Schließen der
      // App überstehen. Darum wird hier nicht die Liste auf dem Schirm
      // gelesen, sondern die Datenbank.
      await tester.runAsync(() async {
        await tester.drag(
          find.byIcon(Icons.drag_handle).last,
          const Offset(0, -150),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pump();

      expect(
        [for (final o in await orte(tester)) o.name],
        ['Keller Regal', 'Scheune', 'Wärmeschrank'],
      );
    });
  });

  group('Einen Ort anlegen', () {
    Future<void> maskeAufmachen(WidgetTester tester) =>
        tippen(tester, find.widgetWithText(FloatingActionButton, 'Ort'));

    Future<void> schreiben(WidgetTester tester, String feld, String text) =>
        tester.enterText(find.widgetWithText(TextField, feld), text);

    testWidgets('legt ihn mit Namen und Haken an', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Name', 'Keller Regal');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      final alle = await orte(tester);
      expect(alle.single.name, 'Keller Regal');
      expect(alle.single.stores, isTrue);
      expect(alle.single.flow, isNull);
      expect(find.text('Keller Regal'), findsOneWidget);
    });

    testWidgets('weist einen Namen ab, den es schon gibt', (tester) async {
      await aufbauen(tester, () => ortAnlegen('Keller Regal'));
      await maskeAufmachen(tester);

      await schreiben(tester, 'Name', 'Keller Regal');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.textContaining('gibt es schon'), findsOneWidget);
      expect(await orte(tester), hasLength(1));
    });

    testWidgets('legt keinen Ort ohne Namen an', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.text('Ein Ort braucht einen Namen.'), findsOneWidget);
      expect(await orte(tester), isEmpty);
    });

    testWidgets('verlangt einen der beiden Haken', (tester) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Name', 'Niemandsland');
      // Beides aus: Der Ort stünde weder beim Eimer noch beim Scan.
      await tippen(tester, find.byType(SwitchListTile));
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.textContaining('Setz einen der beiden Haken'), findsOneWidget);
      expect(await orte(tester), isEmpty);
    });

    testWidgets('nimmt am Abfüllplatz den Lagerhaken selbst weg', (
      tester,
    ) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      await schreiben(tester, 'Name', 'Abfüllplatz');
      await tippen(tester, find.widgetWithText(ChoiceChip, 'Abfüllplatz'));
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      // Kein Fehler, sondern ein Ort ohne Lagerhaken: Ein Eimer steht nie
      // „im Abfüllplatz".
      final alle = await orte(tester);
      expect(alle.single.flow, PlaceFlows.bottling);
      expect(alle.single.stores, isFalse);
    });

    testWidgets('der Hinweis unter „Hier wird gearbeitet" wechselt mit', (
      tester,
    ) async {
      await aufbauen(tester);
      await maskeAufmachen(tester);

      expect(find.text('zeigt, was dort steht'), findsOneWidget);

      await tippen(tester, find.widgetWithText(ChoiceChip, 'Wärmeschrank'));

      expect(
        find.text('fragt, welche Eimer hineinkommen und wie lange'),
        findsOneWidget,
      );
      expect(find.text('zeigt, was dort steht'), findsNothing);
    });
  });

  group('Einen Ort ändern', () {
    /// Den Änderungsbogen aufmachen: den Ort in der Liste antippen.
    Future<void> bogen(WidgetTester tester, String name) =>
        tippen(tester, find.text(name));

    testWidgets('der neue Name zieht am Eimer mit', (tester) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Keller');
        await eimerHinstellen('Keller');
      });
      await bogen(tester, 'Keller');

      await tester.enterText(
        find.widgetWithText(TextField, 'Name'),
        'Keller Regal',
      );
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Speichern'));

      await bisDieDatenbank(tester, () async {
        final alle = await orte(tester);
        return alle.length == 1 && alle.single.name == 'Keller Regal';
      }, warum: 'der neue Name am Ort');
      await bisDieDatenbank(tester, () async {
        final alle = await eimer(tester);
        return alle.length == 1 && alle.single.location == 'Keller Regal';
      }, warum: 'der neue Name am Eimer');
      await nachlaufen(tester);
    });

    testWidgets('sagt vorher, dass ein neuer Name mitzieht', (tester) async {
      await aufbauen(tester, () => ortAnlegen('Keller'));
      await bogen(tester, 'Keller');

      expect(find.textContaining('zieht an den Eimern'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Name'),
        'Keller Regal',
      );
      await tester.pump();

      expect(find.textContaining('zieht an den Eimern'), findsOneWidget);
      expect(find.textContaining('zusammengelegt'), findsOneWidget);
    });

    testWidgets('ein belegter Ort lässt sich nicht löschen', (tester) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Keller Regal');
        await eimerHinstellen('Keller Regal');
      });
      await bogen(tester, 'Keller Regal');

      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));

      expect(find.textContaining('Hier liegt noch etwas'), findsOneWidget);
      // Kein Knopf, der ins Leere führt: In der Rückfrage steht nur
      // „Abbrechen" — der eine „Löschen", der noch zu finden ist, gehört
      // dem Bogen darunter.
      expect(find.widgetWithText(TextButton, 'Löschen'), findsOneWidget);

      // Zweimal „Abbrechen" im Baum: der des Bogens und der der Rückfrage.
      await tippen(tester, find.widgetWithText(TextButton, 'Abbrechen').last);
      expect(await orte(tester), hasLength(1));
    });

    testWidgets('ein leerer Ort geht nach der Rückfrage weg', (tester) async {
      await aufbauen(tester, () => ortAnlegen('Scheune'));
      await bogen(tester, 'Scheune');

      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));
      await bisDaSteht(
        tester,
        find.textContaining('Die Schilder, die darauf zeigen'),
        warum: 'die Rückfrage vor dem Löschen',
      );

      expect(
        find.textContaining('Die Schilder, die darauf zeigen'),
        findsOneWidget,
      );
      // Der Verlauf bleibt: Dass dort etwas stand, bleibt wahr.
      expect(find.textContaining('bleibt stehen'), findsOneWidget);
      // Zwei: der des Bogens und der in der Rückfrage.
      expect(find.widgetWithText(TextButton, 'Löschen'), findsNWidgets(2));

      await tippen(tester, find.widgetWithText(TextButton, 'Löschen').last);
      await bisDieDatenbank(
        tester,
        () async => (await orte(tester)).isEmpty,
        warum: 'der gelöschte Ort ist weg',
      );
    });

    testWidgets('der Lagerhaken geht nicht weg, solange etwas daliegt', (
      tester,
    ) async {
      await aufbauen(tester, () async {
        await ortAnlegen('Keller Regal');
        await eimerHinstellen('Keller Regal');
      });
      await bogen(tester, 'Keller Regal');

      await tippen(tester, find.byType(SwitchListTile));
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Speichern'));

      expect(
        find.textContaining('Erst wegstellen, dann den Haken wegnehmen'),
        findsOneWidget,
      );
      expect((await orte(tester)).single.stores, isTrue);
    });
  });
}
