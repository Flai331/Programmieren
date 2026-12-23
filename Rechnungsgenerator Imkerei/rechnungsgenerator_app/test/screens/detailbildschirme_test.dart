// Dieser Test braucht die Testhaken der Datenbank und der Einstellungen.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:beebrain/app_theme.dart';
import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/apiary_screen.dart';
import 'package:beebrain/screens/apiary_walk_screen.dart';
import 'package:beebrain/screens/booking_rules_screen.dart';
import 'package:beebrain/screens/design_customizer_screen.dart';
import 'package:beebrain/screens/hive_action_edit_screen.dart';
import 'package:beebrain/screens/honey_bucket_new_screen.dart';
import 'package:beebrain/screens/pdf_preview_screen.dart';
import 'package:beebrain/screens/run_action_screen.dart';
import 'package:beebrain/screens/season_task_detail_screen.dart';
import 'package:beebrain/services/apiary_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/services.dart' show ConnectivityService;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/betrieb_saat.dart';

/// Die Bildschirme, die man aus einer Liste heraus öffnet.
///
/// `alle_bildschirme_test.dart` baut seit Build 97 alles auf, was in
/// [ScreenBuilders.all] steht – also die Bildschirme, zu denen die Leiste
/// unten und „Mehr“ führen. Die hier stehen dort nicht: Man kommt auf sie,
/// indem man eine Zeile antippt, und sie brauchen die Kennung dessen, was
/// in der Zeile stand. Darum liefen sie bis Build 97 in keinem Test mit
/// und standen zu siebt bei null Prozent, zusammen fast zweitausend
/// Zeilen – die größte Lücke, die es noch gab.
///
/// Die Kennungen kommen aus der gesäten Datenbank, nicht aus einer Liste
/// im Test: Zwei Wahrheiten über dieselben Völker liefen schon einmal
/// auseinander.
///
/// Geprüft wird, dass nichts fliegt und dass etwas dasteht – nicht, wie es
/// aussieht. Dafür sind die Bilder aus `tool/bildermacher/` da.
void main() {
  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  late Database db;

  // Aus der Saat gelesen, einmal für alle Tests.
  late String volkId;
  late String volkName;
  late String firmaId;
  late String standId;
  late String standName;
  late List<HiveModel> standVoelker;
  late SeasonTaskStatus aufgabe;

  // Alles, was die PDF-Vorschau fertig mitgebracht bekommt.
  late InvoiceModel rechnung;
  late CompanyModel firma;
  late CustomerModel kunde;
  late List<InvoiceItemModel> posten;
  late DesignSettingsModel design;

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

    final voelker = await datenbank.getAllHives();
    expect(voelker, isNotEmpty, reason: 'Die Saat hat keine Völker gesät');
    volkId = voelker.first.id;
    volkName = voelker.first.name ?? 'Volk ${voelker.first.number}';

    final firmen = await datenbank.getAllCompanies();
    expect(firmen, isNotEmpty, reason: 'Die Saat hat keine Firma gesät');
    firma = firmen.first;
    firmaId = firma.id;

    final staende = await ApiaryService().all();
    expect(staende, isNotEmpty, reason: 'Die Saat hat keine Stände gesät');
    standId = staende.first.id;
    standName = staende.first.name;

    // Genau der Weg, den auch der Standbildschirm geht: Die Plätze des
    // Standes bringen ihre Völker mit. Ein Volk kennt seinen Stand nur
    // über den Namen, nicht über eine Kennung.
    final plaetze = await ApiaryService().spots(standName);
    standVoelker = [for (final platz in plaetze) ...platz.hives];
    expect(
      standVoelker,
      isNotEmpty,
      reason: 'Auf dem ersten Stand steht kein Volk',
    );

    final aufgaben = await SeasonService().loadAll();
    expect(
      aufgaben,
      isNotEmpty,
      reason: 'Der Saisonplan kennt zu diesem Betrieb keine Aufgabe',
    );
    aufgabe = aufgaben.first;

    // Die PDF-Vorschau rechnet nichts nach: Sie bekommt die Rechnung samt
    // Kunde, Posten und Gestaltung fertig übergeben. Genommen wird die
    // erste Rechnung, zu der es beides gibt.
    final rechnungen = await datenbank.getAllInvoices();
    expect(rechnungen, isNotEmpty, reason: 'Die Saat hat keine Rechnung gesät');
    rechnung = rechnungen.first;
    posten = await datenbank.getInvoiceItems(rechnung.id);
    final gefunden = await datenbank.getCustomer(rechnung.customerId);
    expect(
      gefunden,
      isNotNull,
      reason: 'Zur ersten Rechnung fehlt der Kunde in der Saat',
    );
    kunde = gefunden!;
    final gestaltung = await datenbank.getDesignSettings(firmaId);
    expect(
      gestaltung,
      isNotNull,
      reason: 'Zur Firma fehlt die Gestaltung in der Saat',
    );
    design = gestaltung!;
  });

  tearDownAll(() async {
    datenbank.databaseForTests = null;
    einstellungen.databaseOverride = null;
    einstellungen.resetForTests();
    await db.close();
  });

  /// Baut [bildschirm] auf und lässt die Datenbankabfragen durchlaufen.
  ///
  /// Derselbe Rahmen wie in `alle_bildschirme_test.dart`, nur ohne das
  /// eigene Scaffold: Diese Bildschirme bringen ihres selbst mit, weil sie
  /// eine Kopfzeile mit Zurück-Pfeil brauchen.
  Future<void> baueAuf(
    WidgetTester tester,
    Widget bildschirm, {
    double schriftstufe = 1.0,
  }) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<ConnectivityService>(
        create: (_) => ConnectivityService(),
        child: MaterialApp(
          theme: BeeBrainTheme.dunkel(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(schriftstufe)),
            child: bildschirm,
          ),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );

    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Dieselben drei Zusicherungen wie beim großen Aufbautest.
  void stehtDa(WidgetTester tester, String was) {
    expect(
      tester.takeException(),
      isNull,
      reason: 'Bildschirm "$was" ist beim Aufbauen geflogen',
    );
    expect(
      find.byType(ErrorWidget),
      findsNothing,
      reason: 'Bildschirm "$was" zeigt einen Fehlerkasten',
    );
    expect(
      find.byWidgetPredicate((w) => w is Text || w is Icon),
      findsWidgets,
      reason: 'Bildschirm "$was" zeigt weder Text noch Zeichen',
    );
  }

  /// Ein Handy, wie Klaas es in der Hand hält.
  void handy(WidgetTester tester) {
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = const Size(828, 1792);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('Maßnahme erfassen baut auf einem echten Volk auf', (
    tester,
  ) async {
    handy(tester);
    await baueAuf(
      tester,
      HiveActionEditScreen(hiveId: volkId, hiveLabel: volkName),
    );
    stehtDa(tester, 'Maßnahme erfassen');
  });

  testWidgets('Stand baut mit seinen Völkern auf', (tester) async {
    handy(tester);
    await baueAuf(tester, ApiaryScreen(apiaryId: standId));
    stehtDa(tester, 'Stand');
  });

  testWidgets('Design und Vorlagen baut zur Firma auf', (tester) async {
    handy(tester);
    await baueAuf(tester, DesignCustomizerScreen(companyId: firmaId));
    stehtDa(tester, 'Design und Vorlagen');
  });

  testWidgets('Buchungsregeln bauen ohne Vorauswahl auf', (tester) async {
    handy(tester);
    await baueAuf(tester, const BookingRulesScreen());
    stehtDa(tester, 'Buchungsregeln');
  });

  testWidgets('Handlung ausführen baut ohne Vorauswahl auf', (tester) async {
    handy(tester);
    await baueAuf(tester, const RunActionScreen());
    stehtDa(tester, 'Handlung ausführen');
  });

  testWidgets('Neuer Eimer baut auf', (tester) async {
    handy(tester);
    await baueAuf(tester, const HoneyBucketNewScreen());
    stehtDa(tester, 'Neuer Eimer');
  });

  testWidgets('Saison-Aufgabe baut mit ihren Völkern auf', (tester) async {
    handy(tester);
    await baueAuf(tester, SeasonTaskDetailScreen(status: aufgabe));
    stehtDa(tester, 'Saison-Aufgabe');
  });

  testWidgets('Standrundgang baut mit den Völkern des Standes auf', (
    tester,
  ) async {
    handy(tester);
    await baueAuf(
      tester,
      ApiaryWalkScreen(title: standName, hives: standVoelker),
    );
    stehtDa(tester, 'Standrundgang');
  });

  testWidgets('PDF-Vorschau baut zu einer echten Rechnung auf', (tester) async {
    handy(tester);
    await baueAuf(
      tester,
      PdfPreviewScreen(
        invoice: rechnung,
        company: firma,
        customer: kunde,
        items: posten,
        designSettings: design,
      ),
    );
    // Dieser eine Bildschirm wird anders geprüft als die anderen.
    //
    // Die Seitenvorschau rastert das PDF über das Paket `printing`, und
    // das geht nur mit seinem Android-Teil. Im Test gibt es den nicht
    // („MissingPluginException … printingInfo“), also malt die Vorschau
    // an die Stelle der Seiten ihren Kasten „Unable to display the
    // document“. Das ist kein Mangel der App – am Gerät liegt das Plugin
    // vor. Geprüft wird darum, was ohne Plugin stehen muss: die
    // Kopfzeile mit der Belegnummer und die drei Knöpfe darunter.
    expect(
      tester.takeException(),
      isNull,
      reason: 'Die PDF-Vorschau ist beim Aufbauen geflogen',
    );
    expect(find.text('Rechnung ${rechnung.invoiceNumber}'), findsOneWidget);
    for (final knopf in ['Speichern', 'Senden', 'Drucken']) {
      expect(
        find.text(knopf),
        findsOneWidget,
        reason: 'Der Knopf „$knopf“ fehlt unter der Vorschau',
      );
    }
  });

  testWidgets('die Knöpfe unter der Vorschau passen auch bei großer Schrift', (
    tester,
  ) async {
    handy(tester);

    // Die größte Stufe, die Android anbietet. Bei ihr passt kein Knopf
    // mehr neben einen zweiten – sie müssen untereinander rutschen.
    await baueAuf(
      tester,
      PdfPreviewScreen(
        invoice: rechnung,
        company: firma,
        customer: kunde,
        items: posten,
        designSettings: design,
      ),
      schriftstufe: 2.0,
    );

    // Kein Überlauf: Liefe die Leiste über den Rand, stünde hier der
    // RenderFlex-Fehler. Genau so war es bis Build 97, schon bei
    // Normalschrift – 150 Pixel nach rechts hinaus.
    expect(
      tester.takeException(),
      isNull,
      reason: 'Bei großer Schrift läuft die Knopfleiste über den Rand',
    );
    for (final knopf in ['Speichern', 'Senden', 'Drucken']) {
      expect(
        find.text(knopf),
        findsOneWidget,
        reason: 'Bei großer Schrift fehlt der Knopf „$knopf“',
      );
    }
  });
}
