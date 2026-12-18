import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/widgets/apiary_picker.dart';
import 'package:beebrain/widgets/name_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Volk-Editor und das Kürzel des Aufstellungsorts.
///
/// Das Kürzel gehört dem Aufstellungsort: Wer es am Volk eintippt, ändert es
/// für alle Völker dort. Die Nummer dagegen zählt je Stand – Standort und
/// Aufstellungsort zusammen –, damit ein neues Volk an seinem Stand die
/// nächste freie Nummer bekommt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Das Kürzel wandert über PlaceShorts in den Namen. Ohne Zurücksetzen
  // stünde „WS" in den Tests danach, die kein Kürzel eintragen.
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

  Future<void> volk(int nummer, {required String ort, required String platz}) =>
      datenbank.insertHive(
        HiveModel(
          id: 'v$nummer',
          number: nummer,
          qrId: 'hive-v$nummer',
          location: ort,
          position: platz,
          createdAt: jetzt,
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

  Future<void> wartenAuf(WidgetTester tester, Finder finder, {String? warum}) =>
      wartenBis(
        tester,
        () => finder.evaluate().isNotEmpty,
        warum: warum ?? finder.toString(),
      );

  // Die Ortswechsel holen Kürzel und Nummer aus der Datenbank nach. Wer
  // vorher tippt, dem überschreibt die späte Antwort das Getippte.
  Future<void> ruhig(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  Future<void> oeffne(WidgetTester tester, {String? hiveId}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 4200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: HiveEditScreen(hiveId: hiveId)));
    await tester.pump();
    await wartenAuf(tester, find.text('Stammdaten'), warum: 'die Stockkarte');
  }

  String nummer(WidgetTester tester) => tester
      .widget<TextField>(find.widgetWithText(TextField, 'Nr.'))
      .controller!
      .text;

  /// Einen Namen im Feld [feld] wählen: bekannt steht er als Zeile in der
  /// Auswahl, neu als „übernehmen" darunter.
  ///
  /// Der **Standort** hat seit Build 82 seine eigene Auswahl: Die Stände
  /// stehen in der Tabelle `apiaries` und nicht mehr in der Namensliste.
  /// Darum ein anderes Widget und ein anderer Satz zum Neuanlegen.
  Future<void> waehle(WidgetTester tester, String feld, String name) async {
    final stand = feld == 'Standort';
    await tester.tap(stand
        ? find.widgetWithText(ApiaryPickerField, feld)
        : find.widgetWithText(NamePickerField, feld));
    // Das Suchfeld über den Dialog suchen, nicht über sein Etikett: Beide
    // Auswahlen haben genau eines, und das Etikett wandert beim Tippen.
    final suchfeld = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await wartenAuf(tester, suchfeld, warum: 'die Auswahl für $feld');
    await tester.enterText(suchfeld.first, name);
    await tester.pump();
    // Die Vorschläge kommen aus der Datenbank: erst wenn sie da sind, ist
    // klar, ob der Name schon bekannt ist.
    await wartenBis(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      warum: 'die Vorschläge für $feld',
    );
    final neu =
        find.text(stand ? 'Stand „$name" anlegen' : '„$name" übernehmen');
    if (neu.evaluate().isNotEmpty) {
      await tester.tap(neu);
    } else {
      await tester.tap(find.widgetWithText(ListTile, name));
    }
    await tester.pump();
    // Die Stände-Auswahl legt den Stand wirklich an, bevor sie zugeht. Wer
    // hier nicht wartet, tippt in den noch offenen Dialog hinein.
    await wartenBis(
      tester,
      () => find.byType(AlertDialog).evaluate().isEmpty,
      warum: 'die Auswahl für $feld geht zu',
    );
  }

  testWidgets('ein neues Volk bekommt an seinem Stand die 1', (tester) async {
    final db = (await tester.runAsync(leer))!;
    await oeffne(tester);

    await waehle(tester, 'Standort', 'Zuhause');
    await waehle(tester, 'Aufstellungsort', 'Wirtschaftsstand');
    await ruhig(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Kürzel'), 'WS');
    await tester.pump();

    expect(
      find.textContaining('Heißt „1 WS Zuhause"'),
      findsOneWidget,
      reason: 'die Vorschau zeigt den Namen, bevor gespeichert ist',
    );

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(
      tester,
      find.textContaining('gespeichert'),
      warum: 'die Rückmeldung',
    );

    final voelker = await tester.runAsync(() => datenbank.getAllHives());
    expect(voelker, hasLength(1));
    final volk = voelker!.single;
    expect(volk.number, 1);
    expect(volk.location, 'Zuhause');
    expect(volk.position, 'Wirtschaftsstand');

    final zeilen = await tester.runAsync(() => db.query('place_shorts'));
    expect(zeilen, hasLength(1));
    expect(zeilen!.single['name'], 'Wirtschaftsstand');
    expect(
      zeilen.single['short'],
      'WS',
      reason: 'das Kürzel hängt am Aufstellungsort',
    );
  });

  testWidgets('die Nummer zählt je Stand', (tester) async {
    await tester.runAsync(leer);
    await tester.runAsync(
      () => volk(1, ort: 'Zuhause', platz: 'Wirtschaftsstand'),
    );
    await oeffne(tester);

    await waehle(tester, 'Standort', 'Zuhause');
    await waehle(tester, 'Aufstellungsort', 'Wirtschaftsstand');
    await wartenBis(
      tester,
      () => nummer(tester) == '2',
      warum: 'die Nummer 2 am Stand',
    );

    await waehle(tester, 'Aufstellungsort', 'Ablegerstand');
    await wartenBis(
      tester,
      () => nummer(tester) == '1',
      warum: 'die Nummer 1 am neuen Stand',
    );
  });

  testWidgets('eine getippte Nummer bleibt stehen', (tester) async {
    await tester.runAsync(leer);
    await oeffne(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Nr.'), '42');
    await tester.pump();
    await waehle(tester, 'Standort', 'Zuhause');
    await ruhig(tester);

    expect(
      nummer(tester),
      '42',
      reason: 'die App überschreibt keine Zahl, die jemand getippt hat',
    );
  });
}
