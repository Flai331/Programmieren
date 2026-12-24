import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/travel_log_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Wanderbuch: welche Umzüge im Buch stehen, wie sie sich nach Jahr und
/// Stand eingrenzen lassen und was in einer Zeile steht.
///
/// Warum: Das Buch liest alles aus den Maßnahmen der Völker ab (siehe
/// [MoveLog]). Ein Fehler in der Filterlogik oder in der Beschriftung fiele
/// am Stand erst beim Ausdruck auf – darum wird hier jede Zeile einzeln
/// geprüft, und die Filter so, dass sich Jahr und Stand gegenseitig
/// ausschließen können.
///
/// Das Drucken wird **nicht** geprüft. Es ruft `SharePlus` auf, was im
/// Testumfeld nicht läuft. Das ist kein Versehen, sondern bewusst ausgelassen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Die Namen der Stände wandern über PlaceShorts in die Volksnamen. Ohne
  // Zurücksetzen stünde ein Kürzel aus einem Test im nächsten.
  tearDown(() => PlaceShorts.use(const {}));

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<Database> leer() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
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
    return db;
  }

  Future<void> volk(String id,
          {required String ort, String platz = '', int? nr}) =>
      datenbank.insertHive(
        HiveModel(
          id: id,
          number: nr,
          qrId: 'hive-$id',
          location: ort,
          position: platz,
          createdAt: jetzt,
        ),
      );

  Future<void> umzug(
    String id,
    String volkId,
    DateTime wann, {
    String? vonOrt,
    String? vonPlatz,
    int? vonNr,
    String? notiz,
  }) =>
      datenbank.insertHiveAction(
        HiveActionModel(
          id: id,
          hiveId: volkId,
          date: wann,
          type: HiveActionTypes.moved,
          note: notiz,
          fromLocation: vonOrt,
          fromPosition: vonPlatz,
          fromNumber: vonNr,
          createdAt: wann,
        ),
      );

  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() fertig, {
    String? warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (fertig()) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht erreicht: ${warum ?? 'Bedingung'}');
  }

  // Die Datenbank antwortet außerhalb der Testuhr. Ein paar Runden, damit
  // Chips, Dialoge und Speichervorgänge zur Ruhe kommen.
  Future<void> ruhig(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 4200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: TravelLogScreen()));
    await tester.pump();
    await wartenBis(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      warum: 'das Wanderbuch hat seine Umzüge geladen',
    );
  }

  /// Antippen und danach zur Ruhe kommen lassen: Dialoge und Chips laufen
  /// mit einer Animation aus, die `pump()` allein nicht abwartet.
  Future<void> tippen(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await ruhig(tester);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder chip(String text) => find.widgetWithText(ChoiceChip, text);

  // Oben steht die Jahresleiste, darunter die Standleiste: Das erste „Alle“
  // gehört zu den Jahren.
  Finder alleJahr() => find.widgetWithText(ChoiceChip, 'Alle').first;

  Future<void> einrichten(
    WidgetTester tester,
    Future<void> Function() daten,
  ) async {
    await tester.runAsync(leer);
    await tester.runAsync(daten);
  }

  // Zwei Völker, zwei Jahre: Volk a fährt 2025 von Zuhause nach Heidkamp,
  // Volk b fährt 2026 von Waldstand nach Zuhause.
  Future<void> zweiJahre() async {
    await volk('a', nr: 1, ort: 'Heidkamp', platz: 'Reihe 2');
    await volk('b', nr: 2, ort: 'Zuhause', platz: 'Ablegerstand');
    await umzug('u1', 'a', DateTime(2025, 4, 1, 9),
        vonOrt: 'Zuhause', vonPlatz: 'Wirtschaftsstand', vonNr: 3);
    await umzug('u2', 'b', DateTime(2026, 3, 1, 9),
        vonOrt: 'Waldstand', vonPlatz: 'Reihe 1', vonNr: 5);
  }

  // Ein Volk, ein Umzug 2025 von Zuhause nach Heidkamp.
  Future<void> einUmzug() async {
    await volk('a', nr: 1, ort: 'Heidkamp', platz: 'Reihe 2');
    await umzug('u1', 'a', DateTime(2025, 4, 1, 9),
        vonOrt: 'Zuhause', vonPlatz: 'Wirtschaftsstand', vonNr: 3);
  }

  // Ein Volk, zwei Umzüge im selben Jahr.
  Future<void> zweiUmzuegeImJahr() async {
    await volk('a', nr: 1, ort: 'Heidkamp', platz: 'Reihe 2');
    await umzug('u1', 'a', DateTime(2025, 4, 1, 9),
        vonOrt: 'Zuhause', vonPlatz: 'Wirtschaftsstand', vonNr: 3);
    await umzug('u2', 'a', DateTime(2025, 6, 1, 9),
        vonOrt: 'Zuhause', vonPlatz: 'Wirtschaftsstand', vonNr: 3);
  }

  // Ein Volk, das innerhalb **eines** Standes umgesetzt wurde: Herkunft und
  // Ziel heißen beide „Zuhause“, nur Platz und Nummer wechseln.
  Future<void> umzugImSelbenStand() async {
    await volk('a', nr: 4, ort: 'Zuhause', platz: 'Reihe 2');
    await umzug('u1', 'a', DateTime(2025, 4, 1, 9),
        vonOrt: 'Zuhause', vonPlatz: 'Reihe 1', vonNr: 3);
  }

  // Ein Volk, dessen einziger Umzug keine Herkunft hat (Build 84 oder frei
  // eingetragen). Es steht heute in Zuhause · Wirtschaftsstand · Nr. 1.
  Future<void> umzugOhneHerkunft({String? notiz}) async {
    await volk('a', nr: 1, ort: 'Zuhause', platz: 'Wirtschaftsstand');
    await umzug('u1', 'a', DateTime(2026, 5, 2, 9), notiz: notiz);
  }

  group('Die Filterleisten', () {
    testWidgets('ohne Umzug steht der Hinweis', (tester) async {
      await einrichten(tester, () async {
        await volk('a', nr: 1, ort: 'Heidkamp', platz: 'Reihe 2');
      });
      await oeffne(tester);

      expect(
        find.textContaining('Noch kein Umzug eingetragen.'),
        findsOneWidget,
        reason: 'ohne Maßnahmen gibt es nichts zu filtern, aber einen Hinweis',
      );
      expect(
        find.byType(ChoiceChip),
        findsNothing,
        reason: 'ohne Umzüge gibt es keine Filter',
      );
    });

    testWidgets('bei einem Jahr steht keine Jahresleiste', (tester) async {
      await einrichten(tester, zweiUmzuegeImJahr);
      await oeffne(tester);

      expect(
        find.text('Jahr'),
        findsNothing,
        reason: 'ein Jahr lässt sich nicht eingrenzen, die Leiste bliebe leer',
      );
    });

    testWidgets('bei einem Stand steht keine Standleiste', (tester) async {
      await einrichten(tester, umzugImSelbenStand);
      await oeffne(tester);

      expect(
        find.text('Stand'),
        findsNothing,
        reason: 'wer innerhalb eines Standes umsetzt, hat nur einen Stand im '
            'Buch – eine Leiste mit einem Knopf grenzt nichts ein',
      );
      expect(
        find.byType(ChoiceChip),
        findsNothing,
        reason: 'auch kein einzelnes „Alle“, das nichts zu tun hätte',
      );
      expect(
        find.text('1 Umzug'),
        findsOneWidget,
        reason: 'der Umzug selbst steht sehr wohl im Buch',
      );
    });

    testWidgets('bei zwei Jahren steht die Jahresleiste', (tester) async {
      await einrichten(tester, zweiJahre);
      await oeffne(tester);

      expect(find.text('Jahr'), findsOneWidget);
      expect(alleJahr(), findsOneWidget);
      expect(chip('2026'), findsOneWidget);
      expect(chip('2025'), findsOneWidget);
    });

    testWidgets('ein Jahr antippen lässt nur dessen Umzüge stehen',
        (tester) async {
      await einrichten(tester, zweiJahre);
      await oeffne(tester);

      await tippen(tester, chip('2025'));

      expect(find.text('1 Umzug'), findsOneWidget);
      expect(
        find.text('1 Reihe 2 Heidkamp'),
        findsOneWidget,
        reason: 'der Umzug von 2025 gehört zu Volk a',
      );
      expect(
        find.text('2 Ablegerstand Zuhause'),
        findsNothing,
        reason: 'der Umzug von 2026 ist ausgeblendet',
      );
    });

    testWidgets('bei zwei Ständen steht die Standleiste', (tester) async {
      await einrichten(tester, einUmzug);
      await oeffne(tester);

      expect(find.text('Stand'), findsOneWidget);
      expect(chip('Zuhause'), findsOneWidget);
      expect(chip('Heidkamp'), findsOneWidget);
    });

    testWidgets('einen Stand antippen lässt nur Umzüge stehen, die ihn berühren',
        (tester) async {
      await einrichten(tester, zweiJahre);
      await oeffne(tester);

      await tippen(tester, chip('Heidkamp'));

      // Heidkamp ist das Ziel von u1, u2 berührt Heidkamp nicht.
      expect(find.text('1 Umzug'), findsOneWidget);
      expect(find.text('1 Reihe 2 Heidkamp'), findsOneWidget);
      expect(find.text('2 Ablegerstand Zuhause'), findsNothing);
    });

    testWidgets('„Alle“ nimmt den Filter wieder weg', (tester) async {
      await einrichten(tester, zweiJahre);
      await oeffne(tester);

      await tippen(tester, chip('2025'));
      expect(find.text('1 Umzug'), findsOneWidget);

      await tippen(tester, alleJahr());

      expect(
        find.text('2 Umzüge'),
        findsOneWidget,
        reason: 'mit „Alle“ stehen wieder alle Umzüge im Buch',
      );
    });

    testWidgets('passt nichts, steht der andere Satz', (tester) async {
      await einrichten(tester, zweiJahre);
      await oeffne(tester);

      // Der Umzug von Waldstand ist 2026, der von 2025 führt nicht dorthin.
      await tippen(tester, chip('2025'));
      await tippen(tester, chip('Waldstand'));

      expect(
        find.text('Kein Umzug, auf den die Auswahl passt.'),
        findsOneWidget,
        reason: 'die Auswahl schließt sich aus, also steht der zweite Satz',
      );
      expect(
        find.textContaining('Noch kein Umzug eingetragen.'),
        findsNothing,
        reason: 'es gibt Umzüge, nur keinen zur Auswahl',
      );
    });
  });

  group('Die Zählzeile', () {
    testWidgets('ein Umzug heißt „1 Umzug“', (tester) async {
      await einrichten(tester, einUmzug);
      await oeffne(tester);

      expect(find.text('1 Umzug'), findsOneWidget);
      expect(
        find.text('1 Umzüge'),
        findsNothing,
        reason: 'die Einzahl gilt auch bei genau einem Umzug',
      );
    });

    testWidgets('zwei Umzüge heißen „2 Umzüge“', (tester) async {
      await einrichten(tester, zweiUmzuegeImJahr);
      await oeffne(tester);

      expect(find.text('2 Umzüge'), findsOneWidget);
      expect(find.text('1 Umzug'), findsNothing);
    });
  });

  group('Was in einer Zeile steht', () {
    testWidgets('die Zeile zeigt Volk, Datum und den Weg', (tester) async {
      await einrichten(tester, () async {
        await volk('a', nr: 1, ort: 'Zuhause', platz: 'Wirtschaftsstand');
        await umzug('u1', 'a', jetzt,
            vonOrt: 'Heidkamp', vonPlatz: 'Reihe 2', vonNr: 2);
      });
      await oeffne(tester);

      // Der Name entsteht aus Nummer, Aufstellungsort und Standort; das
      // Datum über AppUtils.formatDate, der Weg aus Herkunft und heutigem
      // Platz des Volkes.
      expect(
        find.text('1 Wirtschaftsstand Zuhause'),
        findsOneWidget,
        reason: 'der Volksname steht als Überschrift der Zeile',
      );
      expect(find.text(AppUtils.formatDate(jetzt)), findsOneWidget);
      expect(
        find.text(
          'Heidkamp · Reihe 2 · Nr. 2 → Zuhause · Wirtschaftsstand · Nr. 1',
        ),
        findsOneWidget,
        reason: 'Herkunft, Pfeil und heutiger Platz in dieser Reihenfolge',
      );
    });

    testWidgets('fehlt die Herkunft, steht ein Fragezeichen', (tester) async {
      await einrichten(tester, () => umzugOhneHerkunft());
      await oeffne(tester);

      expect(
        find.text('? → Zuhause · Wirtschaftsstand · Nr. 1'),
        findsOneWidget,
        reason: 'ohne Herkunft wird nichts erfunden, sondern ein Fragezeichen '
            'gesetzt',
      );
    });

    testWidgets('die eigene Notiz steht darunter', (tester) async {
      await einrichten(
        tester,
        () => umzugOhneHerkunft(notiz: 'bei Nebel gefahren'),
      );
      await oeffne(tester);

      expect(
        find.text('bei Nebel gefahren'),
        findsOneWidget,
        reason: 'die Notiz des Imkers steht in der Zeile',
      );
    });

    testWidgets('ohne Notiz steht dort nichts zusätzlich', (tester) async {
      await einrichten(tester, () => umzugOhneHerkunft());
      await oeffne(tester);

      expect(
        find.text('? → Zuhause · Wirtschaftsstand · Nr. 1'),
        findsOneWidget,
        reason: 'die Zeile selbst ist da',
      );
      expect(
        find.textContaining('Nebel'),
        findsNothing,
        reason: 'ohne eingetragene Notiz steht auch keine dort',
      );
    });

    testWidgets('eine Zeile antippen macht das Volk auf', (tester) async {
      await einrichten(tester, einUmzug);
      await oeffne(tester);

      await tippen(tester, find.text('1 Reihe 2 Heidkamp'));
      // Die Stockkarte lädt ihrerseits aus der Datenbank, darum fragen und
      // nicht warten: Auf dem CI-Läufer braucht sie länger als hier.
      await wartenBis(
        tester,
        () => find.text('Stammdaten').evaluate().isNotEmpty,
        warum: 'die Stockkarte des angetippten Volkes',
      );

      expect(
        find.text('Stammdaten'),
        findsOneWidget,
        reason: 'die Zeile ist kein Schaustück, sondern der Weg zum Volk – '
            'wer im Buch etwas sucht, will von dort ans Volk',
      );
    });
  });

  group('Die Zeile im Kopf des Ausdrucks', () {
    testWidgets('Abbrechen ändert nichts', (tester) async {
      final db = (await tester.runAsync(leer))!;
      await oeffne(tester);

      await tippen(tester, find.byIcon(Icons.edit_note));
      expect(find.byType(AlertDialog), findsOneWidget);

      await tippen(tester, find.widgetWithText(TextButton, 'Abbrechen'));
      expect(
        find.byType(AlertDialog),
        findsNothing,
        reason: 'Abbrechen schließt den Dialog',
      );

      final zeilen = await tester.runAsync(
        () => db.query(
          'app_settings',
          where: 'name = ?',
          whereArgs: [AppTexts.travelLogHeader],
        ),
      );
      expect(
        zeilen,
        isEmpty,
        reason: 'ohne Speichern steht nichts in den Einstellungen',
      );
      expect(einstellungen.text(AppTexts.travelLogHeader, ''), '');
    });

    testWidgets('Speichern schreibt die Zeile', (tester) async {
      final db = (await tester.runAsync(leer))!;
      await oeffne(tester);

      await tippen(tester, find.byIcon(Icons.edit_note));
      final feld = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(feld, 'Reg.-Nr. 12345');
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
      await tester.pump();
      // Das Speichern läuft über die Datenbank: erst fragen, bis der Wert
      // angekommen ist.
      await wartenBis(
        tester,
        () =>
            einstellungen.text(AppTexts.travelLogHeader, '') ==
            'Reg.-Nr. 12345',
        warum: 'die Zeile im Kopf ist gespeichert',
      );

      expect(find.byType(AlertDialog), findsNothing);
      // Frisch aus der Datenbank gelesen, nicht aus dem Zwischenspeicher.
      final zeilen = await tester.runAsync(
        () => db.query(
          'app_settings',
          where: 'name = ?',
          whereArgs: [AppTexts.travelLogHeader],
        ),
      );
      expect(zeilen, hasLength(1));
      expect(zeilen!.single['value'], 'Reg.-Nr. 12345');
    });
  });
}
