import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/screen_places_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Wo was steht": mit dem Finger verschieben, und was dabei nicht geht.
///
/// Zwei Regeln hängen allein an diesem Bildschirm: Start und Mehr dürfen die
/// Leiste nicht verlassen, und mehr als neun Reiter trägt sie nicht. Beide
/// werden hier gezogen, nicht gerechnet.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Die Datenbank liegt wirklich da – ihre Antworten kommen nicht aus der
  /// gestellten Uhr des Widget-Tests. Darum läuft alles, was sie fragt,
  /// durch `runAsync`.
  Future<void> leer(WidgetTester tester) async {
    await tester.runAsync(() async {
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
    });
  }

  Future<void> oeffnen(WidgetTester tester) async {
    // Hoch genug, damit die Leiste und die Gruppe darunter zugleich im Bild
    // stehen – sonst ließe sich nicht von der einen in die andere ziehen.
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ScreenPlacesScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Den Griff der Zeile [name] auf die Höhe der Zeile [ziel] ziehen.
  Future<void> ziehen(WidgetTester tester, String name, String ziel,
      {double zusatz = 0}) async {
    final griff = find.descendant(
      of: find.ancestor(
          of: find.text(name), matching: find.byType(ListTile)).first,
      matching: find.byIcon(Icons.drag_handle),
    );
    final von = tester.getCenter(griff);
    final nach = tester.getCenter(find.text(ziel).first);
    final gestik = await tester.startGesture(von);
    await tester.pump(const Duration(milliseconds: 100));
    await gestik.moveTo(Offset(von.dx, nach.dy + zusatz));
    await tester.pump();
    await gestik.up();
    await tester.pumpAndSettle();
  }

  Future<void> warten(WidgetTester tester) async {
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
  }

  testWidgets('zeigt jede Gruppe mit ihrer Überschrift', (tester) async {
    await leer(tester);
    await oeffnen(tester);

    for (final gruppe in ScreenGroups.defaults) {
      expect(find.text(ScreenGroups.defaultLabels[gruppe]!.toUpperCase()),
          findsOneWidget,
          reason: gruppe);
    }
    // Ab Werk sechs: Start, Völker, Honiglager, Rechnungen, Kunden,
    // Mehr. Neun ist, was sie höchstens trägt — drei Plätze sind frei.
    expect(find.text('6 von 9'), findsOneWidget);
  });

  testWidgets('ein Bildschirm wandert in eine andere Gruppe', (tester) async {
    await leer(tester);
    await oeffnen(tester);

    // Ziel ist „Futter und Einkauf“: Honiglager steht seit Build 133
    // selbst in der Leiste und taugt als Ziel nicht mehr.
    await ziehen(tester, 'Briefe', 'Futter und Einkauf');
    await warten(tester);

    expect(ScreenPlaces.groupOf('briefe'), ScreenGroups.honeyStock);
    expect(ScreenPlaces.bar, isNot(contains('briefe')));
    expect(einstellungen.entry(Catalogs.screen, 'briefe')!.grouping,
        ScreenGroups.honeyStock);
  });

  testWidgets('Start bleibt in der Leiste', (tester) async {
    await leer(tester);
    await oeffnen(tester);

    await ziehen(tester, 'Start', 'Honiglager');
    await warten(tester);

    expect(find.textContaining('bleibt in der Leiste'), findsWidgets);
    expect(ScreenPlaces.groupOf(ScreenRegistry.start), ScreenGroups.bar);
  });

  testWidgets('der zehnte Reiter passt nicht in die Leiste', (tester) async {
    await leer(tester);
    await oeffnen(tester);

    // Ab Werk stehen sechs in der Leiste, seit Build 133. Erst drei dazu,
    // dann ist sie voll — und der zehnte wird abgewiesen.
    for (final name in ['Artikel', 'Vorlagen', 'Briefe']) {
      await ziehen(tester, name, 'Start');
      await warten(tester);
    }
    expect(ScreenPlaces.bar, hasLength(ScreenRegistry.maxInBar),
        reason: 'Jetzt muss die Leiste voll sein');

    await ziehen(tester, 'Statistiken', 'Start');
    await warten(tester);

    expect(find.textContaining('passen 9 Reiter'), findsOneWidget);
    expect(ScreenPlaces.groupOf('statistik'), ScreenGroups.honeyStock);
    expect(ScreenPlaces.bar, hasLength(ScreenRegistry.maxInBar));
  });

  testWidgets('die Vorschau zeigt die Kurzform, wie die Leiste selbst',
      (tester) async {
    await leer(tester);
    await oeffnen(tester);

    // In der Liste steht der volle Name, unten im Bild die Kurzform.
    expect(find.text('Rechnungen'), findsOneWidget);
    expect(find.text('Rechng.'), findsOneWidget);
  });

  testWidgets('umbenennen trifft die Liste und die Vorschau', (tester) async {
    await leer(tester);
    await oeffnen(tester);

    await tester.tap(find.text('Rechnungen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Belege');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    await warten(tester);
    await tester.pumpAndSettle();

    expect(ScreenPlaces.labelOf('rechnungen'), 'Belege');
    // Der eigene Name geht vor der Kurzform aus der Werkseinstellung.
    expect(find.text('Rechng.'), findsNothing);
    expect(find.text('Belege'), findsNWidgets(2));
  });

  testWidgets('eine eigene Gruppe lässt sich anlegen und wieder löschen',
      (tester) async {
    await leer(tester);
    await oeffnen(tester);

    await tester.tap(find.byIcon(Icons.create_new_folder_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mein Kram');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    await warten(tester);
    await tester.pumpAndSettle();

    expect(find.text('MEIN KRAM'), findsOneWidget);
    // Leer und selbst angelegt: Sie darf wieder weg.
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await warten(tester);
    await tester.pumpAndSettle();

    expect(find.text('MEIN KRAM'), findsNothing);
  });

  testWidgets('eine Gruppe mit etwas darin zeigt keinen Löschknopf',
      (tester) async {
    await leer(tester);
    await tester.runAsync(() async {
      final neu =
          await einstellungen.add(Catalogs.screenGroup, label: 'Mein Kram');
      await einstellungen
          .saveScreenPlaces([(key: 'schild', group: neu.key)]);
    });
    await oeffnen(tester);

    expect(find.text('MEIN KRAM'), findsOneWidget);
    // Eine Gruppe, in der etwas steht, nähme es beim Löschen mit.
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('eine neue Gruppe steht vor „Nicht anzeigen“', (tester) async {
    await leer(tester);
    await oeffnen(tester);

    await tester.tap(find.byIcon(Icons.create_new_folder_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mein Kram');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    await warten(tester);

    expect(ScreenPlaces.groups.last, ScreenGroups.hidden);
    expect(ScreenPlaces.groups[ScreenPlaces.groups.length - 2],
        isNot(ScreenGroups.hidden));
  });

  group('Wieder wie ab Werk (Build 138)', () {
    // Den Knopf in der Kopfzeile antippen und im Dialog [bestaetigen]
    // oder abbrechen.
    Future<void> abWerk(WidgetTester tester,
        {required bool bestaetigen}) async {
      await tester.tap(find.byIcon(Icons.settings_backup_restore));
      await tester.pumpAndSettle();
      final knopf = bestaetigen ? 'Wieder wie ab Werk' : 'Abbrechen';
      await tester.tap(find.text(knopf).last);
      await tester.pumpAndSettle();
      await warten(tester);
    }

    testWidgets('der Knopf fragt erst nach', (tester) async {
      await leer(tester);
      await oeffnen(tester);

      await tester.tap(find.byIcon(Icons.settings_backup_restore));
      await tester.pumpAndSettle();

      expect(find.text('Wieder wie ab Werk?'), findsOneWidget,
          reason: 'Ohne Rückfrage wären eigene Gruppen und Namen mit '
              'einem Fehlgriff weg, und niemand bekäme sie zurück');
      expect(find.textContaining('Völker, Rechnungen, Lager'), findsOneWidget,
          reason: 'Der Dialog muss sagen, dass die Daten bleiben — sonst '
              'traut sich niemand, den Knopf zu drücken');
    });

    testWidgets('Abbrechen lässt alles stehen', (tester) async {
      await leer(tester);
      await oeffnen(tester);
      await ziehen(tester, 'Briefe', 'Futter und Einkauf');
      await warten(tester);

      await abWerk(tester, bestaetigen: false);

      expect(ScreenPlaces.groupOf('briefe'), ScreenGroups.honeyStock,
          reason: 'Wer abbricht, will nichts ändern — ein Dialog, der '
              'trotzdem zurücksetzt, ist schlimmer als gar keiner');
    });

    testWidgets('bestätigt holt die Werksanordnung zurück', (tester) async {
      await leer(tester);
      await oeffnen(tester);
      await ziehen(tester, 'Briefe', 'Futter und Einkauf');
      await warten(tester);
      expect(ScreenPlaces.groupOf('briefe'), ScreenGroups.honeyStock);

      await abWerk(tester, bestaetigen: true);

      // Nicht nur „nicht mehr dort“, sondern genau dort, wo die App
      // ihn ausliefert — Briefe gehören ab Werk unter „Papier“.
      expect(ScreenPlaces.groupOf('briefe'), ScreenGroups.paper,
          reason: 'Nach dem Zurücksetzen steht jeder Bildschirm wieder '
              'dort, wo die App ihn ausliefert');
      expect(einstellungen.entry(Catalogs.screen, 'briefe')!.grouping,
          ScreenGroups.paper,
          reason: 'Auch gespeichert, nicht nur im Bild — sonst wäre die '
              'alte Anordnung beim nächsten Start wieder da');
    });

    testWidgets('ein eigener Name ist danach weg', (tester) async {
      await leer(tester);
      // Vor dem Öffnen umbenennen: Der Bildschirm liest die Namen in
      // initState, ein zweites pumpWidget baut ihn nicht neu.
      await tester.runAsync(() async {
        final eintrag = einstellungen.entry(Catalogs.screen, 'kunden')!;
        await einstellungen.save(eintrag.copyWith(label: 'Meine Leute'));
      });
      await oeffnen(tester);
      expect(find.text('Meine Leute'), findsWidgets);

      await abWerk(tester, bestaetigen: true);

      expect(find.text('Meine Leute'), findsNothing,
          reason: 'Wer alles zurücksetzt, erwartet auch die Namen zurück '
              '— ein eigener Name, der bleibt, sieht aus wie ein Fehler');
      expect(find.text('Kunden'), findsWidgets,
          reason: 'Und zwar unter dem Namen, den die App ausliefert');
    });
  });
}
