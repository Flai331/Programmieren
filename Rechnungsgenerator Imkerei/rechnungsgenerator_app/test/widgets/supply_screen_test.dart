import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/supply_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/utils/db_read_issues.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// Der Bildschirm „Futter und Einkauf“ – was dasteht und was passiert, wenn
/// man tippt.
///
/// Gerechnet wird in [FeedNeed], [FeedPlan] und [SupplyForecast]; die Regeln
/// dort prüft ihr eigener Test. Der Dienst [SupplyService] ist in
/// `test/services/supply_service_test.dart` geprüft und wird hier nicht
/// noch einmal geprüft. Geprüft wird die Oberfläche auf den Zahlen, die er
/// liefert.
///
/// Alle Zahlen unten sind aus dem Code nachgerechnet, nicht geschätzt. Der
/// Hauptfall: fünf aktive Völker (das sechste ist abgegeben und zählt nicht),
/// Ziel 20 kg. Alpha fehlen 5 kg, Beta 2 kg, Delta 1 kg – zusammen 8 kg.
/// Gamma ist am Ziel, Epsilon ist nicht gewogen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  const uuid = Uuid();
  final jetzt = DateTime(2026, 8, 1, 10);

  setUp(() {
    HiveTargetWeights.useDefaults();
    FeedYield.useDefaults();
  });

  tearDown(() {
    HiveTargetWeights.useDefaults();
    FeedYield.useDefaults();
  });

  /// Ein frisches Schema in einer Datenbank im Speicher.
  Future<void> schema() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  /// Ein Volk anlegen, optional mit einer Wiegung über [kg].
  Future<HiveModel> einVolk({
    required int nummer,
    required String name,
    String? standort,
    String? art,
    String status = 'aktiv',
    double? kg,
  }) async {
    final volk = HiveModel(
      id: uuid.v4(),
      number: nummer,
      name: name,
      kind: art,
      qrId: 'qr-$nummer',
      location: standort,
      status: status,
      createdAt: jetzt,
    );
    await datenbank.insertHive(volk);
    if (kg != null) {
      await datenbank.insertHiveAction(
        HiveActionModel(
          id: uuid.v4(),
          hiveId: volk.id,
          date: DateTime(2026, 7, 1),
          type: HiveActionTypes.weighing,
          amount: kg,
          unit: 'kg',
          createdAt: jetzt,
        ),
      );
    }
    return volk;
  }

  Future<StockItemModel> einPosten({
    required String name,
    required String unit,
    double? preis,
  }) async {
    final posten = StockItemModel(
      id: uuid.v4(),
      name: name,
      category: StockCategories.other,
      unit: unit,
      pricePerUnit: preis,
      createdAt: jetzt,
    );
    await datenbank.insertStockItem(posten);
    return posten;
  }

  /// Eine Buchung. Abgänge sind negativ – so, wie der Dienst sie liest.
  Future<void> bucheN(
    StockItemModel posten,
    double menge,
    DateTime tag,
    String grund,
  ) async {
    await datenbank.insertStockMovement(
      StockMovementModel(
        id: uuid.v4(),
        itemId: posten.id,
        date: tag,
        quantity: menge,
        reason: grund,
        createdAt: tag,
      ),
    );
  }

  /// Der Hauptfall für den Reiter Futterbedarf.
  Future<void> hauptfall() async {
    HiveTargetWeights.apply('20');
    await einVolk(nummer: 1, name: 'Alpha', standort: 'Hausstand', kg: 15);
    await einVolk(nummer: 2, name: 'Beta', standort: 'Hausstand', kg: 18);
    await einVolk(nummer: 3, name: 'Gamma', standort: 'Waldstand', kg: 20);
    await einVolk(nummer: 4, name: 'Delta', kg: 19);
    await einVolk(nummer: 5, name: 'Epsilon', standort: 'Waldstand');
    await einVolk(
      nummer: 6,
      name: 'Zeta',
      standort: 'Hausstand',
      status: 'abgegeben',
      kg: 5,
    );
  }

  /// Der Fall für die Einkaufsliste: zwei aktive Völker, Zucker und Gläser.
  ///
  /// Zucker: Verbrauch 2026 18 kg, also 9 kg je Volk; Bestand 6 kg; Preis
  /// 2,50 € je kg. Gläser: Verbrauch 2026 4 Stk, also 2 je Volk; Bestand
  /// 10 Stk, reicht für zwei Völker.
  Future<void> listenfall({
    bool mitGlas = true,
    bool mitJahr2025 = false,
  }) async {
    await einVolk(nummer: 1, name: 'Eins');
    await einVolk(nummer: 2, name: 'Zwei');
    final zucker = await einPosten(name: 'Zucker', unit: 'kg', preis: 2.5);
    if (mitJahr2025) {
      await bucheN(zucker, 10, DateTime(2025, 1, 5), StockReasons.purchase);
      await bucheN(zucker, -10, DateTime(2025, 4, 1), StockReasons.consumption);
    }
    await bucheN(zucker, 24, DateTime(2026, 1, 5), StockReasons.purchase);
    await bucheN(zucker, -18, DateTime(2026, 3, 10), StockReasons.consumption);
    if (mitGlas) {
      final glas = await einPosten(name: 'Glas 500 g', unit: 'Stk');
      await bucheN(glas, 14, DateTime(2026, 1, 5), StockReasons.purchase);
      await bucheN(glas, -4, DateTime(2026, 3, 10), StockReasons.consumption);
    }
  }

  /// Den Bildschirm aufbauen, ohne auf die Zahlen zu warten.
  Future<void> zeige(
    WidgetTester tester,
    Future<void> Function() fuellen,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await schema();
      await fuellen();
    });
    await tester.pumpWidget(const MaterialApp(home: SupplyScreen()));
  }

  /// Wie [wartenAuf], nur mit einer Bedingung statt eines Finders.
  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() bedingung, {
    required String warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      if (bedingung()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('nicht eingetreten: $warum');
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    await wartenBis(
      tester,
      () => finder.evaluate().isNotEmpty,
      warum: warum ?? finder.toString(),
    );
  }

  /// Den Bildschirm aufmachen und abwarten, bis die Zahlen da sind.
  Future<void> bereit(
    WidgetTester tester,
    Future<void> Function() fuellen,
  ) async {
    await zeige(tester, fuellen);
    await wartenBis(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      warum: 'der Fortschrittskreis verschwindet',
    );
  }

  Future<void> durchlaufen(WidgetTester tester, [int runden = 20]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Auf den Reiter „Einkaufsliste“ wechseln.
  Future<void> zurListe(WidgetTester tester) async {
    await tippe(tester, find.text('Einkaufsliste'));
  }

  /// Ein Wert ins Feld „Völker geplant“ und Enter drücken.
  Future<void> planeVoelker(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextFormField), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  // ══ Laden und Reiter ═══════════════════════════════════════════

  testWidgets(
    'beim Laden steht ein Fortschrittskreis, bevor die Zahlen da sind',
    (tester) async {
      await zeige(tester, hauptfall);

      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
        reason:
            'solange die Zahlen aus der Datenbank kommen, darf nichts '
            'Leeres oder Altes stehen',
      );
      await wartenBis(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        warum: 'der Fortschrittskreis verschwindet nach dem Laden',
      );
    },
  );

  testWidgets('es gibt genau zwei Reiter: Futterbedarf und Einkaufsliste', (
    tester,
  ) async {
    await bereit(tester, hauptfall);

    expect(
      find.text('Futterbedarf'),
      findsOneWidget,
      reason: 'der erste Reiter beantwortet die Frage nach dem Futter',
    );
    expect(
      find.text('Einkaufsliste'),
      findsOneWidget,
      reason: 'der zweite Reiter beantwortet die Frage nach dem Einkauf',
    );
    expect(
      find.byType(Tab),
      findsNWidgets(2),
      reason: 'mehr oder weniger Reiter würde die Gliederung verschieben',
    );
  });

  testWidgets(
    'eine kaputte Datenbank wird vermerkt, nicht als Fehlerseite gezeigt',
    (tester) async {
      // Eine Datenbank ohne Schema: Jede Abfrage läuft in einen Fehler.
      //
      // Erwartet wird hier **nicht** die Fehlerseite des Bildschirms. Das
      // Lesen fängt jeden Fehler selbst ab, vermerkt ihn in der
      // Fehlerliste und gibt eine leere Liste zurück – so ist es seit
      // dem Umbau der Lesefehler gewollt. Der Bildschirm sieht darum
      // keinen Fehler, sondern keine Völker. Geprüft wird, dass der
      // Fehlschlag trotzdem **irgendwo** steht und nicht spurlos
      // verschwindet.
      DbReadIssues.clear();
      addTearDown(DbReadIssues.clear);

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(800, 1600);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.runAsync(() async {
        final db = await databaseFactory.openDatabase(
          inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1),
        );
        addTearDown(() async {
          datenbank.databaseForTests = null;
          await db.close();
        });
        datenbank.databaseForTests = db;
      });
      await tester.pumpWidget(const MaterialApp(home: SupplyScreen()));
      await wartenBis(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        warum: 'der Fortschrittskreis verschwindet',
      );

      expect(
        DbReadIssues.all.any((i) => i.table == 'hives'),
        isTrue,
        reason:
            'ein Lesefehler muss in der Fehlerliste stehen – sonst sähe '
            'eine kaputte Datenbank genauso aus wie ein leerer Betrieb, '
            'und niemand erführe davon',
      );
      expect(
        find.text('Die Zahlen konnten nicht geladen werden.'),
        findsNothing,
        reason:
            'die Fehlerseite des Bildschirms fängt nur, was das Lesen '
            'nicht schon selbst abgefangen hat – sie bleibt der Notnagel '
            'für einen Fehler beim Rechnen',
      );
    },
  );

  // ══ Reiter Futterbedarf ════════════════════════════════════════

  testWidgets(
    'ohne aktive Völker steht „Noch keine Völker“ und keine Null-Zahl',
    (tester) async {
      await bereit(tester, () async {
        await einVolk(nummer: 1, name: 'Alt', status: 'abgegeben', kg: 10);
      });

      expect(find.text('Noch keine Völker'), findsOneWidget);
      expect(
        find.textContaining('aus den Wiegungen der Völker'),
        findsOneWidget,
        reason:
            'der Satz sagt, woraus die Zahl entsteht, damit der Imker '
            'weiß, was er tun muss',
      );
      expect(
        find.text('brauchen Futter'),
        findsNothing,
        reason:
            'ohne Völker dürfen die Kopfzahlen gar nicht erst stehen – '
            'sonst sähe „0“ nach einer guten Nachricht aus',
      );
      expect(find.text('0'), findsNothing);
    },
  );

  testWidgets(
    'die Kopfkarte zeigt Völker, brauchen Futter und am Ziel nebeneinander',
    (tester) async {
      await bereit(tester, hauptfall);

      expect(find.text('Völker'), findsOneWidget);
      expect(find.text('brauchen Futter'), findsOneWidget);
      expect(find.text('am Ziel'), findsOneWidget);

      expect(
        find.text('5'),
        findsOneWidget,
        reason: 'fünf aktive Völker – das abgegebene zählt nicht mit',
      );
      expect(
        find.text('3'),
        findsOneWidget,
        reason: 'Alpha, Beta und Delta brauchen Futter',
      );
      expect(find.text('1'), findsOneWidget, reason: 'nur Gamma ist am Ziel');

      final links = tester.getTopLeft(find.text('Völker')).dx;
      final mitte = tester.getTopLeft(find.text('brauchen Futter')).dx;
      final rechts = tester.getTopLeft(find.text('am Ziel')).dx;
      expect(
        links < mitte && mitte < rechts,
        isTrue,
        reason: 'die drei Kopfzahlen stehen nebeneinander, nicht untereinander',
      );
      expect(
        tester.getTopLeft(find.text('5')).dx,
        closeTo(links, 0.5),
        reason: 'die Zahl steht unter ihrer Überschrift',
      );
    },
  );

  testWidgets('fehlt Gewicht, steht „Es fehlen N kg Gewicht“', (tester) async {
    await bereit(tester, hauptfall);

    expect(
      find.text('Es fehlen 8 kg Gewicht'),
      findsOneWidget,
      reason: '5 + 2 + 1 kg fehlen den drei Völkern zusammen',
    );
  });

  testWidgets(
    'ohne Futterausbeute steht der Hinweis, wo sie steht, und keine Kilo-Futter-Zahl',
    (tester) async {
      await bereit(tester, hauptfall);

      expect(
        find.textContaining('Futterausbeute'),
        findsOneWidget,
        reason: 'der Hinweis nennt den Ort, an dem die Zahl eingetragen wird',
      );
      expect(
        find.textContaining('Dafür etwa'),
        findsNothing,
        reason:
            'ohne Verhältnis ist Futter eine Erfindung – die Zahl bliebe '
            'Gewicht',
      );
    },
  );

  testWidgets(
    'mit Futterausbeute steht „Dafür etwa M kg Futter“ und kein Hinweis mehr',
    (tester) async {
      FeedYield.apply('0,5');
      await bereit(tester, hauptfall);

      expect(
        find.text('Dafür etwa 16 kg Futter'),
        findsOneWidget,
        reason: '8 kg Gewicht bei einem Verhältnis von 0,5 sind 16 kg Futter',
      );
      expect(
        find.textContaining('Futterausbeute'),
        findsNothing,
        reason:
            'der Hinweis erklärt eine fehlende Zahl – steht die Zahl da, '
            'wäre er falsch',
      );
    },
  );

  testWidgets('sind alle Völker am Ziel, steht „Alle Völker sind am Ziel.“', (
    tester,
  ) async {
    HiveTargetWeights.apply('20');
    await bereit(tester, () async {
      await einVolk(nummer: 1, name: 'Eins', kg: 20);
      await einVolk(nummer: 2, name: 'Zwei', kg: 25);
    });

    expect(find.text('Alle Völker sind am Ziel.'), findsOneWidget);
    expect(
      find.textContaining('Es fehlen'),
      findsNothing,
      reason:
          'wer am Ziel ist, fehlt nichts – ein „Es fehlen 0 kg“ wäre '
          'Unsinn',
    );
    expect(
      find.text('2'),
      findsNWidgets(2),
      reason:
          'zwei Völker, und beide sind am Ziel – die Zahl steht zweimal, '
          'bei „Völker“ und bei „am Ziel“',
    );
    expect(
      tester.getTopLeft(find.text('2').last).dx,
      closeTo(tester.getTopLeft(find.text('am Ziel')).dx, 0.5),
      reason: 'die letzte Zwei steht unter „am Ziel“',
    );
  });

  testWidgets(
    'ist nichts gewogen, steht „Noch keine Zahl – es ist nichts gewogen.“',
    (tester) async {
      HiveTargetWeights.apply('20');
      await bereit(tester, () async {
        await einVolk(nummer: 1, name: 'Eins');
        await einVolk(nummer: 2, name: 'Zwei');
      });

      expect(
        find.text('Noch keine Zahl – es ist nichts gewogen.'),
        findsOneWidget,
        reason:
            'ohne eine Wiegung ist die Summe nicht null, sondern unbekannt – '
            'und das muss dastehen, sonst sieht „nichts zu tun“ aus',
      );
      expect(
        find.text('Alle Völker sind am Ziel.'),
        findsNothing,
        reason:
            'ein ungewogenes Volk ist nicht am Ziel – die beiden Sätze '
            'dürfen sich nicht vertauschen',
      );
    },
  );

  testWidgets(
    'ohne Stand gruppiert: je Stand die Summe, Völker ohne Bedarf fehlen',
    (tester) async {
      await bereit(tester, hauptfall);

      expect(
        find.text('Hausstand'),
        findsOneWidget,
        reason: 'Alpha und Beta brauchen beide Futter',
      );
      expect(
        find.text('Zusammen 7 kg'),
        findsOneWidget,
        reason: 'Alpha 5 kg und Beta 2 kg – der Stand zählt nur seine Völker',
      );
      expect(
        find.text('Zusammen 1 kg'),
        findsOneWidget,
        reason: 'Delta ohne Stand, 1 kg',
      );
      expect(
        find.text('Waldstand'),
        findsNothing,
        reason:
            'an Waldstand braucht kein Volk Futter – so ein Stand erscheint '
            'nicht in der Liste',
      );
      expect(
        find.text('#3 · Gamma'),
        findsNothing,
        reason:
            'Gamma ist am Ziel und darf in der Liste nicht als Bedarf stehen',
      );
    },
  );

  testWidgets('ein Volk ohne Stand steht unter „Ohne Stand“', (tester) async {
    await bereit(tester, hauptfall);

    expect(find.text('Ohne Stand'), findsOneWidget);
    expect(
      find.text('#4 · Delta'),
      findsOneWidget,
      reason: 'Delta hat keinen Stand und braucht trotzdem Futter',
    );
  });

  testWidgets('Völker ohne Zahl stehen unter „Ohne Zahl“ mit dem Grund', (
    tester,
  ) async {
    await bereit(tester, hauptfall);

    expect(
      find.text('Ohne Zahl (1)'),
      findsOneWidget,
      reason:
          'Epsilon wird gezählt und benannt, nicht stillschweigend '
          'weggelassen',
    );
    expect(find.text('#5 · Epsilon'), findsOneWidget);
    expect(
      find.text('noch nicht gewogen'),
      findsOneWidget,
      reason: 'Epsilon hat ein Ziel, aber keine Wiegung – das ist der Grund',
    );
  });

  testWidgets(
    'bei fehlendem Ziel und fehlender Wiegung stehen beide Gründe dabei',
    (tester) async {
      HiveTargetWeights.apply('Ableger:12');
      await bereit(tester, () async {
        await einVolk(nummer: 1, name: 'Ableg', art: 'Ableger', kg: 10);
        await einVolk(nummer: 2, name: 'Wabe', art: 'Wirtschaftsvolk', kg: 10);
        await einVolk(nummer: 3, name: 'Nix', art: null);
      });

      expect(
        find.text('Ohne Zahl (2)'),
        findsOneWidget,
        reason: 'Wabe hat keine Zielgewicht-Zahl, Nix weder Ziel noch Wiegung',
      );
      expect(find.text('#2 · Wabe'), findsOneWidget);
      expect(
        find.text('kein Zielgewicht'),
        findsOneWidget,
        reason: 'Wabe ist gewogen, es fehlt nur das Ziel',
      );
      expect(
        find.text('noch nicht gewogen · kein Zielgewicht'),
        findsOneWidget,
        reason: 'Nix fehlen beide Zahlen, und beide Gründe müssen dastehen',
      );
      expect(
        find.text('2 kg'),
        findsOneWidget,
        reason: 'Ableg hat Ziel 12 und 10 kg gewogen, also 2 kg Bedarf',
      );
    },
  );

  // ══ Reiter Einkaufsliste ═══════════════════════════════════════

  testWidgets(
    'ohne Verbrauch steht „Noch kein Verbrauch“ mit dem erklärenden Satz',
    (tester) async {
      await bereit(tester, () async {
        await einVolk(nummer: 1, name: 'Eins');
      });
      await zurListe(tester);

      expect(find.text('Noch kein Verbrauch'), findsOneWidget);
      expect(
        find.textContaining('rechnet aus dem, was in einem Jahr verbraucht'),
        findsOneWidget,
        reason: 'der Satz sagt, woraus die Liste gerechnet wird',
      );
      expect(
        find.textContaining('nachkaufen'),
        findsNothing,
        reason: 'ohne Verbrauch gibt es keinen Bedarf, also auch keine Zahl',
      );
    },
  );

  testWidgets('Posten zum Kaufen: „N Posten nachkaufen“ und die Kostenzeile', (
    tester,
  ) async {
    await bereit(tester, listenfall);
    await zurListe(tester);

    expect(
      find.text('1 Posten nachkaufen'),
      findsOneWidget,
      reason: 'nur Zucker fehlt; die Gläser reichen',
    );
    expect(
      find.textContaining('Zusammen 30,00'),
      findsOneWidget,
      reason: '12 kg fehlen zu 2,50 € je kg sind 30,00 €',
    );
  });

  testWidgets('steht nichts zum Kaufen an, steht „Es reicht alles.“', (
    tester,
  ) async {
    await bereit(tester, () async {
      await einVolk(nummer: 1, name: 'Eins');
      await einVolk(nummer: 2, name: 'Zwei');
      final glas = await einPosten(name: 'Glas 500 g', unit: 'Stk');
      await bucheN(glas, 14, DateTime(2026, 1, 5), StockReasons.purchase);
      await bucheN(glas, -4, DateTime(2026, 3, 10), StockReasons.consumption);
    });
    await zurListe(tester);

    expect(find.text('Es reicht alles.'), findsOneWidget);
    expect(
      find.textContaining('nachkaufen'),
      findsNothing,
      reason:
          'ein „0 Posten nachkaufen“ wäre dieselbe Auskunft, schlechter '
          'formuliert',
    );
    expect(
      find.textContaining('Zusammen'),
      findsNothing,
      reason: 'ohne Kauf gibt es keine Summe, die dastehen müsste',
    );
  });

  testWidgets(
    'eine Zeile zeigt Name, Basis und Zeile – rechts nur bei Bedarf',
    (tester) async {
      await bereit(tester, listenfall);
      await zurListe(tester);

      final zucker = find.ancestor(
        of: find.text('Zucker'),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(
          of: zucker,
          matching: find.text('18 kg · 9 kg je Volk'),
        ),
        findsOneWidget,
        reason: 'die Basis zeigt den Verbrauch und den Verbrauch je Volk',
      );
      expect(
        find.descendant(
          of: zucker,
          matching: find.text('Brauchen 18 kg · 6 kg da · 12 kg kaufen'),
        ),
        findsOneWidget,
        reason: '18 kg brauchen, 6 kg da, 12 kg zu kaufen',
      );
      expect(
        find.descendant(of: zucker, matching: find.text('12 kg')),
        findsOneWidget,
        reason: 'rechts steht die Menge, die gekauft werden muss',
      );
      expect(
        find.descendant(of: zucker, matching: find.textContaining('30,00')),
        findsOneWidget,
        reason: 'und daneben, was sie kostet',
      );

      final glas = find.ancestor(
        of: find.text('Glas 500 g'),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: glas, matching: find.byType(Text)),
        findsNWidgets(3),
        reason:
            'ein Posten, der reicht, hat nur Name, Basis und Zeile – '
            'rechts darf nichts stehen, auch keine „0 Stk“',
      );
      expect(
        find.descendant(
          of: glas,
          matching: find.text('Brauchen 4 Stk · 10 Stk da · reicht'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Völker geplant: Null und Text werden abgewiesen, eine Zahl lädt neu',
    (tester) async {
      await bereit(tester, listenfall);
      await zurListe(tester);
      expect(
        find.text('Aus 2026 · 2 Völker heute · geplant 2'),
        findsOneWidget,
        reason: 'ohne Eingabe gilt die heutige Völkerzahl',
      );

      await planeVoelker(tester, '0');
      await durchlaufen(tester);
      expect(
        find.text('Aus 2026 · 2 Völker heute · geplant 2'),
        findsOneWidget,
        reason:
            'null Völker sind ein Tippfehler – die Kopfzeile bleibt bei der '
            'alten Zahl',
      );
      expect(
        find.text('1 Posten nachkaufen'),
        findsOneWidget,
        reason: 'abgewiesen heißt: die Liste bleibt, wie sie war',
      );

      await planeVoelker(tester, 'viele');
      await durchlaufen(tester);
      expect(
        find.text('Aus 2026 · 2 Völker heute · geplant 2'),
        findsOneWidget,
        reason: 'Text ist keine Völkerzahl und wird genauso abgewiesen',
      );

      await planeVoelker(tester, '20');
      await wartenAuf(
        tester,
        find.text('Aus 2026 · 2 Völker heute · geplant 20'),
        warum: 'die Kopfzeile mit der neuen Völkerzahl',
      );
      expect(
        find.text('Brauchen 180 kg · 6 kg da · 174 kg kaufen'),
        findsOneWidget,
        reason: '9 kg je Volk mal 20 Völker sind 180 kg',
      );
      expect(
        find.text('2 Posten nachkaufen'),
        findsOneWidget,
        reason: 'bei zwanzig Völkern reichen auch die Gläser nicht mehr',
      );
    },
  );

  testWidgets(
    'Jahr-Auswahl: mit zwei Jahren stehen beide zur Wahl, ein anderes lädt neu',
    (tester) async {
      await bereit(tester, () => listenfall(mitJahr2025: true));
      await zurListe(tester);
      expect(
        find.text('Aus 2026 · 2 Völker heute · geplant 2'),
        findsOneWidget,
        reason: 'das jüngste Jahr liegt zugrunde',
      );

      await tippe(tester, find.byType(DropdownButtonFormField<int>));
      expect(
        find.text('2025'),
        findsOneWidget,
        reason: 'das ältere Jahr muss zur Wahl stehen',
      );
      expect(
        find.text('2026'),
        findsWidgets,
        reason: 'das jüngere Jahr steht in der Auswahl',
      );

      await tester.tap(find.text('2025').last);
      await tester.pump();
      await wartenAuf(
        tester,
        find.text('Aus 2025 · 2 Völker heute · geplant 2'),
        warum: 'die Kopfzeile mit dem gewählten Jahr',
      );
      expect(
        find.text('Brauchen 10 kg · 6 kg da · 4 kg kaufen'),
        findsOneWidget,
        reason:
            '2025 sind 10 kg verbraucht, bei zwei Völkern je 5 kg; 6 kg '
            'liegen da',
      );
    },
  );

  testWidgets(
    'die Einkaufsliste zeigt nur, was 2026 verbraucht wurde, wenn 2026 gewählt ist',
    (tester) async {
      await bereit(tester, () => listenfall(mitJahr2025: true));
      await zurListe(tester);

      expect(
        find.text('Brauchen 18 kg · 6 kg da · 12 kg kaufen'),
        findsOneWidget,
        reason: 'das Basisjahr 2026 liefert 18 kg Verbrauch',
      );
      expect(
        find.text('Brauchen 10 kg · 6 kg da · 4 kg kaufen'),
        findsNothing,
        reason: 'die Zahlen von 2025 dürfen nicht neben denen von 2026 stehen',
      );
    },
  );
}
