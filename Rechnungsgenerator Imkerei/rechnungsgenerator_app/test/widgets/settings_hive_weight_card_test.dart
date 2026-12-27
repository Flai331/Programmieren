import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/settings_screen.dart';
import 'package:beebrain/services/connectivity_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Karte „Zielgewicht" in den Einstellungen – am echten Bildschirm.
///
/// Der Hinweis unter dem Feld sagt, **was gelesen wird**. Ein Hinweis, der
/// erst nach dem Speichern stimmt, ist genau dann falsch, wenn man ihn
/// braucht: beim Tippen. Darum wird hier getippt und nicht nur gespeichert.
///
/// Zum `runAsync` überall: `testWidgets` läuft mit gestellter Uhr, sqflite
/// mit echter. Alles, was die Datenbank anfasst, muss durch `runAsync`.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> zeige(WidgetTester tester, {String? ziel}) async {
    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 8));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        einstellungen.databaseOverride = null;
        einstellungen.resetForTests();
        HiveTargetWeights.useDefaults();
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      einstellungen.databaseOverride = db;
      if (ziel != null) {
        await db.insert('app_settings', {
          'name': AppTexts.hiveTargetWeights,
          'value': ziel,
        });
      }
      // Seit Build 126 steht „Völker“ zugeklappt da. Diese Datei prüft
      // den **Inhalt** des Abschnitts, nicht das Aufklappen – darum steht
      // er hier von vornherein offen. Dass das Tippen klappt, prüft
      // test/widgets/settings_section_fold_test.dart.
      await db.insert('app_settings', {
        'name': AppTexts.moreOpenSections,
        'value': SettingsScreen.abschnittVoelker,
      });
      await einstellungen.load();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityService>.value(
              value: ConnectivityService()),
        ],
        // Mit Scaffold: `SettingsScreen` ist ein Tab und bringt keines
        // mit – ohne eines hat der ScaffoldMessenger niemanden, dem er
        // eine Meldung zeigen könnte.
        child: const MaterialApp(
          home: Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
  }

  Finder feld() => find.widgetWithText(TextField, 'Zielgewicht in kg');

  Future<void> tippe(WidgetTester tester, String text) async {
    await tester.enterText(feld(), text);
    await tester.pump();
  }

  testWidgets('die Karte steht unter „Völker“', (tester) async {
    await zeige(tester);

    expect(find.text('Völker'), findsOneWidget);
    expect(feld(), findsOneWidget);
  });

  testWidgets('leer sagt die Karte, dass nichts geraten wird',
      (tester) async {
    await zeige(tester);

    expect(find.textContaining('Leer heißt: kein Ziel'), findsOneWidget);
  });

  testWidgets('das Gespeicherte steht im Feld', (tester) async {
    await zeige(tester, ziel: '20, Ableger:12');

    expect(
        tester.widget<TextField>(feld()).controller!.text, '20, Ableger:12');
    expect(find.textContaining('alle → 20 kg'), findsOneWidget);
    expect(find.textContaining('Ableger → 12 kg'), findsOneWidget);
  });

  testWidgets('der Hinweis läuft beim Tippen mit', (tester) async {
    await zeige(tester);
    await tippe(tester, '18,5, Ableger:9');

    expect(find.textContaining('alle → 18,5 kg'), findsOneWidget);
    expect(find.textContaining('Ableger → 9 kg'), findsOneWidget);
    // Eng gefasst: die Futterausbeute-Karte darunter sagt auch „Leer heißt".
    expect(find.textContaining('Leer heißt: kein Ziel'), findsNothing);
  });

  testWidgets('ohne allgemeine Zahl steht da, wen das nicht trifft',
      (tester) async {
    await zeige(tester);
    await tippe(tester, 'Ableger:9');

    expect(find.textContaining('Völker anderer Art bekommen kein Ziel'),
        findsOneWidget);
  });

  testWidgets('ein Tippfehler wird benannt, nicht stillschweigend gelesen',
      (tester) async {
    await zeige(tester);
    await tippe(tester, 'ziemlich schwer');

    expect(find.textContaining('lässt sich kein Zielgewicht lesen'),
        findsOneWidget);
    expect(find.textContaining('0,5 bis 100 kg'), findsOneWidget);
  });

  testWidgets('gespeichert gilt es sofort am Volk', (tester) async {
    await zeige(tester);
    await tippe(tester, '20, Ableger:12');

    // Der Knopf steht unter dem Falz – ohne Scrollen trifft der Tipp nichts.
    final knopf = find.descendant(
      of: find.ancestor(of: feld(), matching: find.byType(Card)),
      matching: find.widgetWithText(FilledButton, 'Speichern'),
    );
    await tester.ensureVisible(knopf);
    await tester.pump();
    await tester.tap(knopf);

    // Gespeichert wird in echter Zeit; die Meldung kommt erst danach.
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.textContaining('Zielgewicht gespeichert')
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }

    expect(HiveTargetWeights.forKind(null), 20);
    expect(HiveTargetWeights.forKind('Ableger'), 12);
    expect(find.textContaining('Zielgewicht gespeichert'), findsOneWidget);
  });
}
