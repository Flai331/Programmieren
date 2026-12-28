import 'package:beebrain/models/screen_registry.dart';
import 'package:beebrain/screens/settings_screen.dart';
import 'package:beebrain/services/connectivity_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Oberkategorien unter „Wo was steht“ im Abschnitt „Mehr“ — am echten
/// Bildschirm. Sie lassen sich auf- und zuklappen, und das Aufklappen wird
/// gemerkt.
///
/// Zum `runAsync` überall: `testWidgets` läuft in einer Welt mit gestellter
/// Uhr. Alles, was die Datenbank anfasst (Aufbau des Bildschirms, Speichern
/// des Aufklappens), läuft durch `runAsync`.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  // ── Reine Regeln ───────────────────────────────────────────────

  group('Regeln für die aufgeklappten Gruppen', () {
    test('nichts gemerkt heißt: alle zu', () {
      // Am Gerät: beim ersten Aufmachen darf nichts offen sein, sonst sieht
      // man nicht, was es überhaupt gibt.
      expect(SettingsScreen.offeneGruppen(''), isEmpty,
          reason: 'ohne Merkwert muss jede Gruppe zu sein');
    });

    test('gemerkte Kennungen werden zu einer Menge', () {
      expect(SettingsScreen.offeneGruppen('${ScreenGroups.bees},${ScreenGroups.tools}'),
          {ScreenGroups.bees, ScreenGroups.tools},
          reason: 'die Kennungen müssen genau die beiden offenen Gruppen sein');
    });

    test('Leerstellen und doppelte Kommata werden übergangen', () {
      expect(SettingsScreen.offeneGruppen(' ${ScreenGroups.bees} , , ${ScreenGroups.tools} '),
          {ScreenGroups.bees, ScreenGroups.tools},
          reason: 'ein von Hand verstellter Merkwert darf die Liste nicht '
              'kaputtmachen');
    });

    test('eine Gruppe antippen klappt sie auf', () {
      expect(SettingsScreen.mitUmschalt('', ScreenGroups.bees),
          contains(ScreenGroups.bees),
          reason: 'aus „alle zu“ muss die angetippte Gruppe offen werden');
    });

    test('zweimal antippen klappt wieder zu', () {
      expect(
          SettingsScreen.mitUmschalt(ScreenGroups.bees, ScreenGroups.bees),
          isEmpty,
          reason: 'die zweite Berührung muss die Gruppe wieder schließen');
    });

    test('zwei verschiedene Gruppen bleiben beide offen', () {
      final neu = SettingsScreen.mitUmschalt(
          ScreenGroups.bees, ScreenGroups.tools);
      expect(SettingsScreen.offeneGruppen(neu),
          {ScreenGroups.bees, ScreenGroups.tools},
          reason: 'das Umschalten darf andere offene Gruppen nicht schließen');
    });

    test('Umschalten zweimal ergibt wieder dieselbe Menge', () {
      const gemerkt = 'bees,paper';
      final hin = SettingsScreen.mitUmschalt(gemerkt, ScreenGroups.tools);
      final zurueck = SettingsScreen.mitUmschalt(hin, ScreenGroups.tools);
      expect(SettingsScreen.offeneGruppen(zurueck),
          SettingsScreen.offeneGruppen(gemerkt),
          reason: 'zweimal dieselbe Gruppe umschalten darf nichts verändern');
    });
  });

  // ── Am Bildschirm ──────────────────────────────────────────────

  /// Baut den Bildschirm frisch auf (wie beim erneuten Öffnen).
  Future<void> oeffneNeu(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityService>.value(
              value: ConnectivityService()),
        ],
        child: const MaterialApp(
          // Bewusst **ohne** Scaffold: Am Gerät liegt der Bildschirm zwar
          // in einem (main_navigation_screen.dart), aber die übrigen
          // Testdateien bauen ihn ohne. Baut er hier, baut er überall –
          // und ein Tippfeld, das ohne Gerüst abbricht, fällt hier auf,
          // nicht erst in den Tests anderer Leute.
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(
        const Duration(milliseconds: 200)));
    await tester.pump();
  }

  /// Legt die Datenbank an und zeigt den Bildschirm. Der Merkwert steht in
  /// `gemerkt`, leer heißt: nichts gemerkt.
  Future<void> zeige(WidgetTester tester, {String gemerkt = ''}) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 8));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        einstellungen.databaseOverride = null;
        einstellungen.resetForTests();
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      einstellungen.databaseOverride = db;
      if (gemerkt.isNotEmpty) {
        await db.insert('app_settings', {
          'name': AppTexts.moreOpenGroups,
          'value': gemerkt,
        });
      }
      await einstellungen.load();
    });

    await oeffneNeu(tester);
  }

  /// Wartet, bis [bedingung] wahr ist – höchstens 150 × 20 ms.
  Future<void> warteBis(
    WidgetTester tester,
    bool Function() bedingung,
    String wasFehlt,
  ) async {
    for (var i = 0; i < 150; i++) {
      if (bedingung()) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    fail('Zeitüberschreitung: $wasFehlt');
  }

  /// Die antippbare Zeile einer Oberkategorie, über ihrer Überschrift.
  Finder kopf(String ueberschrift) => find.ancestor(
        of: find.text(ueberschrift),
        matching: find.byType(InkWell),
      );

  /// Scrollt, bis die Überschrift sichtbar ist, und tippt sie an.
  Future<void> tippeKopf(WidgetTester tester, String ueberschrift) async {
    await tester.scrollUntilVisible(
      find.text(ueberschrift),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(ueberschrift));
    await tester.pump();
  }

  const honig = 'Honig und Lager';
  const bienen = 'Bienen';
  const papier = 'Papier';
  const werkzeug = 'Werkzeug';

  testWidgets('beim ersten Aufmachen sind alle Kategorien zu',
      (tester) async {
    await zeige(tester);

    expect(find.text(honig), findsOneWidget,
        reason: 'die Überschrift „Honig und Lager“ muss sichtbar sein');
    expect(find.text('Gläser und Material'), findsNothing,
        reason: 'zugeklappt darf kein Weg aus der Kategorie zu sehen sein');
  });

  testWidgets('die Überschrift antippen klappt auf', (tester) async {
    await zeige(tester);

    await tippeKopf(tester, honig);

    expect(find.text('Gläser und Material'), findsOneWidget,
        reason: 'nach dem Antippen muss der Weg „Gläser und Material“ '
            'erscheinen');
  });

  testWidgets('nochmal antippen klappt wieder zu', (tester) async {
    await zeige(tester);
    await tippeKopf(tester, honig);
    expect(find.text('Gläser und Material'), findsOneWidget);
    // Ein Mensch tippt nicht schneller, als das Merken dauert. Der zweite
    // Tipp soll auf den gemerkten Stand treffen, nicht auf den alten.
    await warteBis(
      tester,
      () => einstellungen.text(AppTexts.moreOpenGroups, '') ==
          ScreenGroups.honeyStock,
      'der Merkwert ist nach dem ersten Antippen nicht gesetzt',
    );

    await tippeKopf(tester, honig);

    expect(find.text('Gläser und Material'), findsNothing,
        reason: 'das zweite Antippen muss die Kategorie wieder schließen');
  });

  testWidgets('neben jeder Überschrift steht die Anzahl der Wege',
      (tester) async {
    await zeige(tester);

    for (final gruppe in [
      (ScreenGroups.honeyStock, honig),
      (ScreenGroups.bees, bienen),
      (ScreenGroups.paper, papier),
      (ScreenGroups.tools, werkzeug),
    ]) {
      final anzahl = ScreenPlaces.inGroup(gruppe.$1).length;
      expect(anzahl, greaterThan(0),
          reason: 'die Gruppe ${gruppe.$2} muss mindestens einen Weg haben');

      final zeile = kopf(gruppe.$2);
      expect(
        find.descendant(of: zeile, matching: find.text('$anzahl')),
        findsOneWidget,
        reason: 'neben „${gruppe.$2}“ muss die Zahl $anzahl stehen, auch '
            'zugeklappt',
      );
    }
  });

  testWidgets('das Zeichen wechselt zwischen zu und offen', (tester) async {
    await zeige(tester);
    final zeile = kopf(honig);

    expect(
      find.descendant(
          of: zeile, matching: find.byIcon(Icons.expand_more)),
      findsOneWidget,
      reason: 'zugeklappt muss der Pfeil nach unten zeigen',
    );

    await tippeKopf(tester, honig);

    expect(
      find.descendant(
          of: kopf(honig), matching: find.byIcon(Icons.expand_less)),
      findsOneWidget,
      reason: 'aufgeklappt muss der Pfeil nach oben zeigen',
    );
  });

  testWidgets('das Aufklappen wird gemerkt und beim Neuaufbau wieder offen',
      (tester) async {
    await zeige(tester);
    await tippeKopf(tester, honig);

    await warteBis(
      tester,
      () => einstellungen.text(AppTexts.moreOpenGroups, '') ==
          ScreenGroups.honeyStock,
      'der Merkwert ist nach dem Antippen nicht ${ScreenGroups.honeyStock}',
    );

    await oeffneNeu(tester);

    expect(find.text('Gläser und Material'), findsOneWidget,
        reason: 'nach dem Neuaufbau muss die gemerkte Gruppe offen stehen, '
            'sonst verliert der Imker seine Auswahl beim Verlassen');
  });

  testWidgets('eine gemerkte Gruppe geht schon offen auf', (tester) async {
    await zeige(tester, gemerkt: ScreenGroups.bees);

    expect(find.text(bienen), findsOneWidget);
    expect(find.text('Gläser und Material'), findsNothing,
        reason: 'nur die gemerkte Gruppe darf offen sein');
  });

  testWidgets('eine Gruppe aufklappen lässt die anderen zu', (tester) async {
    // Gemeint war nie, dass die anderen **zugeklappt werden** – sondern
    // dass sie zu **bleiben**. Wer „Bienen“ sucht, während „Honig und
    // Lager“ offen steht, soll nicht erst wieder zuklappen müssen.
    await zeige(tester, gemerkt: ScreenGroups.honeyStock);
    expect(find.text('Gläser und Material'), findsOneWidget);

    await tippeKopf(tester, bienen);

    expect(find.text('Orte pflegen'), findsOneWidget,
        reason: 'die angetippte Gruppe muss aufgehen');
    expect(find.text('Gläser und Material'), findsOneWidget,
        reason: 'die vorher offene Gruppe muss offen bleiben – sonst klappt '
            'einem beim Suchen ständig zu, was man gerade offen hatte');
    expect(find.text('Firmendaten'), findsNothing,
        reason: 'eine dritte, nie angetippte Gruppe bleibt zu');
  });

  testWidgets('zweimal schnell antippen klappt zu und bleibt zu',
      (tester) async {
    // Ohne Warten dazwischen, wie am Gerät mit zwei schnellen Tippern.
    // Früher baute das Umschalten auf dem **gemerkten** Text auf, und
    // gemerkt wird erst, wenn die Datenbank geschrieben hat: Der zweite
    // Tipp las dann noch den alten Stand und machte die Gruppe wieder auf.
    await zeige(tester);

    await tippeKopf(tester, honig);
    await tippeKopf(tester, honig);

    // Erst beide Schreibvorgänge durchlaufen lassen — sonst bleibt beim
    // Testende eine Uhr offen, die unter der gestellten Zeit nie abläuft.
    // Führt der zweite Tipp wieder zum Aufklappen, steht hier die Kennung
    // der Gruppe statt nichts, und das Warten läuft in sein `fail`.
    await warteBis(
      tester,
      () => einstellungen.text(AppTexts.moreOpenGroups, '').isEmpty,
      'der Merkwert steht nach zwei Tippern nicht wieder auf leer — der '
          'zweite Tipp hat die Gruppe wieder aufgeklappt',
    );

    expect(find.text('Gläser und Material'), findsNothing,
        reason: 'zweimal tippen schließt die Gruppe, auch wenn das Merken '
            'noch unterwegs ist');

    // Zwei Schreibvorgänge kurz hintereinander: Der zweite wartet in
    // sqflite auf das Schloss des ersten, und dieses Warten hängt an einer
    // Uhr von zehn Sekunden. Unter der gestellten Zeit läuft die nie ab —
    // am Testende stünde sie noch offen und das Gerüst bricht ab. Also
    // einmal darüber hinwegdrehen.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(seconds: 11));
    }
  });
}
