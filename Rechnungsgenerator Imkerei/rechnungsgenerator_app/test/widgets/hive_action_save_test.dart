import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_action_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Eine Maßnahme wirklich erfassen – nicht nur den Bildschirm aufbauen.
///
/// Der Aufbautest in `detailbildschirme_test.dart` beweist, dass nichts
/// fliegt. Er tippt aber nichts an, und genau dort sitzt die Arbeit: Der
/// Bildschirm baut beim Speichern ein **neues** Modell aus seinen Feldern
/// (`_buildModel`), und was dort nicht abgeschrieben wird, ist weg. Welche
/// Felder überhaupt mitgehen, hängt am Typ – Sanftmut und „Königin gesehen“
/// nur bei Durchsicht und Schwarmkontrolle.
///
/// Genommen wird **Schwarmkontrolle**: Sie zeigt die Volksfelder, bringt
/// aber keine Menge, kein Mittel und keinen Königinnenschritt mit – also
/// keinen Folgedialog, der das Speichern erst noch abfragt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  Future<void> saeeVolk() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 9));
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

    await datenbank.insertHive(HiveModel(
      id: 'volk-1',
      number: 1,
      name: 'Volk 1',
      qrId: 'qr-volk-1',
      location: 'Hausstand',
      createdAt: DateTime(2026, 3, 1),
    ));
  }

  /// Öffnet die Erfassung über einen eigenen Navigator: Nach dem Speichern
  /// ruft der Bildschirm `Navigator.pop` – als einzige Seite einer App
  /// hätte er keine, von der er wegkäme.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(saeeVolk);

    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Volk')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => const HiveActionEditScreen(
        hiveId: 'volk-1',
        hiveLabel: 'Volk 1',
      ),
    ));
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Tippt etwas an, das weiter unten im Formular steht.
  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<List<Map<String, Object?>>> massnahmen(WidgetTester tester) async {
    late List<Map<String, Object?>> zeilen;
    await tester.runAsync(() async {
      zeilen = await db.query('hive_actions');
    });
    return zeilen;
  }

  testWidgets('Schwarmkontrolle mit Sanftmut, Königin und Notiz steht danach '
      'in der Datenbank', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('Neue Maßnahme'),
        warum: 'die Kopfzeile der Erfassung');

    await tippe(tester, find.widgetWithText(ChoiceChip, 'Schwarmkontrolle'));
    await tippe(tester, find.widgetWithText(ChoiceChip, '4'));
    await tippe(tester, find.text('Königin gesehen'));

    final notiz = find.widgetWithText(TextField, 'Beobachtungen');
    await tester.ensureVisible(notiz);
    await tester.pumpAndSettle();
    await tester.enterText(notiz, 'Zwei Spielnäpfchen, keine Zelle');
    await tester.pumpAndSettle();

    await tippe(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }

    final zeilen = await massnahmen(tester);
    expect(zeilen, hasLength(1),
        reason: 'genau eine Maßnahme – nicht keine und nicht zwei');
    final zeile = zeilen.single;
    expect(zeile['hive_id'], 'volk-1');
    expect(zeile['type'], HiveActionTypes.swarm,
        reason: 'der angetippte Chip entscheidet die Art');
    expect(zeile['temper'], 4, reason: 'die Sanftmut stand auf 4');
    expect(zeile['queen_seen'], 1, reason: 'der Haken war gesetzt');
    expect(zeile['swarm_cells'], 0,
        reason: 'der zweite Haken war es nicht – ein voreiliges „ja“ wäre '
            'eine erfundene Beobachtung');
    expect(zeile['note'], 'Zwei Spielnäpfchen, keine Zelle');
  });

  testWidgets('wer die Art wieder auf Fütterung stellt, speichert keine '
      'Volksfelder mit', (tester) async {
    // Die Felder verschwinden aus dem Formular, sobald die Art sie nicht
    // mehr kennt – aber der Zustand im Bildschirm bleibt stehen. Schriebe
    // `_buildModel` ihn trotzdem mit, stünde an einer Fütterung eine
    // Sanftmut, die niemand dort eingetragen hat.
    await oeffne(tester);
    await wartenAuf(tester, find.text('Neue Maßnahme'));

    await tippe(tester, find.widgetWithText(ChoiceChip, 'Schwarmkontrolle'));
    await tippe(tester, find.widgetWithText(ChoiceChip, '4'));
    await tippe(tester, find.text('Königin gesehen'));
    await tippe(tester, find.widgetWithText(ChoiceChip, 'Fütterung'));

    expect(find.text('Königin gesehen'), findsNothing,
        reason: 'bei einer Fütterung gibt es nichts an der Königin zu sehen');

    await tippe(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }

    final zeilen = await massnahmen(tester);
    expect(zeilen, hasLength(1));
    final zeile = zeilen.single;
    expect(zeile['type'], HiveActionTypes.feeding);
    expect(zeile['temper'], isNull,
        reason: 'die Sanftmut gehört nicht an eine Fütterung');
    expect(zeile['queen_seen'], isNull,
        reason: 'und der Haken an der Königin auch nicht');
  });
}
