import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/letter_list_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// Der Bildschirm „Briefe“ – was dasteht, wenn man eine Zeile liest und
/// wenn man löscht.
///
/// Geprüft wird die Oberfläche auf den Briefen, die in der Datenbank liegen.
/// Der Bearbeiten-Knopf führt in den Brief-Editor und wird hier nicht
/// geöffnet; das gehört zum Editor.
///
/// Die Datumsangaben stehen fest (2026), weil der Bildschirm nach Jahr nicht
/// filtert. Erwartet wird jeweils der Text, wie er auf dem Bildschirm stehen
/// muss – nicht das Ergebnis einer Funktion, die dasselbe rechnet.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  const uuid = Uuid();

  /// Ein frisches Schema in einer Datenbank im Speicher.
  Future<void> schema() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  /// Ein Brief. Ohne [angelegt] gilt der 1. März 2026 als Anlagedatum.
  Future<void> brief({
    String? betreff,
    String status = 'draft',
    String? empfaenger,
    String? ort,
    DateTime? briefdatum,
    DateTime? angelegt,
  }) => datenbank.insertLetter(
    LetterModel(
      id: uuid.v4(),
      subject: betreff,
      status: status,
      recipientName: empfaenger,
      recipientCity: ort,
      letterDate: briefdatum,
      createdAt: angelegt ?? DateTime(2026, 3, 1),
    ),
  );

  /// Polling statt fester Wartezeit: jede Runde gibt der echten Datenbank
  /// – die in einem eigenen Isolate läuft – einen Schritt.
  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() bedingung, {
    required String warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      if (bedingung()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('nicht eingetreten: $warum');
  }

  /// Den Bildschirm aufbauen, ohne auf die Daten zu warten.
  Future<void> aufbauen(
    WidgetTester tester,
    Future<void> Function() fuellen,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await schema();
      await fuellen();
    });
    await tester.pumpWidget(const MaterialApp(home: LetterListScreen()));
  }

  /// Den Bildschirm aufmachen und abwarten, bis der Fortschrittskreis weg ist.
  Future<void> bereit(
    WidgetTester tester,
    Future<void> Function() fuellen,
  ) async {
    await aufbauen(tester, fuellen);
    await wartenBis(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      warum: 'der Fortschrittskreis verschwindet nach dem Laden',
    );
  }

  /// Antippen und die Animation abwarten – für Knöpfe und Dialoge.
  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Die Karte, in der [text] steht.
  Finder karte(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(Card));

  /// Datum, wie es dasteht: TT.MM.JJJJ.
  String datum(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')}.${d.year}';

  testWidgets(
    'zeigt beim Laden einen Fortschrittskreis, bis die Briefe da sind',
    (tester) async {
      await aufbauen(tester, () => brief(betreff: 'Angebot Honig'));

      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
        reason:
            'Solange die Datenbank liest, muss der Kreis stehen – '
            'sonst sieht der Imker eine leere Liste und glaubt, es gäbe keine Briefe.',
      );

      await wartenBis(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        warum: 'der Fortschrittskreis verschwindet nach dem Laden',
      );
    },
  );

  testWidgets(
    'ist nichts da, steht „Keine Briefe vorhanden“ mit dem Knopf für den ersten Brief',
    (tester) async {
      await bereit(tester, () async {});

      expect(
        find.text('Keine Briefe vorhanden'),
        findsOneWidget,
        reason:
            'In der leeren Liste muss der Hinweis stehen, sonst wirkt der '
            'leere Bildschirm wie ein Fehler.',
      );
      expect(
        find.text('Ersten Brief erstellen'),
        findsOneWidget,
        reason:
            'In der leeren Liste muss der Knopf stehen, damit man direkt '
            'den ersten Brief anfangen kann.',
      );
    },
  );

  testWidgets('eine Zeile zeigt den Betreff', (tester) async {
    await bereit(tester, () => brief(betreff: 'Angebot Honig'));

    expect(
      karte('Angebot Honig'),
      findsOneWidget,
      reason:
          'Der Betreff ist die Überschrift der Zeile – ohne ihn findet '
          'man den Brief nicht wieder.',
    );
  });

  testWidgets('fehlt der Betreff, steht „(ohne Betreff)“ da', (tester) async {
    await bereit(tester, () => brief(betreff: null, empfaenger: 'Brand'));

    expect(
      karte('(ohne Betreff)'),
      findsOneWidget,
      reason:
          'Ein Brief ohne Betreff braucht eine Zeile mit diesem Hinweis. '
          'Eine leere Überschrift sähe aus wie ein kaputter Eintrag.',
    );
  });

  testWidgets(
    'ein Brief, der versandt ist, zeigt „Versandt“ – ein Entwurf „Entwurf“',
    (tester) async {
      await bereit(tester, () async {
        await brief(betreff: 'Verschickt', status: 'sent');
        await brief(betreff: 'Liegt noch', status: 'draft');
      });

      expect(
        find.descendant(
          of: karte('Verschickt'),
          matching: find.text('Versandt'),
        ),
        findsOneWidget,
        reason: 'Ein Brief mit Status „sent“ muss „Versandt“ tragen.',
      );
      expect(
        find.descendant(
          of: karte('Verschickt'),
          matching: find.text('Entwurf'),
        ),
        findsNothing,
        reason: 'Der versandte Brief darf nicht zusätzlich „Entwurf“ tragen.',
      );
      expect(
        find.descendant(
          of: karte('Liegt noch'),
          matching: find.text('Entwurf'),
        ),
        findsOneWidget,
        reason: 'Ein Brief mit Status „draft“ muss „Entwurf“ tragen.',
      );
      expect(
        find.descendant(
          of: karte('Liegt noch'),
          matching: find.text('Versandt'),
        ),
        findsNothing,
        reason:
            'Ein Entwurf darf nicht als „Versandt“ erscheinen – die beiden '
            'Schilder dürfen sich nicht vertauschen, sonst glaubt der Imker, '
            'ein Brief sei unterwegs.',
      );
    },
  );

  testWidgets(
    'darunter stehen Name und Ort, der Trenner nur wenn beides da ist',
    (tester) async {
      await bereit(tester, () async {
        await brief(
          betreff: 'Mit Ort',
          empfaenger: 'Müller GmbH',
          ort: 'Celle',
        );
        await brief(betreff: 'Ohne Ort', empfaenger: 'Imkerei Brand');
        await brief(betreff: 'Ohne Name', ort: 'Uelzen');
        await brief(betreff: 'Ohne beides');
      });

      expect(
        find.descendant(
          of: karte('Mit Ort'),
          matching: find.text('Müller GmbH · Celle'),
        ),
        findsOneWidget,
        reason: 'Name und Ort stehen mit Mittelpunkt getrennt untereinander.',
      );
      expect(
        find.descendant(
          of: karte('Ohne Ort'),
          matching: find.text('Imkerei Brand'),
        ),
        findsOneWidget,
        reason:
            'Fehlt der Ort, steht nur der Name – ohne abgeschnittenen Trenner.',
      );
      expect(
        find.descendant(
          of: karte('Ohne Name'),
          matching: find.text('– · Uelzen'),
        ),
        findsOneWidget,
        reason:
            'Fehlt der Name, steht ein Gedankenstrich an seiner Stelle, '
            'danach der Ort.',
      );
      expect(
        find.descendant(of: karte('Ohne beides'), matching: find.text('–')),
        findsOneWidget,
        reason:
            'Fehlen Name und Ort, steht nur der Gedankenstrich – keine leere Zeile.',
      );
    },
  );

  testWidgets('das Datum ist das Briefdatum, fehlt es das Anlagedatum', (
    tester,
  ) async {
    await bereit(tester, () async {
      await brief(
        betreff: 'Mit Briefdatum',
        briefdatum: DateTime(2026, 2, 14),
        angelegt: DateTime(2026, 3, 1),
      );
      await brief(betreff: 'Ohne Briefdatum', angelegt: DateTime(2026, 4, 7));
    });

    expect(
      find.descendant(
        of: karte('Mit Briefdatum'),
        matching: find.text('14.02.2026'),
      ),
      findsOneWidget,
      reason:
          'Steht ein Briefdatum am Brief, zählt das – nicht, wann er '
          'in der App angelegt wurde.',
    );
    expect(
      find.descendant(
        of: karte('Mit Briefdatum'),
        matching: find.text(datum(DateTime(2026, 3, 1))),
      ),
      findsNothing,
      reason: 'Das Anlagedatum darf neben einem Briefdatum nicht mit stehen.',
    );
    expect(
      find.descendant(
        of: karte('Ohne Briefdatum'),
        matching: find.text(datum(DateTime(2026, 4, 7))),
      ),
      findsOneWidget,
      reason:
          'Fehlt das Briefdatum, muss das Anlagedatum einspringen – '
          'sonst bleibt die Zeile ohne Datum.',
    );
  });

  testWidgets(
    'Löschen fragt nach, und Abbrechen lässt den Brief stehen – auch in der Datenbank',
    (tester) async {
      await bereit(tester, () => brief(betreff: 'Angebot Honig'));

      await tippe(
        tester,
        find.descendant(
          of: karte('Angebot Honig'),
          matching: find.text('Löschen'),
        ),
      );

      expect(
        find.text('Brief löschen'),
        findsOneWidget,
        reason:
            'Der Dialog zum Löschen muss mit seiner Überschrift erscheinen.',
      );
      expect(
        find.text('„Angebot Honig“ wirklich löschen?'),
        findsOneWidget,
        reason:
            'Die Rückfrage nennt den Betreff, damit man den richtigen '
            'Brief bestätigt.',
      );

      await tippe(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Abbrechen'),
        ),
      );

      expect(
        find.byType(AlertDialog),
        findsNothing,
        reason: 'Abbrechen muss den Dialog schließen.',
      );
      expect(
        karte('Angebot Honig'),
        findsOneWidget,
        reason: 'Abbrechen darf den Brief nicht von der Liste nehmen.',
      );
      final briefe = await tester.runAsync(() => datenbank.getAllLetters());
      expect(
        briefe?.map((b) => b.subject).toList(),
        ['Angebot Honig'],
        reason: 'Abbrechen darf den Brief auch nicht aus der Datenbank nehmen.',
      );
    },
  );

  /// Zwei Briefe, den ersten in der Zeile „Angebot Honig“ löschen.
  Future<void> ersterLoeschen(WidgetTester tester) async {
    await bereit(tester, () async {
      await brief(betreff: 'Angebot Honig');
      await brief(betreff: 'Rechnung Wachs');
    });

    await tippe(
      tester,
      find.descendant(
        of: karte('Angebot Honig'),
        matching: find.text('Löschen'),
      ),
    );
    await tippe(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Löschen'),
      ),
    );
  }

  testWidgets(
    'Löschen nimmt in der Datenbank genau den einen Brief weg und lässt den zweiten stehen',
    (tester) async {
      await ersterLoeschen(tester);

      final briefe = await tester.runAsync(() async {
        for (var i = 0; i < 150; i++) {
          final liste = await datenbank.getAllLetters();
          if (liste.length == 1) return liste;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        return datenbank.getAllLetters();
      });
      expect(
        briefe?.map((b) => b.subject).toList(),
        ['Rechnung Wachs'],
        reason:
            'In der Datenbank darf genau der eine Brief fehlen – der zweite '
            'muss bleiben.',
      );
    },
  );

  testWidgets(
    'nach dem Löschen verschwindet die Zeile von der Liste, der andere Brief bleibt',
    (tester) async {
      await ersterLoeschen(tester);

      // Auf die **fertige** Liste warten, nicht bloß auf das Verschwinden:
      // Während neu geladen wird, steht der Fortschrittskreis da, und dann
      // sind beide Zeilen weg. Würde hier nur auf „Angebot Honig“ geachtet,
      // wäre das Warten schon mitten im Laden zufrieden – und der Test sähe
      // einen Bildschirm, auf dem nichts steht, als Beweis an.
      await wartenBis(
        tester,
        () =>
            karte('Angebot Honig').evaluate().isEmpty &&
            karte('Rechnung Wachs').evaluate().length == 1,
        warum: 'die Liste steht mit nur noch „Rechnung Wachs“ da',
      );
      expect(
        karte('Angebot Honig'),
        findsNothing,
        reason: 'Der gelöschte Brief darf nicht stehen bleiben.',
      );
      expect(
        karte('Rechnung Wachs'),
        findsOneWidget,
        reason: 'Der andere Brief darf beim Löschen nicht mit verschwinden.',
      );
    },
  );

  testWidgets(
    'ein Betreff aus lauter Leerzeichen gilt wie keiner – in Liste und Dialog',
    (tester) async {
      // Hier lag ein Fehler: Die Liste prüfte auf einen **leeren** Betreff,
      // die Rückfrage nur auf `null`. Ein Brief mit einem Betreff aus
      // Leerzeichen stand darum in der Liste als „(ohne Betreff)“, aber in
      // der Rückfrage als nichts zwischen zwei Anführungszeichen – und
      // niemand konnte lesen, was er da löscht.
      await bereit(tester, () => brief(betreff: '   '));

      expect(
        karte('(ohne Betreff)'),
        findsOneWidget,
        reason:
            'Ein Betreff aus lauter Leerzeichen ist keiner – die Zeile '
            'muss denselben Hinweis tragen wie ein Brief ganz ohne Betreff.',
      );

      await tippe(
        tester,
        find.descendant(
          of: karte('(ohne Betreff)'),
          matching: find.text('Löschen'),
        ),
      );

      expect(
        find.text('„Brief“ wirklich löschen?'),
        findsOneWidget,
        reason:
            'Auch bei einem Betreff aus Leerzeichen muss im Dialog das Wort '
            '„Brief“ stehen. Liste und Rückfrage müssen dieselbe Regel '
            'sehen, sonst widersprechen sie sich über denselben Brief.',
      );
    },
  );

  testWidgets(
    'ein Brief ohne Betreff fragt im Dialog nach „Brief“, nicht nach einer leeren Stelle',
    (tester) async {
      await bereit(tester, () => brief(betreff: null));

      await tippe(
        tester,
        find.descendant(
          of: karte('(ohne Betreff)'),
          matching: find.text('Löschen'),
        ),
      );

      expect(
        find.text('„Brief“ wirklich löschen?'),
        findsOneWidget,
        reason:
            'Ohne Betreff steht im Dialog das Wort „Brief“ zwischen den '
            'Anführungszeichen – eine leere Stelle wäre unverständlich.',
      );
    },
  );
}
