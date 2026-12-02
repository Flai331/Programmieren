import 'dart:io';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/file_picking.dart';
import 'package:beebrain/services/file_service.dart';
import 'package:beebrain/utils/file_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Ablage: Zeile und Datei gehören zusammen.
///
/// Eine hinterlegte Datei steht an zwei Stellen: als Zeile in
/// `stored_files` und als Kopie im App-Verzeichnis. Jede Änderung muss
/// wissen, welche von beiden sie betrifft — Umbenennen die Zeile, Löschen
/// beide. Eine Zeile ohne Datei ist nichts; eine Datei ohne Zeile liegt
/// für immer unsichtbar im Speicher.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final ablage = FileService(datenbank);
  late Directory tempOrdner;

  setUp(() async {
    tempOrdner = await Directory.systemTemp.createTemp('beebrain_ablage');
    FileStorage.baseForTests = tempOrdner;
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 21));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
      FileStorage.baseForTests = null;
      if (await tempOrdner.exists()) {
        await tempOrdner.delete(recursive: true);
      }
    });
  });

  /// Eine ausgesuchte Datei, wie sie aus dem Dateiwähler kommt.
  Future<PickedFile> gewaehlt(String name,
      {String inhalt = 'Preise', String? mime}) async {
    final datei = File(p.join(tempOrdner.path, 'auswahl_$name'));
    await datei.writeAsString(inhalt);
    return PickedFile(
      path: datei.path,
      name: name,
      mime: mime,
      sizeBytes: inhalt.length,
    );
  }

  Future<List<String>> aufDerPlatte() async {
    final dir = Directory(p.join(tempOrdner.path, FileStorage.folder));
    if (!await dir.exists()) return [];
    return [for (final e in dir.listSync()) p.basename(e.path)];
  }

  group('Das Modell', () {
    test('geht hin und zurück', () {
      final datei = StoredFileModel(
        id: 'd1',
        name: 'Preisliste 2027.pdf',
        folder: FileFolders.printTemplates,
        fileName: 'abc-123.pdf',
        mime: 'application/pdf',
        sizeBytes: 4096,
        note: 'von Etikettendruck Müller',
        createdAt: DateTime(2026, 11, 2, 9, 30),
      );

      final gelesen = StoredFileModel.fromMap(datei.toMap());

      expect(gelesen.name, 'Preisliste 2027.pdf');
      expect(gelesen.folder, 'Druckvorlagen');
      expect(gelesen.fileName, 'abc-123.pdf');
      expect(gelesen.mime, 'application/pdf');
      expect(gelesen.sizeBytes, 4096);
      expect(gelesen.note, 'von Etikettendruck Müller');
      expect(gelesen.createdAt, DateTime(2026, 11, 2, 9, 30));
    });

    test('ohne Mappe liegt eine Datei in „Sonstiges"', () {
      // Nicht in keiner: Eine Datei ohne Mappe wäre in der Liste nirgends
      // zu finden.
      expect(FileFolders.normalize(null), 'Sonstiges');
      expect(FileFolders.normalize('   '), 'Sonstiges');
      expect(FileFolders.normalize(' Preislisten '), 'Preislisten');
    });
  });

  group('Hinterlegen', () {
    test('schreibt die Zeile und legt die Kopie ab', () async {
      final eintrag = await ablage.add(await gewaehlt('Preisliste.pdf'),
          folder: FileFolders.printTemplates, note: '  gilt bis 2027 ');

      expect(eintrag.name, 'Preisliste.pdf');
      expect(eintrag.folder, 'Druckvorlagen');
      expect(eintrag.note, 'gilt bis 2027');
      expect(eintrag.sizeBytes, 6);

      final zeilen = await ablage.loadAll();
      expect(zeilen.single.id, eintrag.id);
      expect(await aufDerPlatte(), [eintrag.fileName]);
      expect(eintrag.fileName, isNot(contains('Preisliste')),
          reason: 'der Anzeigename gehört nicht auf die Platte');
    });

    test('eine leere Notiz wird keine', () async {
      final eintrag = await ablage.add(await gewaehlt('a.pdf'),
          folder: 'Sonstiges', note: '   ');
      expect(eintrag.note, isNull);
    });

    test('eine Datei ohne Namen wird abgewiesen', () async {
      // Lieber abweisen als „Datei" auf die Platte legen und hinterher
      // nicht wissen, was das war.
      final leer = PickedFile(
          path: (await gewaehlt('a.pdf')).path, name: '   ', sizeBytes: 1);
      await expectLater(
          () => ablage.add(leer, folder: 'Sonstiges'),
          throwsA(isA<FileInputException>()));
      expect(await ablage.loadAll(), isEmpty);
      expect(await aufDerPlatte(), isEmpty,
          reason: 'abgewiesen heißt: auch keine Kopie');
    });
  });

  group('Ändern', () {
    test('umbenennen ändert die Zeile und nicht die Datei', () async {
      final eintrag = await ablage.add(await gewaehlt('Preisliste.pdf'),
          folder: 'Druckvorlagen');

      final neu = await ablage.rename(eintrag, '  Preise 2027.pdf ');

      expect(neu.name, 'Preise 2027.pdf');
      expect(neu.fileName, eintrag.fileName);
      expect(await aufDerPlatte(), [eintrag.fileName]);
      expect((await ablage.loadAll()).single.name, 'Preise 2027.pdf');
    });

    test('die Endung bleibt dran, auch wenn der neue Name keine hat',
        () async {
      // Sonst wäre „Preisliste" plötzlich eine Datei, die niemand mehr
      // drucken kann: Gedruckt wird nach der Endung.
      final eintrag = await ablage.add(await gewaehlt('Preisliste.pdf'),
          folder: 'Druckvorlagen');

      final neu = await ablage.rename(eintrag, 'Preisliste 2027');

      expect(neu.name, 'Preisliste 2027.pdf');
    });

    test('ein leerer Name wird abgewiesen', () async {
      final eintrag =
          await ablage.add(await gewaehlt('a.pdf'), folder: 'Sonstiges');

      await expectLater(() => ablage.rename(eintrag, '  '),
          throwsA(isA<FileInputException>()));
      expect((await ablage.loadAll()).single.name, 'a.pdf');
    });

    test('verschieben ändert die Mappe und nicht die Datei', () async {
      final eintrag =
          await ablage.add(await gewaehlt('a.pdf'), folder: 'Sonstiges');

      final neu = await ablage.move(eintrag, 'Bescheinigungen');

      expect(neu.folder, 'Bescheinigungen');
      expect(neu.fileName, eintrag.fileName);
      expect(await aufDerPlatte(), [eintrag.fileName]);
      expect((await ablage.loadAll()).single.folder, 'Bescheinigungen');
    });
  });

  group('Löschen', () {
    test('nimmt Zeile und Datei', () async {
      final eintrag =
          await ablage.add(await gewaehlt('a.pdf'), folder: 'Sonstiges');

      await ablage.delete(eintrag);

      expect(await ablage.loadAll(), isEmpty);
      expect(await aufDerPlatte(), isEmpty);
    });

    test('nimmt nur diese eine', () async {
      final erste =
          await ablage.add(await gewaehlt('a.pdf'), folder: 'Sonstiges');
      final zweite =
          await ablage.add(await gewaehlt('b.pdf'), folder: 'Sonstiges');

      await ablage.delete(erste);

      expect((await ablage.loadAll()).single.id, zweite.id);
      expect(await aufDerPlatte(), [zweite.fileName]);
    });

    test('„alle Daten löschen" leert Tabelle und Ordner', () async {
      await ablage.add(await gewaehlt('a.pdf'), folder: 'Sonstiges');
      await ablage.add(await gewaehlt('b.pdf'), folder: 'Druckvorlagen');

      await datenbank.clearAllData();

      expect(await ablage.loadAll(), isEmpty);
      expect(await aufDerPlatte(), isEmpty,
          reason: 'sonst bleiben die Kopien für immer liegen – sichtbar '
              'ist danach nichts mehr, was sie löschen könnte');
    });
  });

  group('Die Mappen', () {
    List<StoredFileModel> mit(List<String> mappen) => [
          for (final (i, m) in mappen.indexed)
            StoredFileModel(
              id: 'd$i',
              name: 'datei$i.pdf',
              folder: m,
              fileName: 'datei$i-$i.pdf',
              createdAt: DateTime(2026, 1, 1),
            ),
        ];

    final dateien = mit(['Sonstiges', 'Preislisten', 'Sonstiges']);

    test('stehen ohne Doppelte und alphabetisch da', () {
      expect(FileService.folders(dateien), ['Preislisten', 'Sonstiges']);
      expect(FileService.folders(const []), isEmpty);
    });

    test('zur Auswahl stehen die vorhandenen und die fehlenden Vorschläge',
        () {
      final auswahl = FileService.folderChoices(dateien);

      expect(auswahl.where((m) => m == 'Sonstiges'), hasLength(1),
          reason: '„Sonstiges" gibt es schon – zweimal wäre ein Chip zu '
              'viel');
      expect(auswahl, contains('Druckvorlagen'));
      expect(auswahl, contains('Bescheinigungen'));
      expect(auswahl, contains('Preislisten'));
    });

    test('„preislisten" und „Preislisten" sind keine zwei Vorschläge', () {
      // Groß- und Kleinschreibung zählt beim Vergleich nicht: Sonst stünde
      // dieselbe Mappe zweimal zur Auswahl.
      final auswahl = FileService.folderChoices(mit(['sonstiges']));

      expect(auswahl.where((m) => m.toLowerCase() == 'sonstiges'),
          hasLength(1));
      expect(auswahl.first, 'sonstiges',
          reason: 'die Mappe, die es gibt, steht vorn – mit ihrer eigenen '
              'Schreibweise');
    });

    test('ohne eine einzige Datei stehen die drei Vorschläge da', () {
      expect(FileService.folderChoices(const []), FileFolders.suggestions);
    });

    test('nach Mappe filtern', () {
      expect(FileService.inFolder(dateien, 'Sonstiges'), hasLength(2));
      expect(FileService.inFolder(dateien, null), hasLength(3),
          reason: 'ohne Filter stehen alle da');
    });
  });
}
