// Dieser Test braucht die Testhaken der Datenbank und der Einstellungen.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';
import 'dart:io';

import 'package:beebrain/models/device_test_list.dart';
import 'package:beebrain/models/device_test_mark_model.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/device_test_service.dart';
import 'package:beebrain/services/guided_test_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/photo_storage.dart';
import 'package:beebrain/widgets/guided_test_band.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  late Database db;
  late Directory ordner;
  late GuidedTestService dienst;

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
    ordner = await Directory.systemTemp.createTemp('band');
    PhotoStorage.baseForTests = ordner;
    dienst = GuidedTestService.fuerTests();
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

  // Die Datenbank laeuft in der echten Uhr, der Test in einer eigenen.
  // Ohne runAsync wartet eine Abfrage hier bis zum Zeitlimit.
  Future<List<Map<String, Object?>>> reihen(WidgetTester tester,
          {String? nr}) async =>
      (await tester.runAsync(() => nr == null
          ? db.query('device_test_marks')
          : db.query('device_test_marks',
              where: 'line = ?', whereArgs: [nr])))!;

  DeviceTestLine zeile(String nr,
          {bool stern = false, String bildschirm = ''}) =>
      DeviceTestLine(
        number: nr,
        star: stern,
        action: 'Tun $nr',
        expected: 'Soll $nr',
        screen: bildschirm,
      );

  final schritte = [
    GuidedTestStep(zeile('11', stern: true), 'honiglager'),
    GuidedTestStep(zeile('12'), 'kunden'),
    GuidedTestStep(zeile('13'), ''),
  ];

  Future<void> aufbauen(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const Expanded(child: Text('Die App')),
          GuidedTestBand(dienst: dienst),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Ohne Durchgang baut das Band nichts', (tester) async {
    await aufbauen(tester);
    expect(find.text('Weiter'), findsNothing,
        reason: 'Solange kein Durchgang läuft, nimmt das Band der App '
            'keinen Platz weg');
  });

  testWidgets('Die erste Zeile steht mit Stand da', (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    expect(find.text('Nr. 11 ★'), findsOneWidget,
        reason: 'Die Nummer steht da, damit sich der Ausdruck '
            'wiederfinden lässt — mit Stern, wenn es eine ist');
    expect(find.text('Tun 11'), findsOneWidget,
        reason: 'Was zu tun ist, steht im Band — dafür ist es da');
    expect(find.text('Soll 11'), findsOneWidget,
        reason: 'Und was dastehen muss, sonst ist es keine Prüfung');
    expect(find.text('1 von 3'), findsOneWidget,
        reason: 'Der Stand sagt, wie weit er ist');
    await ruhe(tester);
  });

  testWidgets('Weiter und zurück gehen durch die Zeilen', (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Nr. 12'), findsOneWidget,
        reason: '„Weiter" bringt die nächste Zeile');
    expect(find.text('2 von 3'), findsOneWidget,
        reason: 'Und der Stand zählt mit');
    await tester.tap(find.byTooltip('Eine Zeile zurück'));
    await tester.pumpAndSettle();
    expect(find.text('Nr. 11 ★'), findsOneWidget,
        reason: 'Zurück geht auch — wer sich vertippt hat, muss nicht '
            'von vorn anfangen');
    await ruhe(tester);
  });

  testWidgets('An der ersten Zeile gibt es kein Zurück', (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Eine Zeile zurück'), findsNothing,
        reason: 'Ein Knopf, der nichts tut, ist schlimmer als keiner');
    await ruhe(tester);
  });

  testWidgets('Der Haken landet in der Datenbank', (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await ruhe(tester);
    final gespeichert = await reihen(tester);
    expect(gespeichert.length, 1,
        reason: 'Der Haken wird sofort gespeichert — wer mitten im '
            'Bienenstand abbricht, hat ihn sonst verloren');
    expect(gespeichert.first['line'], '11',
        reason: 'Und zwar an der Zeile, die gerade dran ist');
    expect(gespeichert.first['checked'], 1,
        reason: 'Als gesetzter Haken');
  });

  testWidgets('Ein gesetzter Haken steht beim Wiederkommen da',
      (tester) async {
    await tester.runAsync(() => DeviceTestService().saveMark(
        const DeviceTestMarkModel(line: '12', checked: true)));
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiter'));
    await ruhe(tester);
    await tester.pumpAndSettle();
    final haken = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(haken.value, isTrue,
        reason: 'Was schon abgehakt war, steht abgehakt da — sonst '
            'prüft er zweimal dasselbe');
  });

  testWidgets('Die Notiz wird beim Weitergehen gesichert', (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Schiefe Kante');
    await tester.tap(find.text('Weiter'));
    await ruhe(tester);
    final gespeichert = await reihen(tester, nr: '11');
    expect(gespeichert.length, 1,
        reason: 'Die Notiz der verlassenen Zeile wird gespeichert, '
            'bevor das Feld sie vergisst');
    expect(gespeichert.first['note'], 'Schiefe Kante',
        reason: 'Und zwar das, was dastand');
  });

  testWidgets('Zugeklappt bleibt die Zeile, das Feld geht weg',
      (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kleiner machen'));
    await tester.pumpAndSettle();
    expect(find.text('Tun 11'), findsOneWidget,
        reason: 'Was zu tun ist, bleibt stehen — sonst wäre das '
            'Zuklappen das Ende der Führung');
    expect(find.byType(TextField), findsNothing,
        reason: 'Das Notizfeld geht weg: Dafür klappt man zu');
    expect(find.text('Weiter'), findsOneWidget,
        reason: 'Weitergehen muss auch klein möglich sein');
    await ruhe(tester);
  });

  testWidgets('Nach der letzten Zeile kommt das Schlussbild',
      (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Durch.'), findsOneWidget,
        reason: 'Am Ende steht, dass er durch ist');
    expect(find.text('Weiter'), findsNothing,
        reason: 'Und kein „Weiter" mehr, das ins Leere führt');
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(find.text('Durch.'), findsNothing,
        reason: '„Fertig" räumt das Band weg und gibt der App den '
            'Platz zurück');
    await ruhe(tester);
  });

  testWidgets('Beenden mitten im Durchgang räumt das Band weg',
      (tester) async {
    await aufbauen(tester);
    dienst.starten(schritte);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Durchgang beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Nr. 11 ★'), findsNothing,
        reason: 'Wer abbricht, hat die App sofort wieder ganz');
    await ruhe(tester);
  });

  testWidgets('Ein Haken während des Ladens wird nicht überschrieben',
      (tester) async {
    // Die Prüfliste liest ihre Vermerke aus der Datenbank. Setzt er
    // den Haken, ehe diese Antwort da ist, darf sie ihn nicht wieder
    // wegnehmen — sonst hakt er im Bienenstand ab und nichts steht da.
    final langsam = LangsamePruefliste();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const Expanded(child: Text('Die App')),
          GuidedTestBand(dienst: dienst, prueflisteDienst: langsam),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    dienst.starten(schritte);
    await tester.pumpAndSettle();

    // Das Laden hängt noch: jetzt den Haken setzen.
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue,
        reason: 'Der Haken sitzt sofort, nicht erst nach dem Laden');

    // Und nun antwortet die Prüfliste — mit einer Zeile ohne Haken.
    langsam.loslassen();
    await tester.pumpAndSettle();
    await ruhe(tester);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue,
        reason: 'Die späte Antwort darf den Haken nicht zurücknehmen');
    expect(await reihen(tester, nr: '11'), hasLength(1),
        reason: 'Und in der Datenbank steht er auch');
  });
}

/// Eine Prüfliste, die auf Kommando antwortet statt sofort.
///
/// Damit lässt sich das Rennen zwischen „Haken setzen" und „Vermerk
/// laden" nachstellen, das sich sonst nicht festhalten lässt.
class LangsamePruefliste extends DeviceTestService {
  final Completer<void> _bremse = Completer<void>();

  void loslassen() {
    if (!_bremse.isCompleted) _bremse.complete();
  }

  // Mit Absicht nicht super.marks(): Die Antwort ist die von vor dem
  // Haken. Läse sie die Datenbank jetzt noch einmal, stünde der Haken
  // schon darin und das Rennen wäre nicht mehr nachzustellen.
  @override
  Future<Map<String, DeviceTestMarkModel>> marks() async {
    await _bremse.future;
    return const {};
  }
}
