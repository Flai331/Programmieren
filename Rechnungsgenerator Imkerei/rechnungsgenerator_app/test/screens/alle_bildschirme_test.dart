// Dieser Test braucht die Testhaken der Datenbank und der Einstellungen.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:beebrain/app_theme.dart';
import 'package:beebrain/models/screen_registry.dart' show ScreenHost;
import 'package:beebrain/screens/screen_builders.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/services.dart' show ConnectivityService;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/betrieb_saat.dart';
import '../support/schriftstufen.dart';

/// Jeder Bildschirm der App baut auf einem vollen Betrieb auf.
///
/// Bis Build 96 wurde jeder Bildschirm nur daraufhin geprüft, dass es ihn
/// gibt – `expect(const XScreen(), isNotNull)` im Rauchtest. Gebaut wurde
/// keiner. Ein Bildschirm, der an echten Daten scheitert (eine Liste ohne
/// Eintrag, ein Datum in der Zukunft, eine Zahl, die es dreimal gibt),
/// kam damit durch jeden Lauf und fiel erst Klaas am Gerät auf.
///
/// Hier wird gebaut: dieselbe Saat, auf der auch der Bildermacher die
/// Bilder malt (`tool/bildermacher/`), und dann jeder der Bildschirme aus
/// [ScreenBuilders.all] – einer nach dem anderen, mit laufender Datenbank.
///
/// Geprüft wird nicht, wie etwas aussieht. Dafür sind die Bilder da.
/// Geprüft wird, dass nichts fliegt und dass etwas dasteht.
void main() {
  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
    await saeBetrieb(db, datenbank);
  });

  tearDownAll(() async {
    datenbank.databaseForTests = null;
    einstellungen.databaseOverride = null;
    einstellungen.resetForTests();
    await db.close();
  });

  /// Baut [bildschirm] auf und lässt die Datenbankabfragen durchlaufen.
  Future<void> baueAuf(
    WidgetTester tester,
    Widget bildschirm, {
    double schriftstufe = 1.0,
  }) async {
    await tester.pumpWidget(
      // Derselbe Rahmen wie in `main.dart`: ohne den Provider fliegt
      // alles heraus, was die Verbindung anzeigt. Das Scaffold stellt
      // den Untergrund, den Rechnungsliste und Start sonst von der
      // Navigation bekommen.
      ChangeNotifierProvider<ConnectivityService>.value(
        value: ConnectivityService(),
        child: MaterialApp(
          theme: BeeBrainTheme.dunkel(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(schriftstufe)),
            child: Scaffold(body: bildschirm),
          ),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );

    // Die Bildschirme holen ihre Zahlen aus der Datenbank. Das sind echte
    // Runden, keine Zeitgeber – also abwechselnd laufen lassen und
    // zeichnen, bis nichts mehr nachkommt.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  for (final stufe in schriftstufen) {
    for (final eintrag in ScreenBuilders.all.entries) {
      testWidgets('${eintrag.key} baut auf einem vollen Betrieb auf'
          '${beiSchrift(stufe)}', (tester) async {
        // Ein Handy, wie Klaas es in der Hand hält.
        tester.view.devicePixelRatio = 2.0;
        tester.view.physicalSize = const Size(828, 1792);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await baueAuf(
          tester,
          eintrag.value(_StummerGastgeber()),
          schriftstufe: stufe,
        );

        // `pumpWidget` schluckt nichts: Wäre beim Aufbauen etwas geflogen,
        // stünde es hier. Der Test wäre schon rot – diese Zeile sagt nur,
        // woran es lag.
        expect(
          tester.takeException(),
          isNull,
          reason: 'Bildschirm "${eintrag.key}" ist beim Aufbauen geflogen',
        );

        // Ein roter Fehlerkasten statt des Bildschirms gilt nicht als
        // aufgebaut: Flutter fängt den Fehler im Bauvorgang ab und malt
        // ihn hin, ohne dass oben etwas ankommt.
        expect(
          find.byType(ErrorWidget),
          findsNothing,
          reason: 'Bildschirm "${eintrag.key}" zeigt einen Fehlerkasten',
        );

        // Und es steht etwas da: ein Wort oder ein Zeichen. Ein Bildschirm,
        // auf dem nichts zu lesen und nichts zu sehen ist, hat zwar
        // aufgebaut, nützt aber nichts – und genau so sieht es aus, wenn
        // eine Abfrage still nichts zurückgibt.
        expect(
          find.byWidgetPredicate((w) => w is Text || w is Icon),
          findsWidgets,
          reason: 'Bildschirm "${eintrag.key}" zeigt weder Text noch Zeichen',
        );
      });
    }
  }
}

/// Der Gastgeber, den die Navigation sonst stellt. Beim Aufbauen springt
/// nichts weiter, also tut er nichts.
class _StummerGastgeber implements ScreenHost {
  @override
  void goToScreen(String key, {String? invoiceStatusFilter}) {}

  /// Die Rechnungsliste fragt danach, welcher Filter gesetzt ist. `'all'`
  /// ist der Wert, mit dem die App startet – ein anderer zeigte eine
  /// gefilterte, oft leere Liste.
  @override
  String get invoiceFilter => 'all';
}
