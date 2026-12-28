// Dieser Test braucht die Testhaken der Datenbank.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:io';

import 'package:beebrain/build_info.dart';
import 'package:beebrain/models/device_test_list.dart';
import 'package:beebrain/models/device_test_mark_model.dart';
import 'package:beebrain/screens/screen_builders.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/device_test_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dienst = DeviceTestService();
  late Database db;

  // Die Zahlen kommen aus der Datei, nicht aus diesem Test: Jeder Build
  // ergänzt Prüfzeilen, und ein Test, den man danach von Hand
  // nachziehen muss, wird irgendwann einfach angepasst statt gelesen.
  // Geprüft wird darum, dass der Dienst **genau** das herausgibt, was in
  // der Datei steht — und dass die Datei nicht unter eine Größe fällt,
  // bei der sie offensichtlich kaputt wäre.
  final roh = jsonDecode(File(DeviceTestService.asset).readAsStringSync())
      as Map<String, dynamic>;
  final abschnitte =
      (roh['abschnitte'] as List).cast<Map<String, dynamic>>();
  final alle = [
    for (final a in abschnitte) ...(a['zeilen'] as List),
  ].cast<Map<String, dynamic>>();
  final sterne = alle.where((z) => z['stern'] == true).length;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    await db.execute(DatabaseService.deviceTestMarksTableSql);
    DatabaseService().databaseForTests = db;
  });

  tearDown(() async {
    DatabaseService().databaseForTests = null;
    await db.close();
  });

  test('die Liste lädt vollständig', () async {
    final liste = await dienst.load();
    expect(liste.sections, hasLength(abschnitte.length));
    expect(liste.lines, hasLength(alle.length));
    expect(liste.lines.where((z) => z.star), hasLength(sterne));
    expect(liste.build, kBuildNumber,
        reason: 'Die Liste trägt die Buildnummer dieses Builds — ist sie '
            'älter, wurde docs/pruefliste-json.mjs nach der letzten '
            'Änderung am Prüfdokument nicht noch einmal ausgeführt');
    // Die Nummer ist der Schlüssel der Vermerke: zweimal dieselbe, und
    // zwei Zeilen teilten sich einen Haken.
    expect(liste.lines.map((z) => z.number).toSet(), hasLength(alle.length));
    // Untergrenzen gegen eine Datei, die beim Erzeugen abgeschnitten
    // wurde. Sie wachsen mit, die Prüfung bleibt stehen.
    expect(liste.sections.length, greaterThanOrEqualTo(16));
    expect(liste.lines.length, greaterThanOrEqualTo(500));
    expect(sterne, greaterThanOrEqualTo(100));
    for (final a in liste.sections) {
      expect(a.title, isNotEmpty);
      expect(a.lines, isNotEmpty,
          reason: 'Ein Abschnitt ohne Zeilen wäre eine Überschrift, '
              'unter der sich nichts auftut');
    }
  });

  test('jeder genannte Bildschirm ist auch zu bauen', () async {
    final liste = await dienst.load();
    for (final a in liste.sections.where((a) => a.screen.isNotEmpty)) {
      expect(ScreenBuilders.all.keys, contains(a.screen), reason: a.title);
    }
    // Seit Build 134 nennt auch die einzelne Zeile ihren Bildschirm. Ein
    // Tippfehler in docs/pruefliste-ziele.mjs fällt sonst erst am Gerät
    // auf — als Knopf, der nichts tut.
    for (final z in liste.lines.where((z) => z.screen.isNotEmpty)) {
      expect(ScreenBuilders.all.keys, contains(z.screen),
          reason: 'Nr. ${z.number}');
    }
  });

  test('zweimal speichern gibt eine Zeile', () async {
    await dienst.saveMark(const DeviceTestMarkModel(line: '1', checked: true));
    await dienst.saveMark(DeviceTestMarkModel(
        line: '1',
        note: 'geht',
        photos: const ['a.jpg', 'b.jpg'],
        changedAt: DateTime(2026, 12, 27, 10)));

    expect(await db.query('device_test_marks'), hasLength(1));
    final m = (await dienst.marks())['1']!;
    expect(m.checked, isFalse);
    expect(m.note, 'geht');
    expect(m.photos, ['a.jpg', 'b.jpg']);
    expect(m.changedAt, DateTime(2026, 12, 27, 10));
  });

  test('keine Bilder und keine Notiz heißt null in der Spalte', () async {
    await dienst.saveMark(const DeviceTestMarkModel(line: '1', checked: true));
    final reihe = (await db.query('device_test_marks')).single;
    expect(reihe['photos'], isNull);
    expect(reihe['note'], isNull);
    expect((await dienst.marks())['1']!.photos, isEmpty);
  });

  test('der Text lässt leere Zeilen weg und zählt richtig', () {
    DeviceTestLine zeile(String nr, {bool star = false}) => DeviceTestLine(
        number: nr, star: star, action: 'tun', expected: 'soll');
    final liste = DeviceTestList(build: 1, sections: [
      DeviceTestSection(title: 'Erstens', screen: '', lines: [
        zeile('1', star: true),
        zeile('2'),
        zeile('3', star: true),
        zeile('4'),
        zeile('5'),
      ]),
      DeviceTestSection(title: 'Leer', screen: '', lines: [zeile('6')]),
    ]);

    final text = dienst.asText(
      liste,
      {
        '1': const DeviceTestMarkModel(line: '1', checked: true),
        '2': const DeviceTestMarkModel(
            line: '2', note: 'oben\nunten', photos: ['a']),
        '3': const DeviceTestMarkModel(line: '3', photos: ['a', 'b']),
        '4': const DeviceTestMarkModel(line: '4', checked: true),
        '5': const DeviceTestMarkModel(line: '5', note: '  '),
        '999': const DeviceTestMarkModel(line: '999', checked: true),
      },
      now: DateTime(2026, 12, 27),
    );

    expect(text.trimRight().split('\n'), [
      'Gerätetest BeeBrain, Build $kBuildNumber, 27.12.2026',
      '2 von 6 abgehakt, davon 1 mit Stern',
      '',
      'Erstens',
      '1 ★ [x]',
      '2 [ ] oben / unten (1 Bild)',
      '3 ★ [ ] (2 Bilder)',
      '4 [x]',
    ]);
  });

  // Zwei Zeilen, nur die erste zugeordnet — damit ist beides zu sehen:
  // dass die Zuordnung im Text steht und dass eine Zeile ohne jeden
  // Vermerk fehlt.
  String textMitZuordnung() {
    DeviceTestLine zeile(String nr) => DeviceTestLine(
        number: nr, star: false, action: 'tun', expected: 'soll');
    return dienst.asText(
      DeviceTestList(build: 1, sections: [
        DeviceTestSection(title: 'Erstens', screen: '', lines: [
          zeile('1'),
          zeile('2'),
        ]),
      ]),
      {'1': const DeviceTestMarkModel(line: '1', screen: 'kunden')},
      now: DateTime(2026, 12, 27),
    );
  }

  test('die Zuordnung zum Bildschirm kommt beim Lesen zurück', () async {
    await dienst.saveMark(
        const DeviceTestMarkModel(line: '1', screen: 'kunden'));
    await dienst.saveMark(const DeviceTestMarkModel(line: '2', checked: true));

    final marken = await dienst.marks();
    expect(marken['1']!.screen, 'kunden',
        reason: 'Die Zuordnung ist die Antwort des Imkers am Gerät und muss '
            'nach dem Speichern unverändert wieder lesbar sein');
    expect(marken['2']!.screen, '',
        reason: 'Eine Marke ohne Zuordnung liest als leerer Text, sonst '
            'müsste jeder Aufrufer eigens auf null prüfen');
  });

  test('der Text nennt den Bildschirm mit Namen und Schlüssel', () {
    final text = textMitZuordnung();

    expect(text, contains('Kunden'),
        reason: 'Der Name ist für den Imker zum Lesen da, der Schlüssel '
            'steht daneben, damit sich die Zuordnung ohne Raten übernehmen '
            'lässt');
    expect(text, contains('[kunden]'),
        reason: 'Ohne den Schlüssel in eckigen Klammern lässt sich die '
            'Zuordnung nicht eindeutig in die Prüfliste übernehmen');
  });

  test('eine Marke nur mit Bildschirm taucht im Text auf', () {
    final text = textMitZuordnung();

    expect(text, contains('1 [ ] → Kunden [kunden]'),
        reason: 'Eine Zuordnung ist eine Antwort auf die Liste. Ohne sie '
            'fehlte die Zeile im Ergebnis, obwohl der Imker sie gesetzt hat');
    expect(text, isNot(contains('2 [ ]')),
        reason: 'Eine Zeile ohne jeden Vermerk gehört nicht ins Ergebnis');
  });
}
