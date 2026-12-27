import 'package:beebrain/models/screen_registry.dart';
import 'package:beebrain/screens/settings_screen.dart';
import 'package:beebrain/services/connectivity_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die acht Einstellungs-Abschnitte unter „Mehr“ – am echten Bildschirm.
/// Sie lassen sich auf- und zuklappen, und das Aufklappen wird gemerkt
/// (unter [AppTexts.moreOpenSections], getrennt von den Oberkategorien).
///
/// Zum `runAsync` überall: `testWidgets` läuft in einer Welt mit gestellter
/// Uhr. Alles, was die Datenbank anfasst (Aufbau des Bildschirms, Speichern
/// des Aufklappens), läuft durch `runAsync`.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Baut den Bildschirm frisch auf (wie beim erneuten Öffnen).
  Future<void> oeffneNeu(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityService>.value(
            value: ConnectivityService(),
          ),
        ],
        child: const MaterialApp(
          // Bewusst **ohne** Scaffold, wie in settings_group_fold_test.dart.
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  }

  /// Legt die Datenbank an und zeigt den Bildschirm. Der Merkwert der
  /// Abschnitte steht in `gemerkt`, leer heißt: nichts gemerkt.
  Future<void> zeige(WidgetTester tester, {String gemerkt = ''}) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 8),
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
      if (gemerkt.isNotEmpty) {
        await db.insert('app_settings', {
          'name': AppTexts.moreOpenSections,
          'value': gemerkt,
        });
      }
      await einstellungen.load();
    });

    await oeffneNeu(tester);
  }

  /// Wartet, bis [bedingung] wahr ist – höchstens 150 × 20 ms.
  Future<void> warteBis(
    WidgetTester tester,
    bool Function() bedingung,
    String wasFehlt,
  ) async {
    for (var i = 0; i < 150; i++) {
      if (bedingung()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    fail('Zeitüberschreitung: $wasFehlt');
  }

  /// Die antippbare Zeile eines Abschnitts, über seiner Überschrift.
  Finder kopf(String ueberschrift) => find.ancestor(
    of: find.text(ueberschrift),
    matching: find.byType(InkWell),
  );

  /// Alle Textstücke, die nur aus Ziffern bestehen, innerhalb [zeile].
  Finder zahlenIn(Finder zeile) => find.descendant(
    of: zeile,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Text && RegExp(r'^\d+$').hasMatch(widget.data ?? ''),
    ),
  );

  /// Scrollt, bis die Überschrift sichtbar ist, und tippt sie an.
  Future<void> tippeKopf(WidgetTester tester, String ueberschrift) async {
    await tester.scrollUntilVisible(
      find.text(ueberschrift),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(ueberschrift));
    await tester.pump();
  }

  const verbindung = 'Verbindungsstatus';
  const rechnungsnummern = 'Rechnungsnummern';
  const voelker = 'Völker';
  const waermeschrank = 'Wärmeschrank';
  const bestellungen = 'Bestellungen';
  const mahnwesen = 'Mahnwesen';
  const appInfo = 'App-Information';
  const aktualisierung = 'Aktualisierung';
  const alleAbschnitte = [
    verbindung,
    rechnungsnummern,
    voelker,
    waermeschrank,
    bestellungen,
    mahnwesen,
    appInfo,
    aktualisierung,
  ];

  const bienen = 'Bienen';

  // Inhalte, die nur sichtbar sind, wenn ihr Abschnitt offen ist.
  const inhaltVoelker = 'Zielgewicht in kg';
  const inhaltWaermeschrank = 'Stecker am Wärmeschrank (Tapo)';
  const inhaltAppInfo = 'Datenbankversion';

  testWidgets('beim ersten Aufmachen sind alle acht Abschnitte zu', (
    tester,
  ) async {
    await zeige(tester);

    for (final titel in alleAbschnitte) {
      expect(
        find.text(titel),
        findsOneWidget,
        reason: 'die Überschrift „$titel“ muss als antippbare Zeile stehen',
      );
    }
    expect(
      find.text(inhaltVoelker),
      findsNothing,
      reason:
          'zugeklappt darf in „Völker“ kein Eingabefeld zu sehen sein, '
          'sonst ist der Abschnitt nicht wirklich zu',
    );
    expect(
      find.text(inhaltAppInfo),
      findsNothing,
      reason: 'zugeklappt darf die Datenbankversion nicht zu sehen sein',
    );
  });

  testWidgets('eine Abschnitts-Überschrift antippen klappt auf', (
    tester,
  ) async {
    await zeige(tester);

    await tippeKopf(tester, voelker);

    expect(
      find.text(inhaltVoelker),
      findsOneWidget,
      reason:
          'nach dem Antippen von „Völker“ muss das Zielgewicht stehen, '
          'sonst kommt man am Gerät nicht an die Einstellung',
    );
  });

  testWidgets('nochmal antippen klappt den Abschnitt wieder zu', (
    tester,
  ) async {
    await zeige(tester);
    await tippeKopf(tester, voelker);
    expect(find.text(inhaltVoelker), findsOneWidget);
    // Der zweite Tipp soll auf den gemerkten Stand treffen, nicht auf den
    // alten – wie bei den Oberkategorien.
    await warteBis(
      tester,
      () => einstellungen.text(AppTexts.moreOpenSections, '') == 'voelker',
      'der Merkwert ist nach dem ersten Antippen nicht „voelker“',
    );

    await tippeKopf(tester, voelker);

    expect(
      find.text(inhaltVoelker),
      findsNothing,
      reason: 'das zweite Antippen muss „Völker“ wieder schließen',
    );
  });

  testWidgets('der Pfeil wechselt zwischen zu und offen', (tester) async {
    await zeige(tester);

    expect(
      find.descendant(
        of: kopf(voelker),
        matching: find.byIcon(Icons.expand_more),
      ),
      findsOneWidget,
      reason: 'zugeklappt muss der Pfeil nach unten zeigen',
    );

    await tippeKopf(tester, voelker);

    expect(
      find.descendant(
        of: kopf(voelker),
        matching: find.byIcon(Icons.expand_less),
      ),
      findsOneWidget,
      reason: 'aufgeklappt muss der Pfeil nach oben zeigen',
    );
  });

  testWidgets('neben einer Abschnitts-Überschrift steht keine Zahl', (
    tester,
  ) async {
    await zeige(tester);

    for (final titel in alleAbschnitte) {
      expect(
        zahlenIn(kopf(titel)),
        findsNothing,
        reason:
            'neben „$titel“ darf keine Zahl stehen – ein Abschnitt '
            'hat nichts Zählbares, eine Zahl wäre eine Behauptung',
      );
    }

    // Gegenbeweis: Bei einer Oberkategorie steht sehr wohl eine Zahl, sonst
    // könnte der Test auch bei einer kaputten Zeichenerkennung grün werden.
    expect(
      zahlenIn(kopf(bienen)),
      findsOneWidget,
      reason:
          'neben „Bienen“ (eine Oberkategorie) muss die Anzahl der '
          'Wege stehen – sonst prüft dieser Test nichts',
    );
  });

  testWidgets('das Aufklappen eines Abschnitts wird gemerkt', (tester) async {
    await zeige(tester);
    await tippeKopf(tester, voelker);

    await warteBis(
      tester,
      () => einstellungen.text(AppTexts.moreOpenSections, '') == 'voelker',
      'der Merkwert ist nach dem Antippen nicht „voelker“',
    );

    await oeffneNeu(tester);

    expect(
      find.text(inhaltVoelker),
      findsOneWidget,
      reason:
          'nach dem Neuaufbau muss „Völker“ offen stehen, sonst '
          'verliert der Imker seine Auswahl beim Verlassen des Bildschirms',
    );
  });

  testWidgets('ein gemerkter Abschnitt geht schon offen auf', (tester) async {
    await zeige(tester, gemerkt: SettingsScreen.abschnittAppInfo);

    expect(
      find.text(inhaltAppInfo),
      findsOneWidget,
      reason: 'die gemerkte „App-Information“ muss offen stehen',
    );
    expect(
      find.text(inhaltVoelker),
      findsNothing,
      reason: 'nur der gemerkte Abschnitt darf offen sein',
    );
  });

  testWidgets('einen Abschnitt aufklappen lässt die anderen offen', (
    tester,
  ) async {
    // Aufklappen schließt nichts: Wer „Wärmeschrank“ öffnet, während
    // „Völker“ offen steht, soll „Völker“ nicht erst wieder zuklappen müssen.
    await zeige(tester, gemerkt: SettingsScreen.abschnittVoelker);
    expect(find.text(inhaltVoelker), findsOneWidget);

    await tippeKopf(tester, waermeschrank);

    expect(
      find.text(inhaltWaermeschrank),
      findsOneWidget,
      reason: 'der angetippte Abschnitt „Wärmeschrank“ muss aufgehen',
    );
    expect(
      find.text(inhaltVoelker),
      findsOneWidget,
      reason: 'der vorher offene Abschnitt „Völker“ muss offen bleiben',
    );
    expect(
      find.text(inhaltAppInfo),
      findsNothing,
      reason: 'ein dritter, nie angetippter Abschnitt bleibt zu',
    );
  });

  testWidgets(
    'ein Abschnitt aufklappen ändert den Merkwert der Gruppen nicht',
    (tester) async {
      await zeige(tester);

      await tippeKopf(tester, voelker);
      await warteBis(
        tester,
        () => einstellungen.text(AppTexts.moreOpenSections, '') == 'voelker',
        'der Abschnitt „Völker“ ist nicht gemerkt worden',
      );

      expect(
        einstellungen.text(AppTexts.moreOpenGroups, ''),
        isEmpty,
        reason:
            'ein aufgeklappter Abschnitt darf keine Oberkategorie mit '
            'aufklappen – die Merkwerte sind getrennt',
      );
    },
  );

  testWidgets(
    'eine Oberkategorie aufklappen ändert den Merkwert der Abschnitte nicht',
    (tester) async {
      await zeige(tester);

      await tippeKopf(tester, bienen);
      await warteBis(
        tester,
        () =>
            einstellungen.text(AppTexts.moreOpenGroups, '') ==
            ScreenGroups.bees,
        'die Gruppe „Bienen“ ist nicht gemerkt worden',
      );

      expect(
        einstellungen.text(AppTexts.moreOpenSections, ''),
        isEmpty,
        reason:
            'eine aufgeklappte Oberkategorie darf keinen Abschnitt '
            'aufklappen – die Merkwerte sind getrennt',
      );
    },
  );

  testWidgets('„Unternehmen“ steht als Warnung offen da, ohne Pfeil', (
    tester,
  ) async {
    // Ohne Firmendaten hätte jede Rechnung keinen Absender. Das ist eine
    // Warnung – und eine Warnung, die man erst aufklappen muss, ist keine.
    // Darum steht dieser Abschnitt bewusst **nicht** in
    // [SettingsScreen.abschnitte].
    await zeige(tester);

    expect(
      find.text('Unternehmen'),
      findsOneWidget,
      reason: 'ohne Firmendaten muss die Überschrift „Unternehmen“ stehen',
    );
    expect(
      find.textContaining('Firmendaten sind noch nicht angelegt'),
      findsOneWidget,
      reason:
          'der Hinweis muss ohne Antippen dastehen — sonst erfährt der '
          'Imker erst nach dem Aufklappen, dass seine Rechnung keinen '
          'Absender hätte',
    );
    expect(
      kopf('Unternehmen'),
      findsNothing,
      reason:
          '„Unternehmen“ darf keine antippbare Zeile sein: Es gibt nichts '
          'auf- oder zuzuklappen, und ein Pfeil würde etwas versprechen, '
          'was nicht passiert',
    );
  });

  testWidgets('zweimal schnell antippen klappt zu und bleibt zu', (
    tester,
  ) async {
    // Ohne Warten dazwischen, wie am Gerät mit zwei schnellen Tippern. Das
    // Umschalten baut auf dem auf, was gerade dasteht – nicht auf dem
    // gemerkten Text, der erst nach dem Schreiben in der Datenbank steht.
    await zeige(tester);

    await tippeKopf(tester, voelker);
    await tippeKopf(tester, voelker);

    expect(
      find.text(inhaltVoelker),
      findsNothing,
      reason:
          'zweimal tippen schließt „Völker“, auch wenn das Merken noch '
          'unterwegs ist',
    );

    // Erst beide Schreibvorgänge durchlaufen lassen — sonst bleibt beim
    // Testende eine Uhr offen, die unter der gestellten Zeit nie abläuft.
    // Dieselbe Technik wie in settings_group_fold_test.dart.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(seconds: 11));
    }

    expect(
      einstellungen.text(AppTexts.moreOpenSections, ''),
      isEmpty,
      reason:
          'nach zwei Tippern muss der Merkwert leer sein – sonst hat '
          'der zweite Tipp den Abschnitt wieder aufgeklappt gemerkt',
    );
  });
}
