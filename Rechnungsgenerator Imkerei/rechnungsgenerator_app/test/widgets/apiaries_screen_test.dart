import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/apiaries_screen.dart';
import 'package:beebrain/screens/apiary_screen.dart';
import 'package:beebrain/services/apiary_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Liste der Bienenstände.
///
/// Der Standname ist ein **Verweis**: Er steht am Volk, an der Blütezeit und
/// am Schild. Darum ist hier jede Änderung mehr als eine Zeile — umbenennen
/// zieht mit, löschen ist gesperrt, solange noch etwas darauf steht, und
/// zwei Stände gleichen Namens darf es nicht geben. Was der Dienst darunter
/// tut, steht in `apiary_service_test`; hier wird geprüft, dass der
/// Bildschirm ihn richtig fragt und seine Antwort auch zeigt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late ApiaryService dienst;
  late Database db;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 37),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    dienst = ApiaryService(datenbank);
  });

  Future<void> standAnlegen(
    String name, {
    String? adresse,
    String? eigentuemer,
    String? notiz,
    Coordinates? koordinaten,
  }) async {
    final problem = await dienst.create(
      name: name,
      address: adresse,
      landowner: eigentuemer,
      note: notiz,
      coordinates: koordinaten,
    );
    expect(problem, isNull, reason: 'die Saat muss durchkommen');
  }

  Future<void> volkAnlegen(String stand) => datenbank.insertHive(
    HiveModel(
      id: 'volk-1',
      number: 1,
      qrId: 'qr-volk-1',
      location: stand,
      createdAt: DateTime(2026, 3, 1),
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
      await tester.pumpWidget(const MaterialApp(home: ApiariesScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    await tester.pump();
  }

  /// Tippt und lässt die Platte danach zu Wort kommen.
  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.runAsync(() async {
      await tester.tap(was);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      await tester.pump();
    });
    await tester.pump();
  }

  Future<void> schreiben(WidgetTester tester, String feld, String text) async {
    await tester.enterText(find.widgetWithText(TextField, feld), text);
    // Mehrere Runden: Hinter dem Namensfeld steht eine Frage an die
    // Datenbank (gibt es den Stand schon?), und deren Antwort kommt erst
    // in einer der nächsten Runden an.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() async {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await tester.pump();
      });
    }
    await tester.pump();
  }

  Future<List<ApiaryModel>> staende(WidgetTester tester) async {
    var alle = const <ApiaryModel>[];
    await tester.runAsync(() async => alle = await dienst.all());
    return alle;
  }

  group('Die leere Liste', () {
    testWidgets('sagt, was ein Stand bringt', (tester) async {
      await aufbauen(tester);

      expect(find.textContaining('Noch kein Stand'), findsOneWidget);
      expect(
        find.textContaining('Lagerorte stehen nicht hier'),
        findsOneWidget,
        reason: 'Keller und Wärmeschrank gehören unter „Orte“',
      );
    });
  });

  group('Die Liste mit Ständen', () {
    testWidgets('zeigt jeden Stand mit dem, was an ihm steht', (tester) async {
      await aufbauen(tester, () async {
        await standAnlegen(
          'Zuhause',
          adresse: 'Am Bruchgraben',
          eigentuemer: 'Meyer',
          notiz: 'Zaun zu',
        );
        await standAnlegen('Heidkamp');
      });

      expect(find.text('Zuhause'), findsOneWidget);
      expect(find.text('Heidkamp'), findsOneWidget);
      expect(
        find.text('Am Bruchgraben · Land: Meyer · Zaun zu'),
        findsOneWidget,
      );
    });

    testWidgets('nennt einen Stand ohne Volk unbenutzt', (tester) async {
      await aufbauen(tester, () => standAnlegen('Zuhause'));

      expect(find.text('unbenutzt'), findsOneWidget);
    });

    testWidgets('zählt, was auf dem Stand steht', (tester) async {
      await aufbauen(tester, () async {
        await standAnlegen('Zuhause');
        await volkAnlegen('Zuhause');
      });

      expect(find.text('1 Volk'), findsOneWidget);
      expect(find.text('unbenutzt'), findsNothing);
    });

    testWidgets('sagt „in der Karte“ nur mit Koordinaten', (tester) async {
      await aufbauen(tester, () async {
        await standAnlegen(
          'Zuhause',
          koordinaten: const Coordinates(52.1, 9.5),
        );
        await standAnlegen('Heidkamp');
      });

      expect(find.text('unbenutzt · in der Karte'), findsOneWidget);
      expect(
        find.text('unbenutzt'),
        findsOneWidget,
        reason: 'der Stand ohne Koordinaten verspricht keine Karte',
      );
    });

    testWidgets('behält eine neue Reihenfolge', (tester) async {
      await aufbauen(tester, () async {
        await standAnlegen('Zuhause');
        await standAnlegen('Heidkamp');
        await standAnlegen('Moorrand');
      });

      // Den dritten eine Stelle nach oben ziehen. Die Reihenfolge ist die,
      // in der der Imker seine Runde fährt — sie muss das Schließen der App
      // überstehen, sonst stellt er sie jedes Mal neu ein. Darum wird hier
      // nicht die Liste auf dem Schirm gelesen, sondern die Datenbank.
      await tester.runAsync(() async {
        await tester.drag(
            find.byIcon(Icons.drag_handle).last, const Offset(0, -150));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pump();

      expect(
        [for (final s in await staende(tester)) s.name],
        ['Zuhause', 'Moorrand', 'Heidkamp'],
      );
    });

    testWidgets('führt zum Stand, wenn man ihn antippt', (tester) async {
      await aufbauen(tester, () => standAnlegen('Zuhause'));
      await tippen(tester, find.text('Zuhause'));

      expect(find.byType(ApiaryScreen), findsOneWidget);
    });
  });

  group('Einen Stand anlegen', () {
    testWidgets('steht danach in der Liste', (tester) async {
      await aufbauen(tester);
      await tippen(tester, find.widgetWithText(FloatingActionButton, 'Stand'));

      expect(find.text('Neuer Stand'), findsOneWidget);
      await schreiben(tester, 'Name', 'Heidkamp');
      await schreiben(tester, 'Adresse oder Flur (freiwillig)', 'Am Feldweg');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.text('Heidkamp'), findsOneWidget);
      final alle = await staende(tester);
      expect(alle.single.name, 'Heidkamp');
      expect(alle.single.address, 'Am Feldweg');
    });

    testWidgets('einen zweiten gleichen Namens nicht', (tester) async {
      await aufbauen(tester, () => standAnlegen('Zuhause'));
      await tippen(tester, find.widgetWithText(FloatingActionButton, 'Stand'));
      await schreiben(tester, 'Name', 'zuhause');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(
        find.textContaining('gibt es schon'),
        findsOneWidget,
        reason: 'groß und klein geschrieben ist derselbe Stand',
      );
      expect(await staende(tester), hasLength(1));
    });

    testWidgets('ohne Namen nicht', (tester) async {
      await aufbauen(tester);
      await tippen(tester, find.widgetWithText(FloatingActionButton, 'Stand'));
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.textContaining('braucht einen Namen'), findsOneWidget);
      expect(await staende(tester), isEmpty);
    });

    testWidgets('mit unlesbaren Koordinaten nicht', (tester) async {
      await aufbauen(tester);
      await tippen(tester, find.widgetWithText(FloatingActionButton, 'Stand'));
      await schreiben(tester, 'Name', 'Heidkamp');
      await schreiben(tester, 'Koordinaten (freiwillig)', 'hinterm Maisfeld');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      // Geraten wird daran nichts: Eine halbe Koordinate führt in die
      // falsche Gemarkung.
      expect(
        find.textContaining('Die Koordinaten lese ich nicht'),
        findsOneWidget,
      );
      expect(await staende(tester), isEmpty);
    });
  });

  group('Einen Stand ändern', () {
    /// Der Bogen zum Ändern, wie ihn der Stand selbst aufmacht.
    Future<void> bogenAufmachen(WidgetTester tester, ApiaryModel stand) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StandDialog(dienst: dienst, stand: stand),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      });
      await tester.pump();
    }

    testWidgets('der neue Name zieht an den Völkern mit', (tester) async {
      late ApiaryModel stand;
      await tester.runAsync(() async {
        await standAnlegen('Zuhause');
        await volkAnlegen('Zuhause');
        stand = (await dienst.all()).single;
      });
      await bogenAufmachen(tester, stand);

      expect(find.text('Stand ändern'), findsOneWidget);
      await schreiben(tester, 'Name', 'Hausstand');
      expect(
        find.textContaining('zieht an den Völkern'),
        findsOneWidget,
        reason: 'wer umbenennt, soll wissen, was mitgeht',
      );

      await tippen(tester, find.widgetWithText(ElevatedButton, 'Speichern'));

      final alle = await staende(tester);
      expect(alle.single.name, 'Hausstand');
      var volk = <HiveModel>[];
      await tester.runAsync(() async => volk = await datenbank.getAllHives());
      expect(
        volk.single.location,
        'Hausstand',
        reason: 'ein Volk an einem Stand, den es nicht mehr gibt, ist weg',
      );
    });

    testWidgets('auf einen vorhandenen Namen sagt es vorher', (tester) async {
      late ApiaryModel stand;
      await tester.runAsync(() async {
        await standAnlegen('Zuhause');
        await standAnlegen('Heidkamp');
        stand = (await dienst.all()).first;
      });
      await bogenAufmachen(tester, stand);
      await schreiben(tester, 'Name', 'Heidkamp');

      expect(
        find.textContaining('werden zusammengelegt'),
        findsOneWidget,
        reason: 'zwei Stände zu einem ist nicht rückgängig zu machen',
      );
    });

    testWidgets('ein belegter Stand lässt sich nicht löschen', (tester) async {
      late ApiaryModel stand;
      await tester.runAsync(() async {
        await standAnlegen('Zuhause');
        await volkAnlegen('Zuhause');
        stand = (await dienst.all()).single;
      });
      await bogenAufmachen(tester, stand);
      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));

      expect(
        find.textContaining('Hier steht noch etwas: 1 Volk'),
        findsOneWidget,
      );
      // Kein Knopf, der nichts tun darf: In der Rückfrage steht nur
      // „Abbrechen“.
      expect(
        find.widgetWithText(TextButton, 'Löschen'),
        findsOneWidget,
        reason: 'das ist der Knopf im Bogen, nicht einer in der Rückfrage',
      );
      expect(await staende(tester), hasLength(1));
    });

    testWidgets('ein leerer Stand geht nach der Rückfrage weg', (tester) async {
      late ApiaryModel stand;
      await tester.runAsync(() async {
        await standAnlegen('Zuhause');
        stand = (await dienst.all()).single;
      });
      await bogenAufmachen(tester, stand);
      await tippen(tester, find.widgetWithText(TextButton, 'Löschen'));

      expect(find.text('„Zuhause“ löschen?'), findsOneWidget);
      expect(
        find.textContaining('Schilder, die darauf zeigen, gehen mit'),
        findsOneWidget,
      );

      await tippen(
        tester,
        find.widgetWithText(TextButton, 'Löschen').hitTestable(),
      );

      expect(await staende(tester), isEmpty);
    });
  });
}
