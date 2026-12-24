import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/apiary_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/relocation_service.dart';
import 'package:beebrain/widgets/apiary_picker.dart';
import 'package:beebrain/widgets/relocate_prompt.dart';

/// Völker umsetzen: der Bogen, in dem der Umzug zusammengestellt wird.
///
/// Geschrieben wird erst beim Übernehmen, und zwar an einer Stelle
/// ([RelocationService.apply]). Hier wird geprüft, was der Bogen zusagt und
/// was er verhindert: Zwei Völker auf derselben Nummer stünden am selben
/// Platz mit derselben Zahl, und ein Umzug, der nichts verschiebt, bekäme
/// eine Maßnahme über nichts.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 5, 20, 9);

  Future<void> leer() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 44),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  Future<HiveModel> volk(
    String id, {
    int? nummer,
    String? ort,
    String? platz,
  }) async {
    final neu = HiveModel(
      id: id,
      number: nummer,
      qrId: 'hive-$id',
      location: ort,
      position: platz,
      createdAt: jetzt,
    );
    await datenbank.insertHive(neu);
    return neu;
  }

  /// Die Uhr ein Stück laufen lassen, damit die Datenbank antworten kann.
  ///
  /// In `testWidgets` steht die Zeit still: Ohne das käme die vorgeschlagene
  /// Nummer nie an, und der Knopf bliebe für immer grau.
  Future<void> nachlaufen(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() async {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
    }
    await tester.pump();
  }

  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.tap(was);
    await nachlaufen(tester);
  }

  int? zurueck;
  var geschlossen = false;

  /// Den Bogen aufmachen und warten, bis die Nummern gerechnet sind.
  Future<void> oeffne(WidgetTester tester, List<HiveModel> voelker) async {
    zurueck = null;
    geschlossen = false;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 2200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                zurueck = await askToRelocate(
                  ctx,
                  hives: voelker,
                  dienst: RelocationService(datenbank),
                );
                geschlossen = true;
              },
              child: const Text('umsetzen'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('umsetzen'));
    await nachlaufen(tester);
  }

  FilledButton knopf(WidgetTester tester) => tester.widget<FilledButton>(
    find.widgetWithText(FilledButton, 'Umsetzen'),
  );

  /// Die Nummernfelder, je Volk eines – in der Reihenfolge der Liste. Das
  /// letzte Textfeld im Bogen ist die Notiz.
  Finder nummernfeld(int wievieltes) => find.byType(TextField).at(wievieltes);
  Finder notizfeld() => find.byType(TextField).last;

  String nummerIn(WidgetTester tester, int wievieltes) =>
      tester.widget<TextField>(nummernfeld(wievieltes)).controller!.text;

  /// Einen Stand aus der Auswahl nehmen – er muss dafür angelegt sein.
  Future<void> standWaehlen(WidgetTester tester, String name) async {
    await tippen(tester, find.byType(ApiaryPickerField));
    await tippen(tester, find.text(name).last);
  }

  group('Was der Bogen zeigt', () {
    testWidgets('ohne Völker kommt gar kein Bogen', (tester) async {
      await tester.runAsync(leer);
      await oeffne(tester, const []);

      expect(find.text('Volk umsetzen'), findsNothing);
      expect(geschlossen, isTrue);
      expect(zurueck, isNull);
    });

    testWidgets('ein Volk heißt „Volk umsetzen“', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(
        () => volk('a', nummer: 1, ort: 'Zuhause'),
      );
      await oeffne(tester, [eins!]);

      expect(find.text('Volk umsetzen'), findsOneWidget);
    });

    testWidgets('mehrere werden gezählt', (tester) async {
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(
        () async => [
          await volk('a', nummer: 1, ort: 'Zuhause'),
          await volk('b', nummer: 2, ort: 'Heidkamp'),
          await volk('c', nummer: 3, ort: 'Heidkamp'),
        ],
      );
      await oeffne(tester, voelker!);

      expect(find.text('3 Völker umsetzen'), findsOneWidget);
    });

    testWidgets('stehen alle am selben Stand, ist der schon eingetragen', (
      tester,
    ) async {
      // Dann geht es meist nur eine Reihe weiter, und niemand muss den Stand
      // noch einmal wählen.
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(
        () async => [
          await volk('a', nummer: 1, ort: 'Heidkamp', platz: 'Reihe 1'),
          await volk('b', nummer: 2, ort: 'Heidkamp', platz: 'Reihe 1'),
        ],
      );
      await oeffne(tester, voelker!);

      expect(find.text('Heidkamp'), findsOneWidget);
      expect(find.text('Stand wählen'), findsNothing);
    });

    testWidgets('stehen sie verstreut, wird nichts geraten', (tester) async {
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(
        () async => [
          await volk('a', nummer: 1, ort: 'Zuhause'),
          await volk('b', nummer: 2, ort: 'Heidkamp'),
        ],
      );
      await oeffne(tester, voelker!);

      expect(find.text('Stand wählen'), findsOneWidget);
    });

    testWidgets('die Nummern am Ziel stehen vorgeschlagen da', (tester) async {
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(() async {
        await ApiaryService(datenbank).create(name: 'Heidkamp');
        await volk('steht', nummer: 7, ort: 'Heidkamp');
        return [
          await volk('a', nummer: 1, ort: 'Zuhause'),
          await volk('b', nummer: 2, ort: 'Zuhause'),
        ];
      });
      await oeffne(tester, voelker!);
      await standWaehlen(tester, 'Heidkamp');

      // Hinter der höchsten, die am Ziel steht – fortlaufend.
      expect(nummerIn(tester, 0), '8');
      expect(nummerIn(tester, 1), '9');
    });

    testWidgets('die Nummer steht schon beim Aufmachen da', (tester) async {
      // Ohne das bliebe das Feld leer, bis jemand den Stand wechselt – und
      // wer nur eine Reihe weiterrückt, wechselt ihn nie.
      await tester.runAsync(leer);
      final eins = await tester.runAsync(
        () => volk('a', nummer: 3, ort: 'Zuhause'),
      );
      await oeffne(tester, [eins!]);

      expect(
        nummerIn(tester, 0),
        '3',
        reason: 'wer schon dasteht, behält seine Nummer',
      );
    });

    testWidgets('sagt je Volk, was mit ihm geschieht', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(
        () => volk('a', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1'),
      );
      await oeffne(tester, [eins!]);

      // Vorbelegt ist „Zuhause" ohne Aufstellungsort: Der Platz fällt weg.
      expect(find.textContaining('Von „1 Reihe 1 Zuhause“'), findsOneWidget);
    });

    testWidgets('ins Nummernfeld kommen nur Ziffern', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(
        () => volk('a', nummer: 1, ort: 'Zuhause'),
      );
      await oeffne(tester, [eins!]);

      await tester.enterText(nummernfeld(0), 'a7b');
      await tester.pump();

      expect(nummerIn(tester, 0), '7');
    });
  });

  group('Was der Bogen verhindert', () {
    testWidgets('ändert sich nichts, bleibt der Knopf grau', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(
        () => volk('a', nummer: 1, ort: 'Zuhause'),
      );
      await oeffne(tester, [eins!]);

      expect(find.textContaining('Es ändert sich nichts'), findsOneWidget);
      expect(
        knopf(tester).onPressed,
        isNull,
        reason: 'eine Maßnahme über nichts gehört nicht in den Verlauf',
      );
    });

    testWidgets('zwei Völker auf derselben Nummer gehen nicht', (tester) async {
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(
        () async => [
          await volk('a', nummer: 1, ort: 'Zuhause'),
          await volk('b', nummer: 2, ort: 'Heidkamp'),
        ],
      );
      await oeffne(tester, voelker!);

      await tester.enterText(nummernfeld(0), '5');
      await tester.pump();
      await tester.enterText(nummernfeld(1), '5');
      await tester.pump();

      expect(find.text('doppelt'), findsNWidgets(2));
      expect(
        knopf(tester).onPressed,
        isNull,
        reason: 'beide stünden am selben Platz mit derselben Zahl',
      );
    });

    testWidgets('eine Zahl allein ist nicht doppelt', (tester) async {
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(
        () async => [
          await volk('a', nummer: 1, ort: 'Zuhause'),
          await volk('b', nummer: 2, ort: 'Heidkamp'),
        ],
      );
      await oeffne(tester, voelker!);

      await tester.enterText(nummernfeld(0), '5');
      await tester.pump();
      await tester.enterText(nummernfeld(1), '6');
      await tester.pump();

      expect(find.text('doppelt'), findsNothing);
      expect(knopf(tester).onPressed, isNotNull);
    });

    testWidgets('Abbrechen lässt die Völker stehen', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(
        () => volk('a', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1'),
      );
      await oeffne(tester, [eins!]);

      await tippen(tester, find.text('Abbrechen'));

      expect(zurueck, isNull);
      final frisch = await tester.runAsync(() => datenbank.getHive('a'));
      expect(frisch!.position, 'Reihe 1');
      final spuren = await tester.runAsync(() => datenbank.getHiveActions('a'));
      expect(spuren, isEmpty);
    });
  });

  group('Umsetzen', () {
    testWidgets('schreibt Stand, Platz und Nummer ans Volk', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(() async {
        await ApiaryService(datenbank).create(name: 'Heidkamp');
        return volk('a', nummer: 1, ort: 'Zuhause', platz: 'Reihe 1');
      });
      await oeffne(tester, [eins!]);
      await standWaehlen(tester, 'Heidkamp');

      await tippen(tester, find.text('Umsetzen'));

      expect(zurueck, 1);
      final frisch = await tester.runAsync(() => datenbank.getHive('a'));
      expect(frisch!.location, 'Heidkamp');
      expect(frisch.position, '');
    });

    testWidgets('hinterlässt die Spur mit dem alten Platz', (tester) async {
      // Ohne sie wäre der Umzug spurlos: Der neue Platz steht am Volk, der
      // alte nirgends.
      await tester.runAsync(leer);
      final eins = await tester.runAsync(() async {
        await ApiaryService(datenbank).create(name: 'Heidkamp');
        return volk('a', nummer: 4, ort: 'Zuhause', platz: 'Reihe 1');
      });
      await oeffne(tester, [eins!]);
      await standWaehlen(tester, 'Heidkamp');

      await tippen(tester, find.text('Umsetzen'));

      final spuren = await tester.runAsync(() => datenbank.getHiveActions('a'));
      expect(spuren!.single.type, HiveActionTypes.moved);
      expect(spuren.single.fromLocation, 'Zuhause');
      expect(spuren.single.fromPosition, 'Reihe 1');
      expect(spuren.single.fromNumber, 4);
    });

    testWidgets('die Notiz kommt an die Maßnahme', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(() async {
        await ApiaryService(datenbank).create(name: 'Heidkamp');
        return volk('a', nummer: 1, ort: 'Zuhause');
      });
      await oeffne(tester, [eins!]);
      await standWaehlen(tester, 'Heidkamp');

      await tester.enterText(notizfeld(), '  mit dem Hänger gefahren ');
      await tester.pump();
      await tippen(tester, find.text('Umsetzen'));

      final spuren = await tester.runAsync(() => datenbank.getHiveActions('a'));
      expect(spuren!.single.note, 'mit dem Hänger gefahren');
    });

    testWidgets('eine leere Nummer lässt die alte stehen', (tester) async {
      await tester.runAsync(leer);
      final eins = await tester.runAsync(() async {
        await ApiaryService(datenbank).create(name: 'Heidkamp');
        return volk('a', nummer: 9, ort: 'Zuhause');
      });
      await oeffne(tester, [eins!]);
      await standWaehlen(tester, 'Heidkamp');

      await tester.enterText(nummernfeld(0), '');
      await tester.pump();
      await tippen(tester, find.text('Umsetzen'));

      final frisch = await tester.runAsync(() => datenbank.getHive('a'));
      expect(frisch!.number, 9);
      expect(frisch.location, 'Heidkamp');
    });

    testWidgets('zählt, wie viele wirklich umziehen', (tester) async {
      // Eines steht schon am Ziel – das zieht nicht um, es steht bereits da.
      await tester.runAsync(leer);
      final voelker = await tester.runAsync(() async {
        await ApiaryService(datenbank).create(name: 'Heidkamp');
        return [
          await volk('steht', nummer: 1, ort: 'Heidkamp'),
          await volk('zieht', nummer: 2, ort: 'Zuhause'),
        ];
      });
      await oeffne(tester, voelker!);
      await standWaehlen(tester, 'Heidkamp');

      expect(
        find.textContaining('kommt bei einem Volk als Maßnahme'),
        findsOneWidget,
      );

      await tippen(tester, find.text('Umsetzen'));

      expect(zurueck, 1);
      final spuren = await tester.runAsync(
        () => datenbank.getHiveActions('steht'),
      );
      expect(spuren, isEmpty, reason: 'wer schon dasteht, zieht nicht um');
    });
  });
}
