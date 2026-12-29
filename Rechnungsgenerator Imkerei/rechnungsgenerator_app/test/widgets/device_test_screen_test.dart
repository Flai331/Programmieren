// Dieser Test braucht die Testhaken der Datenbank und der Einstellungen.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';

import 'package:beebrain/models/catalog_entry_model.dart';
import 'package:beebrain/models/screen_registry.dart';
import 'package:beebrain/screens/address_book_screen.dart';
import 'package:beebrain/screens/apiaries_screen.dart';
import 'package:beebrain/screens/device_test_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/guided_test_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/photo_storage.dart';
import 'package:beebrain/widgets/photo_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  // Seit Build 136 steht das Ziel am Knopf: „Hin da → Einkäufe“. Auf den
  // ganzen Text zu prüfen hieße, hier jeden Bildschirmnamen zu
  // wiederholen — gesucht wird darum der Anfang.
  final hinDaKnopf = find.textContaining('Hin da →');
  late Database db;
  late Directory ordner;

  // Aus der echten Liste gelesen: Die Zahlen ändern sich mit jedem Build.
  final liste = jsonDecode(File('assets/pruefliste.json').readAsStringSync())
      as Map<String, dynamic>;
  final abschnitte =
      (liste['abschnitte'] as List).cast<Map<String, dynamic>>();
  List<Map<String, dynamic>> zeilen(Map<String, dynamic> a) =>
      (a['zeilen'] as List).cast<Map<String, dynamic>>();
  final alle = [for (final a in abschnitte) ...zeilen(a)];
  final sterne = alle.where((z) => z['stern'] == true).length;
  final erster = abschnitte.first;
  final titel = erster['titel'] as String;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    einstellungen.resetForTests();
    await einstellungen.load();
    ordner = await Directory.systemTemp.createTemp('geraetetest');
    PhotoStorage.baseForTests = ordner;
  });

  tearDown(() async {
    PhotoStorage.baseForTests = null;
    einstellungen.databaseOverride = null;
    datenbank.databaseForTests = null;
    await db.close();
    await ordner.delete(recursive: true);
  });

  /// Der Datenbank Zeit in der echten Uhr geben.
  Future<void> ruhe(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 11));
    }
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() =>
        tester.pumpWidget(const MaterialApp(home: DeviceTestScreen())));
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      if (find.byType(SwitchListTile).evaluate().isNotEmpty) return;
    }
    fail('Die Prüfliste ist nicht erschienen');
  }

  /// Wie [oeffne], aber mit einer Seite darunter: Der geführte
  /// Durchgang schließt die Liste hinter sich, und ohne etwas darunter
  /// stünde der Test vor einem leeren Baum.
  Future<void> oeffneGestapelt(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => tester.pumpWidget(MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const DeviceTestScreen())),
                child: const Text('Zur Liste'),
              ),
            ),
          ),
        )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zur Liste'));
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      if (find.byType(SwitchListTile).evaluate().isNotEmpty) {
        // Die Seite schiebt sich noch herein: Auf eine Seite in
        // Bewegung zu tippen geht lautlos daneben.
        await tester.pumpAndSettle();
        return;
      }
    }
    fail('Die Prüfliste ist nicht erschienen');
  }

  Future<void> aufklappen(WidgetTester tester, [String? welcher]) async {
    await tester.tap(find.text(welcher ?? titel));
    await tester.pumpAndSettle();
  }

  Future<List<Map<String, Object?>>> reihen(WidgetTester tester) async =>
      (await tester.runAsync(() => db.query('device_test_marks')))!;

  testWidgets('Der Stand steht da und zählt mit', (tester) async {
    await oeffne(tester);
    expect(find.text('Gerätetest'), findsOneWidget);
    expect(
        find.textContaining(
            '0 von ${alle.length} abgehakt, davon 0 von $sterne mit Stern'),
        findsOneWidget);
    expect(find.text('0/${zeilen(erster).length}'), findsOneWidget);
  });

  testWidgets('Ein Haken landet in der Datenbank', (tester) async {
    await oeffne(tester);
    await aufklappen(tester);
    await tester.tap(find.byType(Checkbox).first);
    await ruhe(tester);

    final reihe = (await reihen(tester)).single;
    expect(reihe['line'], zeilen(erster).first['nr']);
    expect(reihe['checked'], 1);
    expect(find.text('1/${zeilen(erster).length}'), findsOneWidget);
    expect(find.textContaining('1 von ${alle.length}'), findsOneWidget);
  });

  testWidgets('Eine Notiz wird beim Verlassen gespeichert', (tester) async {
    await oeffne(tester);
    await aufklappen(tester);
    await tester.enterText(find.byType(TextField).first, 'klemmt');
    await ruhe(tester);
    expect(await reihen(tester), isEmpty);

    FocusManager.instance.primaryFocus!.unfocus();
    await ruhe(tester);
    expect((await reihen(tester)).single['note'], 'klemmt');
  });

  testWidgets('Eine Notiz übersteht das Weglegen der App', (tester) async {
    await oeffne(tester);
    await aufklappen(tester);
    await tester.enterText(find.byType(TextField).first, 'halb');
    tester.binding
        .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await ruhe(tester);

    expect((await reihen(tester)).single['note'], 'halb');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('Eine Notiz übersteht Zuklappen und Schließen',
      (tester) async {
    await oeffne(tester);
    await aufklappen(tester);
    await tester.enterText(find.byType(TextField).first, 'zu');
    await aufklappen(tester);
    await ruhe(tester);
    expect((await reihen(tester)).single['note'], 'zu');

    await aufklappen(tester);
    expect(find.text('zu'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'weg');
    await tester.pumpWidget(const SizedBox());
    await ruhe(tester);
    expect((await reihen(tester)).single['note'], 'weg');
  });

  testWidgets('Der Umschalter blendet Zeilen ohne Stern aus', (tester) async {
    // Ein Abschnitt, in dem beides vorkommt und eine Zeile ohne Stern
    // gleich oben steht.
    final a = abschnitte.firstWhere((a) =>
        zeilen(a).first['stern'] != true &&
        zeilen(a).any((z) => z['stern'] == true));
    final ohne = zeilen(a).first['nr'] as String;
    final mit = zeilen(a).where((z) => z['stern'] == true).toList();

    await oeffne(tester);
    await tester.scrollUntilVisible(find.text(a['titel'] as String), 100,
        scrollable: find.byType(Scrollable).first);
    await aufklappen(tester, a['titel'] as String);
    final ohneZeile = find.byKey(ValueKey('zeile-$ohne'));
    await tester.scrollUntilVisible(ohneZeile, 100,
        scrollable: find.byType(Scrollable).first);
    expect(ohneZeile, findsOneWidget);

    await tester.scrollUntilVisible(find.byType(SwitchListTile), -200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byType(SwitchListTile));
    await ruhe(tester);
    await tester.scrollUntilVisible(
        find.byKey(ValueKey('zeile-${mit.first['nr']}')), 100,
        scrollable: find.byType(Scrollable).first);

    expect(ohneZeile, findsNothing);
    expect(find.text('0/${mit.length}'), findsOneWidget);
    expect(einstellungen.text(AppTexts.deviceTestStarsOnly, '0'), '1');

    // Beim nächsten Öffnen steht er noch so da.
    await tester.pumpWidget(const SizedBox());
    await oeffne(tester);
    expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue);
  });

  testWidgets('Bild dazu: aus der Galerie, Vorschau, groß ansehen',
      (tester) async {
    const bilder = MethodChannel('plugins.flutter.io/image_picker');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final quelle = File('${ordner.path}/quelle.jpg')
      ..writeAsBytesSync([1, 2, 3]);
    bote.setMockMethodCallHandler(bilder, (_) async => quelle.path);
    addTearDown(() => bote.setMockMethodCallHandler(bilder, null));

    await oeffne(tester);
    await aufklappen(tester);
    await tester.tap(find.text('Bild dazu').first);
    await tester.pumpAndSettle();
    expect(find.text('Foto aufnehmen'), findsOneWidget);
    await tester.tap(find.text('Aus Galerie wählen'));
    // Kopieren, speichern, Pfad auflösen: mehrere Gänge zur Platte.
    for (var i = 0; i < 10 && find.byType(Image).evaluate().isEmpty; i++) {
      await ruhe(tester);
    }

    final reihe = (await reihen(tester)).single;
    final namen = jsonDecode(reihe['photos'] as String) as List;
    expect(
        File('${ordner.path}/${PhotoStorage.deviceTestFolder}/'
                '${namen.single}')
            .existsSync(),
        isTrue,
        reason: 'Prüfbilder gehören in den eigenen Ordner — im '
            'Standardordner räumt das Zurücksetzen der Test-App auf');
    expect(Directory('${ordner.path}/hive_photos').existsSync(), isFalse,
        reason: 'Im Ordner der Maßnahmenfotos darf kein Prüfbild '
            'landen: Klaas prüft das Zurücksetzen selbst, und das '
            'leert genau diesen Ordner');

    await tester.ensureVisible(find.byType(Image).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(find.byType(PhotoViewer), findsOneWidget);
  });

  testWidgets('Ergebnis ausgeben teilt den Text als Datei', (tester) async {
    const pfade = MethodChannel('plugins.flutter.io/path_provider');
    const teilen = MethodChannel('dev.fluttercommunity.plus/share');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodCall? geteilt;
    bote.setMockMethodCallHandler(pfade, (_) async => ordner.path);
    bote.setMockMethodCallHandler(teilen, (ruf) async {
      geteilt = ruf;
      return 'ok';
    });
    addTearDown(() {
      bote.setMockMethodCallHandler(pfade, null);
      bote.setMockMethodCallHandler(teilen, null);
    });

    await oeffne(tester);
    await aufklappen(tester);
    // Noch nicht gespeichert – muss trotzdem im Ergebnis stehen.
    await tester.enterText(find.byType(TextField).first, 'gerade getippt');
    await tester.tap(find.text('Ergebnis ausgeben'));
    for (var i = 0; i < 10 && geteilt == null; i++) {
      await ruhe(tester);
    }

    expect(geteilt, isNotNull);
    final datei =
        ((geteilt!.arguments as Map)['paths'] as List).single as String;
    expect(File(datei).readAsStringSync(), contains('gerade getippt'));
  });

  testWidgets('Ohne Bildschirm kein „Hin da“', (tester) async {
    // Die echte Liste hat überall einen Bildschirm; darum hier eine eigene.
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final kurz = utf8.encode(jsonEncode({
      'build': 1,
      'abschnitte': [
        for (final (name, ziel) in [('Ohne', ''), ('Fremd', 'gibtsnicht')])
          {
            'titel': name,
            'bildschirm': ziel,
            'zeilen': [
              {'nr': name, 'stern': false, 'tun': 'a', 'soll': 'b'},
            ],
          },
      ],
    }));
    bote.setMockMessageHandler('flutter/assets',
        (_) async => ByteData.sublistView(kurz));
    addTearDown(() => bote.setMockMessageHandler('flutter/assets', null));

    await oeffne(tester);
    await aufklappen(tester, 'Ohne');
    await aufklappen(tester, 'Fremd');

    expect(find.text('Bild dazu'), findsNWidgets(2));
    expect(hinDaKnopf, findsNothing);
  });

  testWidgets('Hin da führt auf den Bildschirm des Abschnitts',
      (tester) async {
    expect(erster['bildschirm'], 'mehr');
    final a = abschnitte.firstWhere((a) => a['bildschirm'] == 'staende');

    await oeffne(tester);
    await tester.scrollUntilVisible(find.text(a['titel'] as String), 100,
        scrollable: find.byType(Scrollable).first);
    await aufklappen(tester, a['titel'] as String);
    final knopf = hinDaKnopf.first;
    await tester.scrollUntilVisible(knopf, 100,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(knopf);
    await tester.pumpAndSettle();
    await tester.tap(knopf);
    await ruhe(tester);

    expect(find.byType(DeviceTestScreen), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });

  // Eine eigene Liste unterschieben: ein Abschnitt mit dem Ziel
  // `abschnitt`, darin eine Zeile mit dem Ziel `zeile` (leer heißt: kein
  // eigenes).
  void eigeneListe({required String abschnitt, required String zeile}) {
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final kurz = utf8.encode(jsonEncode({
      'build': 1,
      'abschnitte': [
        {
          'titel': 'Probe',
          'bildschirm': abschnitt,
          'zeilen': [
            {
              'nr': '1',
              'stern': false,
              'tun': 'a',
              'soll': 'b',
              if (zeile.isNotEmpty) 'bildschirm': zeile,
            },
          ],
        },
      ],
    }));
    bote.setMockMessageHandler('flutter/assets',
        (_) async => ByteData.sublistView(kurz));
    addTearDown(() => bote.setMockMessageHandler('flutter/assets', null));
  }

  Future<void> hinDa(WidgetTester tester) async {
    await oeffne(tester);
    await aufklappen(tester, 'Probe');
    final knopf = hinDaKnopf.first;
    await tester.ensureVisible(knopf);
    await tester.pumpAndSettle();
    await tester.tap(knopf);
    await ruhe(tester);
  }

  testWidgets('das Ziel der Zeile gilt vor dem des Abschnitts',
      (tester) async {
    // Genau dafür ist Build 134 da: Der Abschnitt führt zu den
    // Bienenständen, diese eine Zeile aber zum Adressbuch.
    eigeneListe(abschnitt: 'staende', zeile: 'kunden');

    await hinDa(tester);

    expect(find.byType(AddressBookScreen), findsOneWidget);
    expect(find.byType(ApiariesScreen), findsNothing);
  });

  testWidgets('ein Ziel, das die App nicht bauen kann, fällt zurück',
      (tester) async {
    // Sonst wäre ein Tippfehler in docs/pruefliste-ziele.mjs ein Knopf,
    // der nichts tut.
    eigeneListe(abschnitt: 'staende', zeile: 'gibtsnicht');

    await hinDa(tester);

    expect(find.byType(ApiariesScreen), findsOneWidget);
  });

  testWidgets('am Knopf steht, wohin er springt', (tester) async {
    // Build 136: Wer die ganze Liste durchgeht, soll nicht erst tippen
    // müssen, um zu sehen, wo er landet.
    eigeneListe(abschnitt: 'staende', zeile: 'kunden');

    await oeffne(tester);
    await aufklappen(tester, 'Probe');

    expect(find.text('Hin da → Kunden'), findsOneWidget,
        reason: 'Das Ziel der Zeile, nicht das des Abschnitts — und '
            'unter seinem Namen, nicht unter seinem Schlüssel');
    expect(find.textContaining('kunden'), findsNothing,
        reason: 'Der Schlüssel selbst gehört nicht auf den Knopf');
  });

  testWidgets('ein umbenannter Bildschirm steht mit seinem Namen da',
      (tester) async {
    // Wer in „Wo was steht“ umbenennt, liest seinen eigenen Namen.
    // Die Regel dafür steht in ScreenPlaces.labelOf — der Knopf fragt
    // sie, statt sie noch einmal hinzuschreiben.
    ScreenPlaces.apply(const [], [
      CatalogEntry(
        catalog: Catalogs.screen,
        key: 'kunden',
        label: 'Meine Leute',
        sortOrder: 0,
      ),
    ]);
    addTearDown(ScreenPlaces.useDefaults);
    eigeneListe(abschnitt: 'staende', zeile: 'kunden');

    await oeffne(tester);
    await aufklappen(tester, 'Probe');

    expect(find.text('Hin da → Meine Leute'), findsOneWidget);
  });

  // Das Ziel am Gerät setzen: Knopf „Ziel ändern“, dann den Eintrag
  // [name] im Blatt antippen.
  Future<void> zielSetzen(WidgetTester tester, String name) async {
    await tester.tap(find.text('Ziel ändern').first);
    await tester.pumpAndSettle();
    // In der Liste selbst scrollen, nicht irgendwo im Baum: Sie baut nur
    // Sichtbares, und was nicht gebaut ist, findet kein Finder.
    final eintrag = find.text(name);
    await tester.scrollUntilVisible(eintrag, 100,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey('zielliste')),
            matching: find.byType(Scrollable)));
    // Erst zur Ruhe kommen lassen: Auf eine noch rollende Liste zu
    // tippen geht daneben, ohne dass der Test es merkt.
    await tester.pumpAndSettle();
    await tester.ensureVisible(eintrag);
    await tester.pumpAndSettle();
    await tester.tap(eintrag);
    await tester.pumpAndSettle();
    // Gespeichert wird nebenher; ohne das bliebe ein Timer offen.
    await ruhe(tester);
  }

  testWidgets('selbst gesetzt schlägt das Ziel der Zeile',
      (tester) async {
    // Build 137: Wer am Gerät merkt, dass eine Zeile woanders geprüft
    // wird, hat recht — er steht davor.
    eigeneListe(abschnitt: 'staende', zeile: 'kunden');

    await oeffne(tester);
    await aufklappen(tester, 'Probe');
    expect(find.text('Hin da → Kunden'), findsOneWidget);

    await zielSetzen(tester, 'Bienenstände pflegen');

    expect(find.text('Hin da → Bienenstände pflegen'), findsOneWidget,
        reason: 'Das selbst gesetzte Ziel gilt vor dem der Zeile');
    expect(find.text('Hin da → Kunden'), findsNothing);
  });

  testWidgets('„Wie in der Prüfliste“ nimmt es zurück', (tester) async {
    // Ohne diesen Weg wäre eine falsch gesetzte Zuordnung nicht mehr
    // loszuwerden.
    eigeneListe(abschnitt: 'staende', zeile: 'kunden');

    await oeffne(tester);
    await aufklappen(tester, 'Probe');
    await zielSetzen(tester, 'Bienenstände pflegen');
    expect(find.text('Hin da → Bienenstände pflegen'), findsOneWidget);

    await tester.tap(find.text('Ziel ändern').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wie in der Prüfliste'));
    await tester.pumpAndSettle();
    await ruhe(tester);

    expect(find.text('Hin da → Kunden'), findsOneWidget,
        reason: 'Zurück auf das, was im Ausdruck steht');
    // Am Knopf allein wäre das nicht zu sehen: Hier ist das Ziel der
    // Zeile zufällig dasselbe. Entscheidend ist, dass nichts mehr
    // gespeichert steht — sonst bliebe die Zuordnung hängen, sobald die
    // Prüfliste ihr Ziel ändert.
    final gesetzt = (await reihen(tester))
        .where((r) => (r['screen'] as String?)?.isNotEmpty ?? false);
    expect(gesetzt, isEmpty,
        reason: 'Die eigene Zuordnung ist wieder weg');
  });

  testWidgets('das gesetzte Ziel überlebt das Schließen', (tester) async {
    // Es liegt in derselben Tabelle wie die Haken, also muss es auch
    // genauso wiederkommen.
    eigeneListe(abschnitt: 'staende', zeile: 'kunden');

    await oeffne(tester);
    await aufklappen(tester, 'Probe');
    await zielSetzen(tester, 'Bienenstände pflegen');

    // Den Baum wegwerfen, sonst läuft initState nicht noch einmal und
    // der Test prüfte nur, was ohnehin im Speicher steht.
    await tester.pumpWidget(const SizedBox());
    await oeffne(tester);
    await aufklappen(tester, 'Probe');

    expect(find.text('Hin da → Bienenstände pflegen'), findsOneWidget,
        reason: 'Beim nächsten Öffnen steht es noch da');
  });

  testWidgets('auch eine Zeile ganz ohne Ziel lässt sich zuordnen',
      (tester) async {
    // Dort gibt es kein „Hin da“, an dem man ansetzen könnte — der
    // Knopf „Ziel ändern“ muss darum immer dastehen.
    eigeneListe(abschnitt: 'gibtsnicht', zeile: '');

    await oeffne(tester);
    await aufklappen(tester, 'Probe');
    expect(hinDaKnopf, findsNothing,
        reason: 'Ohne Ziel kein Sprungknopf');
    expect(find.text('Ziel ändern'), findsOneWidget);

    await zielSetzen(tester, 'Kunden');

    expect(find.text('Hin da → Kunden'), findsOneWidget,
        reason: 'Jetzt gibt es eines, also auch den Knopf');
  });

  testWidgets('Ein Bild lässt sich wieder wegnehmen', (tester) async {
    const bilder = MethodChannel('plugins.flutter.io/image_picker');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final quelle = File('${ordner.path}/quelle.jpg')
      ..writeAsBytesSync([1, 2, 3]);
    bote.setMockMethodCallHandler(bilder, (_) async => quelle.path);
    addTearDown(() => bote.setMockMethodCallHandler(bilder, null));

    await oeffne(tester);
    await aufklappen(tester);
    await tester.tap(find.text('Bild dazu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aus Galerie wählen'));
    for (var i = 0; i < 10 && find.byType(Image).evaluate().isEmpty; i++) {
      await ruhe(tester);
    }
    final name = (jsonDecode((await reihen(tester)).single['photos'] as String)
        as List).single as String;
    final datei =
        File('${ordner.path}/${PhotoStorage.deviceTestFolder}/$name');
    expect(datei.existsSync(), isTrue);

    // Das Kreuz liegt ganz innen auf der Kachel — ein Kind, das
    // übersteht, würde dort gar keine Berührung annehmen.
    final kreuz = find.byIcon(Icons.close);
    expect(kreuz, findsOneWidget,
        reason: 'Ohne sichtbares Kreuz wäre ein versehentliches Foto '
            'eine Sackgasse');
    await tester.ensureVisible(kreuz);
    await tester.pumpAndSettle();
    await tester.tap(kreuz);
    await tester.pumpAndSettle();
    expect(find.text('Bild wegnehmen?'), findsOneWidget,
        reason: 'Ein Fehlgriff auf dem Handy darf nicht sofort löschen');

    // Erst behalten: Es muss noch da sein.
    await tester.tap(find.text('Behalten'));
    await tester.pumpAndSettle();
    expect(datei.existsSync(), isTrue);
    expect(find.byIcon(Icons.close), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wegnehmen'));
    for (var i = 0; i < 10 && datei.existsSync(); i++) {
      await ruhe(tester);
    }
    expect(datei.existsSync(), isFalse,
        reason: 'Weggenommen heißt auch von der Platte weg');
    final nachher = (await reihen(tester)).single['photos'];
    expect(nachher == null || nachher == '[]', isTrue,
        reason: 'An der Zeile darf kein Name eines gelöschten Bildes '
            'zurückbleiben, sonst zeigt die Vorschau ins Leere');
  });

  testWidgets('Abschnitte ganz ohne Stern verschwinden samt Überschrift',
      (tester) async {
    // Fünf der sechzehn Abschnitte haben keine einzige Sternzeile. Bliebe
    // ihre Überschrift stehen, täte sich darunter beim Antippen nichts
    // auf — eine Zeile, die nichts tut.
    final leer = [
      for (final a in abschnitte)
        if (!zeilen(a).any((z) => z['stern'] == true)) a['titel'] as String,
    ];
    expect(leer, isNotEmpty,
        reason: 'Ohne sternfreien Abschnitt prüft dieser Test nichts — '
            'dann ist die Regel im Bildschirm toter Code und gehört raus');

    // Hoch genug, dass alle zugeklappten Überschriften auf einmal gebaut
    // werden: Sonst hiesse „nicht gefunden“ nur „nicht im Bild“.
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() =>
        tester.pumpWidget(const MaterialApp(home: DeviceTestScreen())));
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      if (find.byType(SwitchListTile).evaluate().isNotEmpty) break;
    }
    // Die Überschriften tragen ihren Titel als Kennung. Nach ListTile
    // lässt sich nicht zählen: Das SwitchListTile baut selbst eines.
    for (final a in abschnitte) {
      expect(find.byKey(ValueKey(a['titel'] as String)), findsOneWidget,
          reason: 'Vorher muss „${a['titel']}“ dastehen');
    }

    await tester.tap(find.byType(SwitchListTile));
    await ruhe(tester);

    for (final a in abschnitte) {
      final titel = a['titel'] as String;
      final da = find.byKey(ValueKey(titel));
      if (leer.contains(titel)) {
        expect(da, findsNothing,
            reason: 'Bei „Nur die Sternzeilen“ darf „$titel“ '
                'nicht mehr dastehen: Darunter gäbe es nichts '
                'aufzuklappen');
      } else {
        expect(da, findsOneWidget,
            reason: 'Genau die sternfreien Abschnitte fallen weg — '
                '„$titel“ hat Sternzeilen und muss bleiben');
      }
    }
  });

  group('Geführt durchgehen (Build 139)', () {
    final gefuehrt = GuidedTestService.instance;

    // Der Bildschirm greift auf den einen Durchgang der App zu. Bleibt
    // der nach einem Test an, liefe der nächste in einen Rest.
    tearDown(gefuehrt.beenden);

    Future<void> starten(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Geführt durchgehen'));
      await tester.pumpAndSettle();
    }

    testWidgets('Der Knopf steht oben', (tester) async {
      await oeffne(tester);
      expect(find.byTooltip('Geführt durchgehen'), findsOneWidget,
          reason: 'Ohne Knopf käme er nie in den Durchgang');
    });

    testWidgets('Er führt durch alle Zeilen, in der Reihenfolge der '
        'Liste', (tester) async {
      await oeffneGestapelt(tester);
      await starten(tester);
      expect(gefuehrt.laeuft, isTrue,
          reason: 'Der Knopf wirft den Durchgang an');
      expect(gefuehrt.anzahl, alle.length,
          reason: 'Ohne Filter geht er durch jede Zeile der Liste');
      expect(gefuehrt.schritt!.line.number, zeilen(erster).first['nr'],
          reason: 'Und fängt vorn an: Das Bienenjahr ist die '
              'Reihenfolge, nicht der Bildschirm');
    });

    testWidgets('Mit dem Filter führt er nur durch die Sternzeilen',
        (tester) async {
      await oeffneGestapelt(tester);
      await tester.tap(find.byType(SwitchListTile));
      await ruhe(tester);
      await starten(tester);
      expect(gefuehrt.anzahl, sterne,
          reason: 'Steht der Schalter auf „nur die Sternzeilen", führt '
              'er auch nur durch die — sonst wäre der Schalter im '
              'Durchgang wirkungslos');
    });

    testWidgets('Er steigt bei der ersten Zeile ohne Haken ein',
        (tester) async {
      final zweite = zeilen(erster)[1]['nr'] as String;
      await tester.runAsync(() => db.insert('device_test_marks', {
            'line': zeilen(erster).first['nr'],
            'checked': 1,
          }));
      await oeffneGestapelt(tester);
      await starten(tester);
      expect(gefuehrt.schritt!.line.number, zweite,
          reason: 'Was schon abgehakt ist, braucht er nicht noch '
              'einmal vorgelegt zu bekommen');
    });

    testWidgets('Ein gemerkter Stand schlägt den Haken', (tester) async {
      final dritte = zeilen(erster)[2]['nr'] as String;
      await tester.runAsync(() async {
        await einstellungen.setText(AppTexts.guidedTestAt, dritte);
      });
      await oeffneGestapelt(tester);
      await starten(tester);
      expect(gefuehrt.schritt!.line.number, dritte,
          reason: 'Wer mitten im Durchgang aufgehört hat, steht beim '
              'nächsten Mal wieder da — das ist der Sinn des Merkens');
    });

    testWidgets('Die Liste geht zu, wenn der Durchgang anläuft',
        (tester) async {
      await oeffneGestapelt(tester);
      await starten(tester);
      expect(find.byType(DeviceTestScreen), findsNothing,
          reason: 'Das Band stünde sonst unter der Liste statt unter '
              'dem Bildschirm, um den es geht');
    });
  });
}
