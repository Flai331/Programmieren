import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/tapo_klap.dart';
import 'package:beebrain/services/tapo_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_tapo.dart';

/// Die Wärmeschrank-Uhr am Eimer, mit und ohne Stecker.
///
/// Der Beweis dieser Stufe steht in zwei Sätzen: **Ohne** eingerichteten
/// Stecker sieht die Karte aus wie vorher und greift nicht ins Netz. **Mit**
/// eingerichtetem, aber nicht erreichbarem Stecker läuft die Uhr trotzdem –
/// der Stecker ist eine Zugabe, kein Tor – und die Rückmeldung sagt, was
/// nicht ging.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final tapo = TapoService();
  final schluessel = GlobalKey<NavigatorState>();

  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 14));
    addTearDown(() async {
      tapo.clientFactory = null;
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      HoneyWarmer.useDefaults();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();

    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 7, 14, 18),
    ));
    return db;
  }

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

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 2200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Honiglager')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => const HoneyBucketScreen(bucketId: 'b1'),
    ));
    await wartenAuf(tester, find.textContaining('Timer starten'),
        warum: 'der Knopf für die Uhr');
  }

  /// Startet die Uhr und wartet, bis die Karte steht.
  Future<void> starten(WidgetTester tester) async {
    final knopf = find.textContaining('Timer starten');
    await tester.ensureVisible(knopf);
    await tester.pump();
    await tester.tap(knopf);
    await wartenAuf(tester, find.text('Im Wärmeschrank'),
        warum: 'die laufende Uhr');
  }

  testWidgets('ohne Stecker bleibt alles, wie es war', (tester) async {
    await tester.runAsync(seede);
    var gefragt = false;
    tapo.clientFactory = (host, zugang) {
      gefragt = true;
      return FakeTapoKlap(host: host, credentials: zugang);
    };

    await oeffne(tester);
    expect(find.text('Timer starten · 48 h'), findsOneWidget,
        reason: 'kein „· Schrank ein", wenn kein Stecker eingerichtet ist');

    await starten(tester);

    expect(find.textContaining('Schrank:'), findsNothing);
    expect(find.textContaining('Schrank ein'), findsNothing);
    expect(gefragt, isFalse,
        reason: 'ohne eingerichteten Stecker kein einziger Netzaufruf');
  });

  testWidgets('mit Stecker: Uhr läuft auch, wenn er nicht antwortet',
      (tester) async {
    await tester.runAsync(seede);
    await tester.runAsync(() => tapo.save(
        host: '192.168.1.42', mail: 'imker@example.org', password: 'geheim'));
    tapo.clientFactory = (host, zugang) => FakeTapoKlap(
        host: host,
        credentials: zugang,
        fehler: TapoFailure.nichtErreichbar);

    await oeffne(tester);
    expect(find.text('Timer starten · 48 h · Schrank ein'), findsOneWidget);

    await starten(tester);

    // Die Uhr steht im Verlauf – der Stecker hat sie nicht aufgehalten.
    expect(find.textContaining('seit'), findsWidgets);
    // Und die Rückmeldung sagt, was nicht ging, mit der Adresse darin.
    expect(find.textContaining('Schrank nicht geschaltet'), findsOneWidget);
    expect(find.textContaining('192.168.1.42'), findsOneWidget);
    // Kein Zustand, also keine Zeile und keine Warnung: kein Befund ist
    // kein Befund.
    expect(find.textContaining('Schrank: '), findsNothing);
  });

  testWidgets('mit Stecker: ein und mit eigener Abschaltung', (tester) async {
    await tester.runAsync(seede);
    await tester.runAsync(() => tapo.save(
        host: '192.168.1.42', mail: 'imker@example.org', password: 'geheim'));
    final stecker = FakeTapoKlap(
      host: '192.168.1.42',
      credentials:
          TapoCredentials.derive(mail: 'imker@example.org', password: 'x'),
    );
    tapo.clientFactory = (host, zugang) => stecker;

    await oeffne(tester);
    await starten(tester);

    expect(stecker.an, isTrue, reason: 'der Schrank läuft');
    expect(stecker.regeln.single['delay'], 48 * 3600,
        reason: 'die Abschaltzeit steht im Gerät, nicht nur in der App');
    expect(find.textContaining('er schaltet sich'), findsOneWidget);
    await wartenAuf(tester, find.textContaining('Schrank: an'),
        warum: 'die Zeile mit dem echten Zustand');
  });

  testWidgets('der Schrank ist aus, obwohl die Uhr läuft – in Rot',
      (tester) async {
    // Der Fall, den sonst niemand melden kann: Die Tapo-App meldet, dass der
    // Stecker angeht. Dass er aus ist, während der Honig halbflüssig
    // drinsteht, weiß nur BeeBrain.
    await tester.runAsync(seede);
    await tester.runAsync(() => tapo.save(
        host: '192.168.1.42', mail: 'imker@example.org', password: 'geheim'));
    tapo.clientFactory = (host, zugang) => FakeTapoKlap(
        host: host, credentials: zugang, an: false, schluckt: true);

    await oeffne(tester);
    await starten(tester);

    await wartenAuf(tester, find.textContaining('Der Schrank ist aus'),
        warum: 'die Warnung, die es sonst nirgends gibt');
    expect(find.textContaining('müsste noch'), findsOneWidget);
    // Eingeschaltet wurde er, aber ohne Abschaltung – und das steht da.
    expect(find.textContaining('aber er schaltet sich nicht selbst ab'),
        findsOneWidget);
  });
}
