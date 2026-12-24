import 'dart:io';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/files_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/file_picking.dart';
import 'package:beebrain/services/file_service.dart';
import 'package:beebrain/utils/file_storage.dart';
import 'package:beebrain/widgets/photo_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Ablage auf dem Bildschirm.
///
/// Den Dateiwähler von Android gibt es hier nicht, also antwortet an
/// seiner Stelle ein gefälschter Kanal mit Dateien, die wirklich im
/// Temp-Ordner liegen — kopiert wird dann auch wirklich.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final ablage = FileService(datenbank);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory tempOrdner;

  setUp(() async {
    tempOrdner = await Directory.systemTemp.createTemp('beebrain_ablage');
    FileStorage.baseForTests = tempOrdner;
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(FilePicking.channel, null);
    FileStorage.baseForTests = null;
    if (await tempOrdner.exists()) {
      await tempOrdner.delete(recursive: true);
    }
  });

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 21));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
  }

  /// Der Wähler liefert diese Dateien — sie liegen wirklich im Temp-Ordner.
  ///
  /// Geschrieben wird in [WidgetTester.runAsync]: Echte Datei-Arbeit kommt
  /// in der gestellten Zeit eines Widget-Tests nie zum Ende, und der Test
  /// hängt ohne Fehlermeldung.
  Future<void> waehlerLiefert(WidgetTester tester, List<String> namen) async {
    final eintraege = await tester.runAsync(() async {
      final liste = <Map<String, Object?>>[];
      for (final name in namen) {
        final datei = File(p.join(tempOrdner.path, 'auswahl_$name'));
        await datei.writeAsString('Inhalt von $name');
        liste.add({
          'path': datei.path,
          'name': name,
          'mime': 'application/octet-stream',
          'size': await datei.length(),
        });
      }
      return liste;
    });
    messenger.setMockMethodCallHandler(
        FilePicking.channel, (_) async => eintraege);
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> warten(WidgetTester tester, [int runden = 30]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 3000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: FilesScreen()));
    await warten(tester, 20);
  }

  Future<List<String>> aufDerPlatte() async {
    final dir = Directory(p.join(tempOrdner.path, FileStorage.folder));
    if (!await dir.exists()) return [];
    return [for (final e in dir.listSync()) p.basename(e.path)];
  }

  testWidgets('„+ Datei“ legt die Zeile in der gewählten Mappe an',
      (tester) async {
    await tester.runAsync(seede);
    await waehlerLiefert(tester, ['Preisliste.pdf']);
    await oeffne(tester);

    expect(find.text('Noch nichts hinterlegt.'), findsOneWidget);
    // Der Satz über die Haltbarkeit der Kopien muss sagen, was wirklich
    // passiert. Bis Build 51 stand hier „eine Neuinstallation nimmt sie
    // mit" — das liest sich wie „behält sie", gemeint war das Gegenteil.
    expect(find.textContaining('sind die Kopien weg'), findsOneWidget,
        reason: 'die Kopien liegen in der App und sind nirgends gesichert');
    expect(find.textContaining('nimmt sie mit'), findsNothing,
        reason: 'ein Satz, der beides heißen kann, ist keine Auskunft');

    await tester.tap(find.text('Erste Datei hinterlegen'));
    await wartenAuf(tester, find.text('In welche Mappe?'),
        warum: 'das Blatt mit den Mappen');
    expect(find.text('Preisliste.pdf'), findsOneWidget,
        reason: 'es steht dran, worum es geht');

    await tester.tap(find.text('Bescheinigungen'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Hinterlegen'));
    // Nicht auf ein Wort warten, das im leeren Bildschirm schon steht
    // („Noch nichts hinterlegt."), sondern auf die Karte: Kopieren ist
    // echte Datei-Arbeit und braucht ein paar Runden.
    await wartenAuf(tester, find.widgetWithText(Card, 'Preisliste.pdf'),
        warum: 'die Karte der hinterlegten Datei');

    final dateien = await tester.runAsync(ablage.loadAll);
    expect(dateien!.single.name, 'Preisliste.pdf');
    expect(dateien.single.folder, 'Bescheinigungen');
    expect(await tester.runAsync(aufDerPlatte), hasLength(1),
        reason: 'die Kopie liegt wirklich da');
  });

  testWidgets('eine neue Mappe braucht keine neue Fassung der App',
      (tester) async {
    await tester.runAsync(seede);
    await waehlerLiefert(tester, ['Preise.pdf']);
    await oeffne(tester);

    await tester.tap(find.text('Erste Datei hinterlegen'));
    await wartenAuf(tester, find.text('Andere Mappe …'), warum: 'das Blatt');
    await tester.tap(find.text('Andere Mappe …'));
    await wartenAuf(
        tester, find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        warum: 'die Auswahl');
    await tester.enterText(
        find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        'Preislisten');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('„Preislisten“ übernehmen'));
    await wartenAuf(tester, find.text('Hinterlegen'),
        warum: 'das Blatt nach der Auswahl');
    await tester.tap(find.text('Hinterlegen'));
    await wartenAuf(tester, find.widgetWithText(Card, 'Preise.pdf'),
        warum: 'die Karte');

    final dateien = await tester.runAsync(ablage.loadAll);
    expect(dateien!.single.folder, 'Preislisten');
  });

  testWidgets('mehrere Dateien auf einmal, eine Mappe für alle',
      (tester) async {
    await tester.runAsync(seede);
    await waehlerLiefert(tester, ['a.pdf', 'b.jpg', 'c.docx']);
    await oeffne(tester);

    await tester.tap(find.text('Erste Datei hinterlegen'));
    await wartenAuf(tester, find.text('3 Dateien'), warum: 'das Blatt');
    await tester.tap(find.text('Hinterlegen'));
    await wartenAuf(tester, find.widgetWithText(Card, 'c.docx'),
        warum: 'die dritte Karte');

    final dateien = await tester.runAsync(ablage.loadAll);
    expect(dateien, hasLength(3));
    expect({for (final d in dateien!) d.folder}, {'Druckvorlagen'},
        reason: 'einmal gefragt, für alle drei');
    expect(await tester.runAsync(aufDerPlatte), hasLength(3));
  });

  testWidgets('abgebrochen heißt: nichts hinterlegt, keine Meldung',
      (tester) async {
    await tester.runAsync(seede);
    // Eine leere Liste ist das Abbrechen – und kein Fehler.
    messenger.setMockMethodCallHandler(
        FilePicking.channel, (_) async => <Object?>[]);
    await oeffne(tester);

    await tester.tap(find.text('Erste Datei hinterlegen'));
    await warten(tester);

    expect(find.text('In welche Mappe?'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(await tester.runAsync(ablage.loadAll), isEmpty);
  });

  testWidgets('ohne Dateiwähler steht da, was fehlt', (tester) async {
    await tester.runAsync(seede);
    messenger.setMockMethodCallHandler(FilePicking.channel, (_) async {
      throw PlatformException(code: 'kein_waehler');
    });
    await oeffne(tester);

    await tester.tap(find.text('Erste Datei hinterlegen'));
    await warten(tester);

    expect(find.textContaining('keine App'), findsOneWidget);
    expect(await tester.runAsync(ablage.loadAll), isEmpty);
  });

  group('Mit Dateien in der Ablage', () {
    Future<List<StoredFileModel>> dreiAnlegen() async {
      await seede();
      final eintraege = <StoredFileModel>[];
      for (final (name, mappe) in [
        ('Preisliste.pdf', 'Druckvorlagen'),
        ('Bescheinigung.jpg', 'Bescheinigungen'),
        ('Vorlage.docx', 'Druckvorlagen'),
      ]) {
        final quelle = File(p.join(tempOrdner.path, 'auswahl_$name'));
        await quelle.writeAsString('Inhalt');
        eintraege.add(await ablage.add(
          PickedFile(path: quelle.path, name: name, sizeBytes: 6),
          folder: mappe,
        ));
      }
      return eintraege;
    }

    /// Genau eine Datei. Mit dreien gäbe es drei Knöpfe „Mehr", und ein
    /// Test, der den dritten meint, prüft am Ende die Reihenfolge der
    /// Liste und nicht das Löschen.
    Future<StoredFileModel> eineAnlegen(String name) async {
      await seede();
      final quelle = File(p.join(tempOrdner.path, 'auswahl_$name'));
      await quelle.writeAsString('Inhalt');
      return ablage.add(
        PickedFile(path: quelle.path, name: name, sizeBytes: 6),
        folder: 'Druckvorlagen',
      );
    }

    testWidgets('eine Word-Datei zeigt den Satz und keinen Drucken-Knopf',
        (tester) async {
      await tester.runAsync(dreiAnlegen);
      await oeffne(tester);
      await wartenAuf(tester, find.text('Vorlage.docx'), warum: 'die Liste');

      // Zwei druckbare Dateien, drei Karten: Der dritte Knopf fehlt mit
      // Absicht.
      expect(find.text('Drucken'), findsNWidgets(2));
      expect(find.text('Öffnen / Teilen'), findsNWidgets(3));
      expect(find.textContaining('DOCX-Datei kann diese App nicht drucken'),
          findsOneWidget);
    });

    testWidgets('die Mappen-Chips filtern', (tester) async {
      await tester.runAsync(dreiAnlegen);
      await oeffne(tester);
      await wartenAuf(tester, find.text('Alle (3)'), warum: 'die Chips');

      expect(find.text('Preisliste.pdf'), findsOneWidget);
      expect(find.text('Bescheinigung.jpg'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Bescheinigungen'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Bescheinigung.jpg'), findsOneWidget);
      expect(find.text('Preisliste.pdf'), findsNothing);
      expect(find.text('Vorlage.docx'), findsNothing);
    });

    testWidgets('Löschen fragt – und nimmt Zeile und Datei', (tester) async {
      final datei = await tester.runAsync(() => eineAnlegen('Vorlage.docx'));
      await oeffne(tester);
      await wartenAuf(tester, find.text('Vorlage.docx'), warum: 'die Karte');

      await tester.tap(find.byTooltip('Mehr'));
      await wartenAuf(tester, find.widgetWithText(PopupMenuItem<String>, 'Löschen'),
          warum: 'das Menü');
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Löschen'));
      await wartenAuf(tester, find.textContaining('ist danach weg'),
          warum: 'die Rückfrage vor dem Löschen');

      await tester.tap(find.widgetWithText(TextButton, 'Löschen'));
      await wartenAuf(tester, find.text('Noch nichts hinterlegt.'),
          warum: 'die leere Ablage');

      expect(await tester.runAsync(ablage.loadAll), isEmpty);
      expect(await tester.runAsync(aufDerPlatte), isEmpty,
          reason: 'die Kopie geht mit – sonst liegt sie für immer da');
      expect(
          await tester.runAsync(() => FileStorage.exists(datei!.fileName)),
          isFalse);
    });

    testWidgets('Abbrechen beim Löschen lässt die Datei stehen',
        (tester) async {
      await tester.runAsync(() => eineAnlegen('Vorlage.docx'));
      await oeffne(tester);
      await wartenAuf(tester, find.text('Vorlage.docx'), warum: 'die Karte');

      await tester.tap(find.byTooltip('Mehr'));
      await wartenAuf(tester, find.widgetWithText(PopupMenuItem<String>, 'Löschen'),
          warum: 'das Menü');
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Löschen'));
      await wartenAuf(tester, find.textContaining('ist danach weg'),
          warum: 'die Rückfrage');
      await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
      await warten(tester);

      expect(await tester.runAsync(ablage.loadAll), hasLength(1));
      expect(await tester.runAsync(aufDerPlatte), hasLength(1));
    });

    testWidgets('ein Bild wird groß aufgemacht, mit seinem Namen darüber',
        (tester) async {
      await tester.runAsync(() => eineAnlegen('Bescheinigung.jpg'));
      await oeffne(tester);
      await wartenAuf(tester, find.text('Bescheinigung.jpg'),
          warum: 'die Karte');

      // Angetippt wird die Karte selbst: Ein Bild gehört groß, nicht in
      // eine fremde App. Gewartet wird in Runden – nie mit
      // pumpAndSettle: Das Bild wird hier nie fertig gelesen, und ein
      // Warten auf Ruhe liefe in den Zeitablauf.
      await tester.tap(find.text('Bescheinigung.jpg'));
      await wartenAuf(tester, find.byType(PhotoViewer),
          warum: 'der Bildbetrachter');

      expect(find.widgetWithText(AppBar, 'Bescheinigung.jpg'), findsOneWidget,
          reason: 'oben steht, welche Datei man ansieht');
      expect(find.text('Bild'), findsNothing,
          reason: 'mit Dateinamen braucht es keine Zählung');
    });

    testWidgets('umbenennen behält die Endung', (tester) async {
      await tester.runAsync(() => eineAnlegen('Preisliste.pdf'));
      await oeffne(tester);
      await wartenAuf(tester, find.text('Preisliste.pdf'),
          warum: 'die Karte');

      await tester.tap(find.byTooltip('Mehr'));
      await wartenAuf(
          tester, find.widgetWithText(PopupMenuItem<String>, 'Umbenennen'),
          warum: 'das Menü');
      await tester
          .tap(find.widgetWithText(PopupMenuItem<String>, 'Umbenennen'));
      await wartenAuf(tester, find.byType(TextField),
          warum: 'das Namensfeld');
      await tester.enterText(find.byType(TextField), 'Preise 2027');
      await tester.tap(find.text('Übernehmen'));
      await wartenAuf(tester, find.text('Preise 2027.pdf'),
          warum: 'der neue Name – mit der alten Endung');

      final dateien = await tester.runAsync(ablage.loadAll);
      expect(dateien!.single.name, 'Preise 2027.pdf');
    });
  });
}
