import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/screens/backup_screen.dart';
import 'package:beebrain/services/app_settings_keys.dart';
import 'package:beebrain/services/backup_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/file_picking.dart';

/// Der Sicherungs-Bildschirm, wie der Imker ihn sieht.
///
/// Geprüft wird vor allem die **Rückfrage**: Zurücklesen löscht alles, was
/// gerade da ist. Ein Knopf, hinter dem man nicht weiß, was man weggibt,
/// wäre an dieser Stelle der schlimmste Knopf der App.
///
/// Jeder Datenbankzugriff läuft über [WidgetTester.runAsync]. In einem
/// Widget-Test geht die Zeit nur, wenn man sie schiebt; eine echte
/// Abfrage, die daneben angestoßen wird, kommt nie zurück und der Test
/// bleibt stehen, statt rot zu werden.
void main() {
  // Vor dem gefälschten Kanal: Ohne Binding gibt es keinen `messenger`.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Eine Datenbank mit einem Bestand, der sich im Satz wiedererkennen
  /// lässt: drei Völker und ein Kürzel.
  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: DatabaseService.schemaVersion),
    );
    addTearDown(() async {
      messenger.setMockMethodCallHandler(FilePicking.channel, null);
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    for (var i = 1; i <= 3; i++) {
      await db.insert('hives', {
        'id': 'volk-$i',
        'number': i,
        'created_at': '2026-04-01T08:00:00.000',
      });
    }
    await db.insert('place_shorts', {'name': 'Keller 3', 'short': 'K3'});
    return db;
  }

  /// Der Dateiwähler liefert eine Datei mit diesem Inhalt.
  ///
  /// Das Kotlin dazu kann hier nicht laufen, also antwortet an seiner
  /// Stelle ein gefälschter Kanal — dasselbe Vorgehen wie in
  /// `file_picking_test.dart`.
  Future<void> waehlerLiefert(WidgetTester tester, String inhalt) async {
    final datei = await tester.runAsync(() async {
      final ordner = await Directory.systemTemp.createTemp('beebrain_sich_');
      addTearDown(() async {
        if (ordner.existsSync()) await ordner.delete(recursive: true);
      });
      final d = File('${ordner.path}/sicherung.json');
      await d.writeAsString(inhalt);
      return d;
    });
    messenger.setMockMethodCallHandler(FilePicking.channel, (_) async => [
          {
            'path': datei!.path,
            'name': 'sicherung.json',
            'size': inhalt.length,
          }
        ]);
  }

  /// Wartet, bis etwas da ist, und lässt danach die Animation auslaufen.
  ///
  /// `pumpAndSettle` taugt hier nicht: Sobald eingespielt wird, dreht ein
  /// Rädchen, und das ist eine Animation ohne Ende.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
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

  /// Echte Zeit vergehen lassen, ohne auf etwas zu warten.
  ///
  /// Für die Gegenprobe nach „Abbrechen": Würde doch eingespielt, käme es
  /// in dieser Zeit durch. Mit bloßer Scheinzeit wäre „nichts passiert"
  /// keine Aussage — darin passiert nie etwas.
  Future<void> zeitVergehen(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> oeffnen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: BackupScreen()));
    // Der Bestand wird beim Öffnen gezählt: 25 Tabellen, zwei Abfragen je
    // Tabelle. Erst wenn die Zeile dasteht, ist der Bildschirm fertig.
    await wartenAuf(tester, find.textContaining('Jetzt in der App:'),
        warum: 'der gezählte Bestand');
  }

  /// Auf „Datei aussuchen" tippen und warten, bis etwas passiert ist.
  Future<void> dateiAussuchen(WidgetTester tester, Finder danach,
      {String? warum}) async {
    await tester.tap(find.text('Datei aussuchen'));
    await wartenAuf(tester, danach, warum: warum);
  }

  testWidgets('der gezählte Bestand steht auf dem Bildschirm',
      (tester) async {
    await tester.runAsync(seede);
    await oeffnen(tester);

    expect(find.textContaining('3 Völker'), findsOneWidget);
  });

  testWidgets('der Bildschirm verspricht keine Fotos', (tester) async {
    await tester.runAsync(seede);
    await oeffnen(tester);

    expect(
        find.textContaining('Fotos und hinterlegte Dateien sind nicht dabei'),
        findsOneWidget,
        reason: 'Diese Sicherung trägt nur den Text. Steht das nicht da, '
            'verlässt sich der Imker auf Bilder, die nicht mitgehen.');
  });

  testWidgets('die Rückfrage nennt beide Seiten', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    final text = await tester.runAsync(const BackupService().export) as String;
    // Die Sicherung ist von vorhin: ein Volk mehr als jetzt in der App.
    await tester.runAsync(
        () => db.delete('hives', where: 'id = ?', whereArgs: ['volk-3']));

    await oeffnen(tester);
    await waehlerLiefert(tester, text);
    await dateiAussuchen(tester, find.text('Bestand ersetzen?'),
        warum: 'die Rückfrage');

    // Gezielt im Dialog: Der gezählte Bestand steht auch auf der Karte
    // dahinter, und „irgendwo auf dem Bildschirm" wäre keine Aussage über
    // die Rückfrage.
    Finder imDialog(String satz) => find.descendant(
        of: find.byType(AlertDialog), matching: find.textContaining(satz));

    expect(imDialog('Jetzt in der App'), findsOneWidget);
    expect(imDialog('2 Völker'), findsOneWidget);
    expect(imDialog('In der Sicherung'), findsOneWidget);
    expect(imDialog('3 Völker'), findsOneWidget);
    expect(imDialog('Zusammengeführt wird nicht'), findsOneWidget);
  });

  testWidgets('die Rückfrage nennt den Stecker-Zugang', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await tester.runAsync(() => db.insert(
        'app_settings', {'name': AppTexts.tapoAuthV2, 'value': 'def456'}));
    final text = await tester.runAsync(const BackupService().export) as String;

    await oeffnen(tester);
    await waehlerLiefert(tester, text);
    await dateiAussuchen(tester, find.text('Bestand ersetzen?'));

    expect(find.textContaining('Stecker am Wärmeschrank bleibt stehen'),
        findsOneWidget,
        reason: 'Sonst sucht der Imker auf einem neuen Gerät nach einem '
            'Zugang, der gar nicht in der Datei war.');
  });

  testWidgets('Abbrechen lässt den Bestand stehen', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    final text = await tester.runAsync(const BackupService().export) as String;
    await tester.runAsync(() => db.delete('hives'));

    await oeffnen(tester);
    await waehlerLiefert(tester, text);
    await dateiAussuchen(tester, find.text('Bestand ersetzen?'));
    await tester.tap(find.text('Abbrechen'));
    await zeitVergehen(tester);

    final voelker = await tester.runAsync(() => db.query('hives'));
    expect(voelker, isEmpty,
        reason: 'Abbrechen heißt abbrechen. Die Sicherung trägt drei '
            'Völker; wären sie jetzt da, hätte der Knopf gegen die '
            'Entscheidung des Imkers eingespielt.');
    expect(find.textContaining('Zeilen eingespielt'), findsNothing);
  });

  testWidgets('Ersetzen spielt ein und sagt, wieviel', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    final text = await tester.runAsync(const BackupService().export) as String;
    await tester.runAsync(() => db.delete('hives'));

    await oeffnen(tester);
    await waehlerLiefert(tester, text);
    await dateiAussuchen(tester, find.text('Bestand ersetzen?'));
    await tester.tap(find.text('Ersetzen'));
    await wartenAuf(tester, find.textContaining('Zeilen eingespielt'),
        warum: 'die Meldung nach dem Einspielen');

    final voelker = await tester.runAsync(() => db.query('hives'));
    expect(voelker, hasLength(3));
    expect(
        find.textContaining('Fotos sind in dieser Sicherung nicht enthalten'),
        findsOneWidget,
        reason: 'Nach dem Einspielen muss dastehen, dass Bilder fehlen '
            'können – sonst sucht er sie und hält es für einen Fehler.');
  });

  testWidgets('eine fremde Datei bringt den Satz, nicht die Rückfrage',
      (tester) async {
    await tester.runAsync(seede);

    await oeffnen(tester);
    await waehlerLiefert(tester, 'irgendein Text');
    await dateiAussuchen(
        tester, find.textContaining('keine BeeBrain-Sicherung'),
        warum: 'die Meldung über die fremde Datei');

    expect(find.text('Bestand ersetzen?'), findsNothing);
  });

  testWidgets('eine Sicherung aus einer neueren Fassung wird abgewiesen',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    final text = await tester.runAsync(const BackupService().export) as String;
    // Die Schemafassung hochdrehen, wie es eine künftige App täte. Die
    // Prüfsumme bleibt gültig: Sie deckt nur die Nutzdaten.
    final neuer = text.replaceFirst(
        '"schema":${DatabaseService.schemaVersion}',
        '"schema":${DatabaseService.schemaVersion + 1}');
    expect(neuer, isNot(text), reason: 'die Fassung muss ersetzt worden sein');

    await oeffnen(tester);
    await waehlerLiefert(tester, neuer);
    await dateiAussuchen(tester, find.textContaining('neueren Fassung'),
        warum: 'die Meldung über die neuere Fassung');

    expect(find.text('Bestand ersetzen?'), findsNothing);
    final voelker = await tester.runAsync(() => db.query('hives'));
    expect(voelker, hasLength(3), reason: 'nichts angerührt');
  });

  group('Sicherung von außen (Build 141)', () {
    /// Der Bildschirm, wie er aufgeht, wenn der Imker eine Datei öffnet.
    Future<void> oeffnenMit(WidgetTester tester, String? startText) async {
      await tester.pumpWidget(
          MaterialApp(home: BackupScreen(startText: startText)));
    }

    testWidgets('eine angetippte Sicherung zeigt die Rückfrage, ohne '
        'einzuspielen', (tester) async {
      final db = await tester.runAsync(seede) as Database;
      final text = await tester.runAsync(const BackupService().export) as String;
      // Der Bestand weicht ab: Wäre die Sicherung schon eingespielt, stünden
      // die Völker wieder da.
      await tester.runAsync(() => db.delete('hives'));

      await oeffnenMit(tester, text);
      await wartenAuf(tester, find.text('Bestand ersetzen?'),
          warum: 'die Rückfrage zur angetippten Sicherung');

      expect(find.text('Ersetzen'), findsOneWidget);
      final voelker = await tester.runAsync(() => db.query('hives'));
      expect(voelker, isEmpty,
          reason: 'Solange der Imker nicht Ja gesagt hat, wird nichts '
              'eingespielt.');
      expect(find.textContaining('Zeilen eingespielt'), findsNothing);
    });

    testWidgets('ein Text, der keine Sicherung ist, bringt die Meldung',
        (tester) async {
      await tester.runAsync(seede);

      await oeffnenMit(tester, 'irgendein Text');
      await wartenAuf(tester,
          find.text('Diese Datei ist keine BeeBrain-Sicherung.'),
          warum: 'der Satz über die fremde Datei');

      expect(find.text('Bestand ersetzen?'), findsNothing);
    });

    testWidgets('ohne startText erscheint keine Rückfrage', (tester) async {
      await tester.runAsync(seede);

      await oeffnenMit(tester, null);
      await wartenAuf(tester, find.textContaining('Jetzt in der App:'),
          warum: 'der gezählte Bestand');
      await zeitVergehen(tester);

      expect(find.text('Bestand ersetzen?'), findsNothing);
      expect(find.textContaining('keine BeeBrain-Sicherung'), findsNothing);
    });
  });
}
