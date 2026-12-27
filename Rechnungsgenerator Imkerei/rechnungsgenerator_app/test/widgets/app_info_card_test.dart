import 'package:beebrain/build_info.dart';
import 'package:beebrain/screens/settings_screen.dart';
import 'package:beebrain/services/connectivity_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Karte „App-Information" in den Einstellungen — am echten Bildschirm.
///
/// Dort standen früher feste Werte: ein falscher Name („Rechnungsgenerator
/// Pro"), eine Datenbankversion 1 statt 24 und eine API-Version, die es nicht
/// gibt. Der Test prüft, dass die echten Werte stehen und die erfundenen
/// Zeilen verschwunden sind.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> zeige(WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        einstellungen.databaseOverride = null;
        einstellungen.resetForTests();
        // Sonst trägt der nächste Test seine Tabellen in dieselbe Datenbank ein.
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      einstellungen.databaseOverride = db;
      // Seit Build 126 steht „App-Information“ zugeklappt da. Diese Datei prüft
      // den **Inhalt** des Abschnitts, nicht das Aufklappen – darum steht
      // er hier von vornherein offen. Dass das Tippen klappt, prüft
      // test/widgets/settings_section_fold_test.dart.
      await db.insert('app_settings', {
        'name': AppTexts.moreOpenSections,
        'value': SettingsScreen.abschnittAppInfo,
      });
      await einstellungen.load();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityService>.value(
              value: ConnectivityService()),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    // Den Abfragen im initState echte Zeit geben, dann neu zeichnen.
    await tester.runAsync(() =>
        Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
  }

  /// Eine Zeile der Karte, die Bezeichnung und Wert zugleich trägt. So zählt
  /// nur die Zeile selbst, nicht ein gleicher Wert an anderer Stelle.
  ///
  /// `Flexible` wird dabei ausgepackt: Bezeichnung und Wert stecken darin,
  /// damit bei großer Schrift keiner von beiden aus dem Bild läuft. Das ist
  /// Layout und ändert nichts daran, was in der Zeile steht. (`Expanded` ist
  /// ein `Flexible`, also sind beide gedeckt.)
  Finder zeile(String bezeichnung, String wert) => find.byWidgetPredicate(
        (w) {
          if (w is! Row) return false;
          final texte = w.children
              .map((kind) => kind is Flexible ? kind.child : kind)
              .whereType<Text>()
              .map((t) => t.data)
              .toList();
          return texte.contains(bezeichnung) && texte.contains(wert);
        },
      );

  testWidgets('die Karte zeigt den echten Namen, Build, Version und Schema',
      (tester) async {
    await zeige(tester);

    expect(zeile('Anwendung', kAppName), findsOneWidget,
        reason: 'der Name kommt aus build_info.dart, nicht aus einer Vorgabe');
    expect(zeile('Version', kAppVersion), findsOneWidget);
    expect(zeile('Build', '#$kBuildNumber'), findsOneWidget);
    expect(
        zeile('Datenbankversion', DatabaseService.schemaVersion.toString()),
        findsOneWidget,
        reason: 'die Schemaversion ist 24, nicht die frühere feste 1');
  });

  testWidgets('die erfundenen Zeilen sind weg', (tester) async {
    await zeige(tester);

    expect(find.textContaining('API-Version'), findsNothing);
    expect(find.text('Rechnungsgenerator Pro'), findsNothing);
    expect(find.text('Synchronisierung'), findsNothing,
        reason: 'mit dem Dienst ist auch der Abschnitt gegangen');
  });
}
