// Dieser Test braucht die Testhaken der Datenbank.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/warmer_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Wärmeschrank am Schrank: hineinstellen, warten, herausnehmen.
///
/// Geprüft war bisher nur, dass der Bildschirm aufgeht. Was er wirklich tut,
/// hängt aber an drei Fragen, die hintereinander kommen – welche Eimer, wie
/// lange, und was danach damit geschieht –, und jede davon lässt sich
/// abbrechen. Ein Abbruch, der den Eimer trotzdem herausnimmt, wäre am
/// Schrank nicht zu bemerken und im Verlauf eine Lüge.
///
/// Darum steht hier: was der Einstell-Bogen vorschlägt, was er mit einer
/// unbrauchbaren Zahl macht, was ein Abbruch bei jeder der beiden Fragen
/// bewirkt, und was nach dem Herausnehmen am Eimer steht.
///
/// **Die Weckzeiten laufen über eigenes Kotlin** ([WarmerAlarms.channel]).
/// Im Test antwortet eine Attrappe – ohne sie bliebe jeder Aufruf
/// unbeantwortet, und das Hineinstellen käme nie zurück.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final honig = HoneyService();

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Was die Weckzeiten melden. Steht `meldetGern` auf false, sagt das Handy
  /// nein – die Uhr muss trotzdem laufen.
  var meldetGern = true;

  void weckerAttrappe() {
    bote().setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      switch (ruf.method) {
        case 'canNotify':
        case 'requestPermission':
          return meldetGern;
        case 'schedule':
          return meldetGern;
        default:
          return true;
      }
    });
  }

  Future<void> eimerAnlegen({
    required String id,
    required String code,
    required int nummer,
    String zustand = HoneyStates.readyToBottle,
    String? ort,
  }) =>
      datenbank.insertHoneyBucket(HoneyBucketModel(
        id: id,
        code: code,
        number: nummer,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        state: zustand,
        location: ort,
        createdAt: DateTime(2026, 7, 14, 18),
      ));

  /// Säen und den Bildschirm aufbauen – beides mit echter Uhr.
  ///
  /// Im Testkörper steht die Uhr still; was dort an echtem Datei-I/O
  /// angestoßen wird, kommt nie zurück, und der Bildschirm bliebe für immer
  /// auf dem Ladekringel stehen.
  Future<Database> starten(
    WidgetTester tester, {
    Future<void> Function(Database db)? saat,
  }) async {
    late Database db;
    weckerAttrappe();
    await tester.runAsync(() async {
      db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      if (saat != null) await saat(db);
    });
    addTearDown(() async {
      bote().setMockMethodCallHandler(WarmerAlarms.channel, null);
      meldetGern = true;
      HoneyWarmer.useDefaults();
      datenbank.databaseForTests = null;
      await db.close();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(
          const MaterialApp(home: WarmerScreen(place: 'Wärmeschrank')));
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
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Die laufenden Uhren, gelesen mit echter Uhr.
  Future<List<WarmerTimer>> laufende(WidgetTester tester) async {
    var alle = const <WarmerTimer>[];
    await tester.runAsync(() async => alle = await honig.runningWarmers());
    return alle;
  }

  Future<HoneyBucketModel?> eimer(WidgetTester tester, String id) async {
    HoneyBucketModel? gefunden;
    await tester.runAsync(() async => gefunden = await honig.bucketById(id));
    return gefunden;
  }

  group('Der leere Schrank', () {
    testWidgets('sagt, dass nichts drinsteht', (tester) async {
      await starten(tester);

      expect(find.text('Wärmeschrank'), findsWidgets);
      expect(find.text('Es steht nichts drin.'), findsOneWidget);
    });

    testWidgets('ohne freien Eimer sagt er es, statt ein leeres Blatt zu '
        'öffnen', (tester) async {
      await starten(tester);
      await tippen(tester, find.text('Eimer hineinstellen'));

      expect(find.textContaining('keinen Eimer, der hineinkönnte'),
          findsOneWidget);
      expect(find.text('Welche Eimer kommen hinein?'), findsNothing);
    });

    testWidgets('ein leerer Eimer zählt nicht als freier', (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(
            id: 'b1', code: 'SO-26-001', nummer: 1,
            zustand: HoneyStates.empty);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));

      expect(find.textContaining('keinen Eimer, der hineinkönnte'),
          findsOneWidget);
    });
  });

  group('Hineinstellen', () {
    testWidgets('ein einzelner Eimer steht gleich an, mit seinem Vorschlag',
        (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));

      expect(find.text('Welche Eimer kommen hinein?'), findsOneWidget);
      // Beim ersten Mal 48 Stunden – gerechnet hat sie der Dienst.
      expect(find.widgetWithText(TextField, '48'), findsOneWidget);
      expect(find.text('Hineinstellen'), findsOneWidget);
    });

    testWidgets('bei zweien ist keiner vorgewählt und der Knopf aus',
        (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
        await eimerAnlegen(id: 'b2', code: 'SO-26-002', nummer: 2);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));

      final knopf = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Hineinstellen'));
      expect(knopf.onPressed, isNull);

      await tippen(tester, find.text('SO-26-001 · Sommerblüte'));
      await tippen(tester, find.text('SO-26-002 · Sommerblüte'));
      expect(find.text('2 Eimer hineinstellen'), findsOneWidget);
    });

    testWidgets('der Eimer steht danach drin und die Uhr läuft',
        (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      await tippen(tester, find.text('Hineinstellen'));

      final uhren = await laufende(tester);
      expect(uhren.length, 1);
      expect(uhren.first.warmer.requiredHours, 48);
      expect(find.text('1 Eimer drin.'), findsOneWidget);
    });

    testWidgets('der Eimer zieht an den Ort des Schranks um', (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(
            id: 'b1', code: 'SO-26-001', nummer: 1, ort: 'Honiglager');
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      await tippen(tester, find.text('Hineinstellen'));

      expect((await eimer(tester, 'b1'))?.location, 'Wärmeschrank');
    });

    testWidgets('eine eigene Stundenzahl wird genommen', (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      // Der Vorschlag steht im Feld; ein stark kandierter Eimer braucht
      // laenger, und dann gilt die eigene Zahl.
      await tester.enterText(find.byType(TextField).first, '36');
      await tester.pump();
      await tippen(tester, find.text('Hineinstellen'));

      final uhren = await laufende(tester);
      expect(uhren.length, 1);
      expect(uhren.first.warmer.requiredHours, 36);
    });

    testWidgets('eine unbrauchbare Stundenzahl wird nicht geraten',
        (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      // 999 ist keine Wärmeschrankdauer, sondern ein Tippfehler. Der Eimer
      // geht trotzdem hinein – gewählt hat ihn der Imker –, aber mit der
      // Regel des Dienstes.
      await tester.enterText(find.byType(TextField).first, '999');
      await tester.pump();
      await tippen(tester, find.text('Hineinstellen'));

      final uhren = await laufende(tester);
      expect(uhren.length, 1);
      expect(uhren.first.warmer.requiredHours, 48);
    });

    testWidgets('ohne Erlaubnis für Meldungen läuft die Uhr trotzdem',
        (tester) async {
      meldetGern = false;
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      await tippen(tester, find.text('Hineinstellen'));

      expect((await laufende(tester)).length, 1);
    });
  });

  group('Maßnahmen zwischendurch', () {
    testWidgets('ohne eine steht da, was eine täte', (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));

      expect(find.textContaining('nach 6 h Eimer drehen'), findsOneWidget);
    });

    testWidgets('eine eingetragene steht in der Liste und lässt sich wieder '
        'wegnehmen', (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      await tippen(tester, find.text('hinzufügen'));

      expect(find.text('Eimer drehen'), findsOneWidget);
      await tippen(tester, find.text('Eimer drehen'));
      await tester.enterText(find.byType(TextField).last, '6');
      await tester.pump();
      await tippen(tester, find.text('Übernehmen'));

      // Jetzt steht sie in der Liste des Bogens.
      expect(find.byIcon(Icons.alarm), findsOneWidget);
      await tippen(tester, find.byIcon(Icons.close));
      expect(find.byIcon(Icons.alarm), findsNothing);
    });
  });

  group('Herausnehmen', () {
    /// Einen Eimer hineinstellen, damit etwas zum Herausnehmen da ist.
    Future<Database> mitEimerDrin(WidgetTester tester) async {
      final db = await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
      });
      await tippen(tester, find.text('Eimer hineinstellen'));
      await tippen(tester, find.text('Hineinstellen'));
      return db;
    }

    testWidgets('abgebrochene Ortsfrage lässt den Eimer drin',
        (tester) async {
      await mitEimerDrin(tester);
      await tippen(tester, find.text('herausnehmen'));

      expect(find.textContaining('Wohin kommt Eimer'), findsOneWidget);
      await tippen(tester, find.text('Abbrechen'));

      expect((await laufende(tester)).length, 1);
      expect(find.text('1 Eimer drin.'), findsOneWidget);
    });

    testWidgets('abgebrochene Maßnahmenfrage lässt den Eimer drin',
        (tester) async {
      await mitEimerDrin(tester);
      await tippen(tester, find.text('herausnehmen'));
      await tippen(tester, find.text('Übernehmen'));

      expect(find.text('Und danach?'), findsOneWidget);
      await tippen(tester, find.text('Abbrechen'));

      expect((await laufende(tester)).length, 1);
    });

    testWidgets('mit „nichts" ist er heraus und der Zustand bleibt',
        (tester) async {
      await mitEimerDrin(tester);
      await tippen(tester, find.text('herausnehmen'));
      await tippen(tester, find.text('Übernehmen'));
      await tippen(tester, find.text('nichts'));

      expect(await laufende(tester), isEmpty);
      expect(find.text('Es steht nichts drin.'), findsOneWidget);
      expect((await eimer(tester, 'b1'))?.state, HoneyStates.readyToBottle);
    });

    testWidgets('mit einem Zustand steht der danach am Eimer',
        (tester) async {
      await mitEimerDrin(tester);
      await tippen(tester, find.text('herausnehmen'));
      await tippen(tester, find.text('Übernehmen'));
      // Der eigene Zustand des Eimers steht nicht zur Wahl – eine Zeile
      // „Zustand gesetzt", die nichts setzt, macht den Verlauf unlesbar.
      expect(find.text(HoneyStates.labelOf(HoneyStates.readyToBottle)),
          findsNothing);
      await tippen(
          tester, find.text(HoneyStates.labelOf(HoneyStates.seeded)));

      expect((await eimer(tester, 'b1'))?.state, HoneyStates.seeded);
    });
  });

  group('Die Karte des laufenden Eimers', () {
    testWidgets('warnt, wenn er zu lange drinsteht', (tester) async {
      await starten(tester, saat: (db) async {
        await eimerAnlegen(id: 'b1', code: 'SO-26-001', nummer: 1);
        // Vor vier Tagen hineingestellt: über der Höchstdauer von 72 h.
        await db.insert('honey_bucket_events', {
          'id': 'e1',
          'bucket_id': 'b1',
          'kind': HoneyEventKinds.warmerIn,
          'date': DateTime.now()
              .subtract(const Duration(days: 4))
              .toIso8601String(),
          'note': '48 h',
          'created_at': DateTime(2026, 7, 14).toIso8601String(),
        });
      });

      expect(find.textContaining('Steht zu lange'), findsOneWidget);
      expect(find.text('1 Eimer drin.'), findsOneWidget);
    });
  });
}
