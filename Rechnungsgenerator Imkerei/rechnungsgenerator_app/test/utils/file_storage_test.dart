import 'dart:io';
import 'dart:typed_data';

import 'package:beebrain/utils/file_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Wo eine hinterlegte Datei liegt — und wie sie dort heißt.
///
/// Der Anzeigename kommt aus einer fremden App. Er darf doppelt vorkommen
/// („Preisliste.pdf" aus zwei Jahren), Sonderzeichen tragen und
/// Pfadtrenner enthalten. Auf die Platte darf er darum nicht: Zwei Dateien
/// würden sich überschreiben, und „../" wäre ein Weg aus dem Ordner
/// heraus. Hier steht, dass das so bleibt.
void main() {
  late Directory tempOrdner;

  setUp(() async {
    tempOrdner = await Directory.systemTemp.createTemp('beebrain_ablage');
    FileStorage.baseForTests = tempOrdner;
  });

  tearDown(() async {
    FileStorage.baseForTests = null;
    if (await tempOrdner.exists()) {
      await tempOrdner.delete(recursive: true);
    }
  });

  /// Eine Datei, wie der Dateiwähler sie im Zwischenordner ablegt.
  Future<String> quelle(String name, [String inhalt = 'Preise 2027']) async {
    final datei = File(p.join(tempOrdner.path, 'auswahl_$name'));
    await datei.writeAsString(inhalt);
    return datei.path;
  }

  Future<List<String>> imOrdner() async {
    final dir = Directory(p.join(tempOrdner.path, FileStorage.folder));
    if (!await dir.exists()) return [];
    return [for (final e in dir.listSync()) p.basename(e.path)]..sort();
  }

  test('auf der Platte steht nicht der Anzeigename', () async {
    final name = await FileStorage.save(await quelle('a.pdf'),
        displayName: 'Preisliste 2027.pdf');

    expect(name, isNot(contains('Preisliste')));
    expect(p.extension(name), '.pdf',
        reason: 'die Endung bleibt – nach ihr entscheidet sich, ob die '
            'Datei druckbar ist');
    expect(await imOrdner(), [name]);
  });

  test('zweimal „Preisliste.pdf" sind zwei Dateien', () async {
    final erste = await FileStorage.save(await quelle('a.pdf', 'alt'),
        displayName: 'Preisliste.pdf');
    final zweite = await FileStorage.save(await quelle('b.pdf', 'neu'),
        displayName: 'Preisliste.pdf');

    expect(erste, isNot(zweite));
    expect(await imOrdner(), hasLength(2));
    expect(String.fromCharCodes((await FileStorage.read(erste))!), 'alt',
        reason: 'die erste darf von der zweiten nicht überschrieben werden');
  });

  test('ein Name mit „../" landet nicht außerhalb des Ordners', () async {
    final name = await FileStorage.save(await quelle('a.pdf'),
        displayName: '../../entwischt.pdf');

    final pfad = await FileStorage.resolve(name);
    expect(p.dirname(pfad), p.join(tempOrdner.path, FileStorage.folder));
    expect(await imOrdner(), [name]);
    // Und nichts liegt eine Etage höher.
    expect(
        [for (final e in tempOrdner.listSync()) p.basename(e.path)],
        isNot(contains('entwischt.pdf')));
  });

  test('ein Name ohne Punkt bekommt keine erfundene Endung', () async {
    // Lieber ohne Endung als mit einer behaupteten: `.pdf` an eine
    // Word-Datei zu hängen wäre eine Aussage über den Inhalt.
    final name =
        await FileStorage.save(await quelle('a'), displayName: 'Preisliste');

    expect(p.extension(name), '');
  });

  test('read gibt die Bytes, und bei einer fehlenden Datei null', () async {
    final name = await FileStorage.save(await quelle('a.pdf', 'Inhalt'),
        displayName: 'x.pdf');

    final bytes = await FileStorage.read(name);
    expect(bytes, isA<Uint8List>());
    expect(String.fromCharCodes(bytes!), 'Inhalt');
    expect(await FileStorage.read('gibt-es-nicht.pdf'), isNull,
        reason: 'eine Deinstallation nimmt die Kopien mit, die Zeilen nicht');
  });

  test('size nennt die Größe, und 0 ohne Datei', () async {
    final name = await FileStorage.save(await quelle('a.pdf', '12345'),
        displayName: 'x.pdf');

    expect(await FileStorage.size(name), 5);
    expect(await FileStorage.size('weg.pdf'), 0);
  });

  test('delete nimmt die Datei – und eine fehlende wirft nicht', () async {
    final name = await FileStorage.save(await quelle('a.pdf'),
        displayName: 'x.pdf');

    await FileStorage.delete(name);
    expect(await imOrdner(), isEmpty);
    expect(await FileStorage.exists(name), isFalse);
    // Zweimal löschen darf nicht umfallen: Sonst bleibt die Zeile stehen,
    // weil die Datei schon weg war.
    await FileStorage.delete(name);
  });

  test('deleteAll räumt die ganze Ablage', () async {
    await FileStorage.save(await quelle('a.pdf'), displayName: 'a.pdf');
    await FileStorage.save(await quelle('b.pdf'), displayName: 'b.pdf');

    await FileStorage.deleteAll();

    expect(await imOrdner(), isEmpty);
  });
}
