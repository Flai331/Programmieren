import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/stock_service.dart';

HiveModel _hive(String id, {int? number, String status = 'aktiv'}) =>
    HiveModel(
      id: id,
      number: number,
      qrId: 'qr-$id',
      status: status,
      createdAt: DateTime(2026, 1, 1),
    );

HiveActionModel _action({
  required String hiveId,
  required DateTime date,
  required String type,
  String? seasonTask,
}) =>
    HiveActionModel(
      id: 'a-$hiveId-$seasonTask-${date.millisecondsSinceEpoch}',
      hiveId: hiveId,
      date: date,
      type: type,
      seasonTask: seasonTask,
      createdAt: date,
    );

StockItemModel _item({
  required String name,
  String unit = 'Stk',
  double? minQuantity,
}) =>
    StockItemModel(
      id: 'i-$name',
      name: name,
      category: StockCategories.other,
      unit: unit,
      minQuantity: minQuantity,
      createdAt: DateTime(2026, 3, 1),
    );

/// Die Frühjahrsgruppe zum Stand im April.
SeasonBundleStatus _fruehjahr({
  required List<HiveModel> hives,
  List<HiveActionModel> actions = const [],
  DateTime? reference,
}) {
  final alle = SeasonService.buildStatuses(
    hives: hives,
    actions: actions,
    reference: reference ?? DateTime(2026, 4, 15),
  );
  return SeasonService.buildBundles(alle)
      .firstWhere((g) => g.bundle.id == 'fruehjahr');
}

PackListEntry _entry(List<PackListEntry> liste, String name) =>
    liste.firstWhere((e) => e.label == name);

void main() {
  group('SeasonBundleCatalog', () {
    test('jede Gruppe ist auflösbar und hat Aufgaben', () {
      for (final b in SeasonBundleCatalog.bundles) {
        expect(SeasonBundleCatalog.byId(b.id), same(b));
        expect(b.title, isNotEmpty);
        expect(b.description, isNotEmpty);
        expect(b.taskIds, isNotEmpty);
        expect(b.tasks.length, b.taskIds.length,
            reason: 'jede Id der Gruppe ${b.id} muss im Katalog stehen');
      }
    });

    test('Gruppen-Ids sind eindeutig', () {
      final ids = SeasonBundleCatalog.bundles.map((b) => b.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('byId kennt nichts Erfundenes', () {
      expect(SeasonBundleCatalog.byId('gibtsnicht'), isNull);
    });

    test('eine unbekannte Id fällt heraus statt zu werfen', () {
      const g = SeasonBundle(
        id: 'x',
        title: 'Test',
        description: 'Test',
        taskIds: ['auswinterung', 'gibtsnicht', 'honigraum'],
      );
      expect(g.tasks.map((t) => t.id), ['auswinterung', 'honigraum']);
    });

    test('coversMonth: irgendeine Aufgabe genügt', () {
      final g = SeasonBundleCatalog.byId('fruehjahr')!;
      // Auswinterung 3–4, Wabentausch und Schiede 3–5, Honigraum 4–5.
      expect(g.coversMonth(2), isFalse);
      expect(g.coversMonth(3), isTrue);
      expect(g.coversMonth(5), isTrue);
      expect(g.coversMonth(6), isFalse);
    });

    test('monthsCovered ist die Vereinigung der Fenster', () {
      expect(SeasonBundleCatalog.byId('fruehjahr')!.monthsCovered, [3, 4, 5]);
    });

    test('monthsCovered reicht bis Dezember und über den Jahreswechsel', () {
      const g = SeasonBundle(
        id: 'x',
        title: 'Test',
        description: 'Test',
        taskIds: ['restentmilbung'], // Dezember–Januar
      );
      expect(g.monthsCovered, [1, 12]);
      expect(g.coversMonth(12), isTrue);
    });

    test('ohne Aufgaben deckt die Gruppe keinen Monat', () {
      const leer = SeasonBundle(
        id: 'x',
        title: 'Test',
        description: 'Test',
        taskIds: [],
      );
      expect(leer.monthsCovered, isEmpty);
      expect(leer.coversMonth(4), isFalse);
    });
  });

  group('Fortschritt zählt Handgriffe, nicht Völker', () {
    test('ohne Maßnahmen ist alles offen', () {
      final g = _fruehjahr(hives: [_hive('h1'), _hive('h2')]);
      expect(g.tasks.length, 4);
      expect(g.hiveCount, 2);
      expect(g.total, 8); // 4 Arbeiten × 2 Völker
      expect(g.doneCount, 0);
      expect(g.openCount, 8);
      expect(g.progress, 0);
      expect(g.isComplete, isFalse);
      expect(g.isDue, isTrue);
    });

    test('eine erledigte Arbeit an einem Volk ist ein Handgriff', () {
      final g = _fruehjahr(
        hives: [_hive('h1'), _hive('h2')],
        actions: [
          _action(
            hiveId: 'h1',
            date: DateTime(2026, 4, 2),
            type: HiveActionTypes.inspection,
            seasonTask: 'auswinterung',
          ),
        ],
      );
      expect(g.doneCount, 1);
      expect(g.openCount, 7);
      expect(g.progress, closeTo(1 / 8, 0.0001));
    });

    test('alles erledigt ⇒ abgeschlossen', () {
      final g = _fruehjahr(
        hives: [_hive('h1')],
        actions: [
          for (final id in ['auswinterung', 'wabentausch', 'schiede',
            'honigraum'])
            _action(
              hiveId: 'h1',
              date: DateTime(2026, 4, 2),
              type: HiveActionTypes.other,
              seasonTask: id,
            ),
        ],
      );
      expect(g.openCount, 0);
      expect(g.isComplete, isTrue);
      expect(g.progress, 1);
      expect(g.openHives, isEmpty);
    });

    test('ohne Völker ist nichts abgeschlossen', () {
      final g = _fruehjahr(hives: const []);
      expect(g.hiveCount, 0);
      expect(g.total, 0);
      expect(g.progress, 0);
      expect(g.isComplete, isFalse);
    });

    test('ohne Aufgaben gibt es keine Handgriffe', () {
      const g = SeasonBundleStatus(
        bundle: SeasonBundle(
            id: 'x', title: 'T', description: 'T', taskIds: []),
        tasks: [],
      );
      expect(g.hiveCount, 0);
      expect(g.total, 0);
      expect(g.isDue, isFalse);
      expect(g.packList, isEmpty);
      expect(g.openHives, isEmpty);
    });
  });

  group('Offene Völker', () {
    test('wer am meisten vor sich hat, steht oben', () {
      final g = _fruehjahr(
        hives: [
          _hive('h1', number: 1),
          _hive('h2', number: 2),
          _hive('h3', number: 3),
        ],
        actions: [
          // h1 ist durch bis auf den Honigraum.
          for (final id in ['auswinterung', 'wabentausch', 'schiede'])
            _action(
              hiveId: 'h1',
              date: DateTime(2026, 4, 2),
              type: HiveActionTypes.other,
              seasonTask: id,
            ),
          // h2 hat nur die Auswinterung hinter sich.
          _action(
            hiveId: 'h2',
            date: DateTime(2026, 4, 2),
            type: HiveActionTypes.inspection,
            seasonTask: 'auswinterung',
          ),
        ],
      );
      final offen = g.openHives;
      expect(offen.map((z) => z.hive.id), ['h3', 'h2', 'h1']);
      expect(offen.first.openTasks.length, 4);
      expect(offen.last.openTasks.single.id, 'honigraum');
    });

    test('bei gleichem Stand entscheidet der Name', () {
      final g = _fruehjahr(
        hives: [_hive('hb', number: 2), _hive('ha', number: 1)],
      );
      final offen = g.openHives;
      expect(offen.map((z) => z.hive.id), ['ha', 'hb']);
    });

    test('das Schild nennt die offenen Arbeiten', () {
      final g = _fruehjahr(
        hives: [_hive('h1', number: 1)],
        actions: [
          for (final id in ['auswinterung', 'wabentausch'])
            _action(
              hiveId: 'h1',
              date: DateTime(2026, 4, 2),
              type: HiveActionTypes.other,
              seasonTask: id,
            ),
        ],
      );
      expect(g.openHives.single.label, 'Schiede setzen · Honigraum aufsetzen');
    });

    test('ein erledigtes Volk steht nicht in der Liste', () {
      final g = _fruehjahr(
        hives: [_hive('h1', number: 1), _hive('h2', number: 2)],
        actions: [
          for (final id in ['auswinterung', 'wabentausch', 'schiede',
            'honigraum'])
            _action(
              hiveId: 'h1',
              date: DateTime(2026, 4, 2),
              type: HiveActionTypes.other,
              seasonTask: id,
            ),
        ],
      );
      expect(g.openHives.map((z) => z.hive.id), ['h2']);
    });
  });

  group('Gemeinsame Packliste', () {
    test('gleicher Posten einmal, mit der Summe', () {
      final g = _fruehjahr(hives: [_hive('h1'), _hive('h2'), _hive('h3')]);
      final liste = g.packList;

      // Stockmeißel steht in drei Aufgaben – einmal auf der Liste.
      final meissel =
          liste.where((e) => e.label == 'Stockmeißel').toList();
      expect(meissel.length, 1);
      expect(meissel.single.quantity, isNull);

      // Nur die Aufgaben, die ihn nennen, zählen: 4 Mittelwände je Volk.
      expect(_entry(liste, 'Mittelwände').quantity, 12);
      expect(_entry(liste, 'Mittelwände').quantityLabel, '12 Stk');
      expect(_entry(liste, 'Schiede').quantity, 6);
      expect(_entry(liste, 'Rähmchen').quantity, 30);
      expect(_entry(liste, 'Drohnenrahmen').quantity, 3);
    });

    test('die Reihenfolge ist die des Katalogs', () {
      final g = _fruehjahr(hives: [_hive('h1')]);
      final namen = g.packList.map((e) => e.label).toList();
      expect(namen.first, 'Stockmeißel'); // erster Posten der Auswinterung
      expect(namen.indexOf('Mittelwände'),
          lessThan(namen.indexOf('Honigraum-Zarge')));
    });

    test('eine erledigte Aufgabe fällt ganz heraus', () {
      final g = _fruehjahr(
        hives: [_hive('h1')],
        actions: [
          _action(
            hiveId: 'h1',
            date: DateTime(2026, 4, 2),
            type: HiveActionTypes.combs,
            seasonTask: 'wabentausch',
          ),
        ],
      );
      final namen = g.packList.map((e) => e.label);
      expect(namen, isNot(contains('Mittelwände')));
      // Der Stockmeißel bleibt – die Schiede brauchen ihn noch.
      expect(namen, contains('Stockmeißel'));
      expect(namen, contains('Schiede'));
    });

    test('ist alles erledigt, ist die Liste leer', () {
      final g = _fruehjahr(
        hives: [_hive('h1')],
        actions: [
          for (final id in ['auswinterung', 'wabentausch', 'schiede',
            'honigraum'])
            _action(
              hiveId: 'h1',
              date: DateTime(2026, 4, 2),
              type: HiveActionTypes.other,
              seasonTask: id,
            ),
        ],
      );
      expect(g.packList, isEmpty);
    });

    test('gleicher Name, andere Einheit: zwei Zeilen', () {
      final g = SeasonBundleStatus(
        bundle: const SeasonBundle(
            id: 'x', title: 'T', description: 'T', taskIds: []),
        tasks: [
          _taskStatus(const [PackItem('Futter', perHive: 3, unit: 'kg')]),
          _taskStatus(const [PackItem('Futter', perHive: 2, unit: 'l')]),
        ],
      );
      final liste = g.packList;
      expect(liste.length, 2);
      expect(liste[0].quantity, 3);
      expect(liste[0].item.unit, 'kg');
      expect(liste[1].quantity, 2);
      expect(liste[1].item.unit, 'l');
    });

    test('Werkzeug gegen Menge: die Menge gewinnt', () {
      final g = SeasonBundleStatus(
        bundle: const SeasonBundle(
            id: 'x', title: 'T', description: 'T', taskIds: []),
        tasks: [
          _taskStatus(const [PackItem('Eimer')]),
          _taskStatus(const [PackItem('Eimer', perHive: 2)]),
        ],
      );
      // Mitnehmen muss man ohnehin die Menge.
      expect(g.packList.single.quantity, 2);
    });

    test('zweimal Werkzeug bleibt Werkzeug', () {
      final g = SeasonBundleStatus(
        bundle: const SeasonBundle(
            id: 'x', title: 'T', description: 'T', taskIds: []),
        tasks: [
          _taskStatus(const [PackItem('Smoker')]),
          _taskStatus(const [PackItem('Smoker')]),
        ],
      );
      expect(g.packList.single.quantity, isNull);
      expect(g.packList.single.quantityLabel, '');
    });

    test('Schreibweise entscheidet nicht', () {
      final g = SeasonBundleStatus(
        bundle: const SeasonBundle(
            id: 'x', title: 'T', description: 'T', taskIds: []),
        tasks: [
          _taskStatus(const [PackItem('Mittelwände', perHive: 4, unit: 'Stk')]),
          _taskStatus(const [PackItem('mittelwände ', perHive: 1, unit: 'Stk')]),
        ],
      );
      expect(g.packList.length, 1);
      expect(g.packList.single.quantity, 5);
    });
  });

  group('buildBundles und dueBundles', () {
    test('die Gruppe trägt die Stände ihrer Aufgaben', () {
      final alle = SeasonService.buildStatuses(
        hives: [_hive('h1')],
        actions: const [],
        reference: DateTime(2026, 4, 15),
      );
      final gruppen = SeasonService.buildBundles(alle);
      expect(gruppen.length, SeasonBundleCatalog.bundles.length,
          reason: 'jeder Gang des Katalogs kommt mit');
      final g = gruppen.firstWhere((x) => x.bundle.id == 'fruehjahr');
      expect(g.tasks.map((t) => t.task.id),
          ['auswinterung', 'wabentausch', 'schiede', 'honigraum']);
    });

    test('eine Gruppe ohne auffindbare Aufgabe fällt heraus', () {
      expect(SeasonService.buildBundles(const []), isEmpty);
    });

    test('dueBundles zeigt nur, was jetzt ansteht', () {
      List<String> anstehend(DateTime wann) => SeasonService.dueBundles(
            SeasonService.buildBundles(SeasonService.buildStatuses(
              hives: [_hive('h1')],
              actions: const [],
              reference: wann,
            )),
          ).map((g) => g.bundle.id).toList();

      // August: Ernte und Behandlung laufen, Einfütterung fängt an – das
      // Frühjahr ist lange vorbei.
      expect(anstehend(DateTime(2026, 8, 15)),
          containsAll(['abraeumen', 'einwintern']));
      expect(anstehend(DateTime(2026, 8, 15)), isNot(contains('fruehjahr')));

      // Januar: die Restentmilbung steht an, aber die gehört zu keinem
      // Gang – also steht hier kein Gang.
      expect(anstehend(DateTime(2027, 1, 15)), isEmpty);
    });

    test('Fertiges rutscht nach unten', () {
      final offen = _fruehjahr(hives: [_hive('h1')]);
      final fertig = SeasonBundleStatus(
        bundle: offen.bundle,
        tasks: _fruehjahr(
          hives: [_hive('h1')],
          actions: [
            for (final id in ['auswinterung', 'wabentausch', 'schiede',
              'honigraum'])
              _action(
                hiveId: 'h1',
                date: DateTime(2026, 4, 2),
                type: HiveActionTypes.other,
                seasonTask: id,
              ),
          ],
        ).tasks,
      );
      expect(fertig.isComplete, isTrue);
      final sortiert = SeasonService.dueBundles([fertig, offen]);
      expect(sortiert.first.isComplete, isFalse);
      expect(sortiert.last.isComplete, isTrue);
    });
  });

  group('Vorlauf: besorgen, bevor es ansteht', () {
    /// Dezember: das Frühjahr steht nicht an, kommt aber in drei Monaten.
    List<SeasonBundleStatus> _vorlauf({
      List<HiveActionModel> actions = const [],
      DateTime? reference,
    }) {
      final heute = reference ?? DateTime(2026, 12, 11);
      final alle = SeasonService.buildStatuses(
        hives: [_hive('h1'), _hive('h2'), _hive('h3')],
        actions: actions,
        reference: heute,
      );
      return SeasonService.upcomingBundles(
          SeasonService.buildBundles(alle), heute);
    }

    test('im Dezember steht das Frühjahr im Vorlauf', () {
      final v = _vorlauf();
      expect(v.map((g) => g.bundle.id), ['fruehjahr']);
      expect(v.single.isPreview, isTrue);
      expect(v.single.previewMonth, 3); // Dezember + 3
    });

    test('im Vorlauf ist nichts erledigt – auch nach einem ganzen Frühjahr',
        () {
      // Im Frühjahr 2026 war alles durch; für 2027 zählt das nicht.
      final actions = [
        for (final id in ['auswinterung', 'wabentausch', 'schiede',
          'honigraum'])
          for (final h in ['h1', 'h2', 'h3'])
            _action(
              hiveId: h,
              date: DateTime(2026, 4, 2),
              type: HiveActionTypes.other,
              seasonTask: id,
            ),
      ];
      final g = _vorlauf(actions: actions).single;
      expect(g.doneCount, 0);
      expect(g.openCount, 12);
      expect(g.packList, isNotEmpty);
      // Volle Mengen für alle drei Völker.
      expect(_entry(g.packList, 'Mittelwände').quantity, 12);
    });

    /// Nur das Frühjahr aus dem Vorlauf – die anderen Gänge haben ihre
    /// eigenen Monate und gehen diese Prüfungen nichts an.
    List<SeasonBundleStatus> nurFruehjahr(List<SeasonBundleStatus> liste) =>
        liste.where((g) => g.bundle.id == 'fruehjahr').toList();

    test('was ansteht, steht nicht im Vorlauf', () {
      // Im April läuft das Frühjahr – dann ist es kein Vorlauf mehr.
      final v = _vorlauf(reference: DateTime(2026, 4, 15));
      expect(nurFruehjahr(v), isEmpty);
    });

    test('im Sommer ist das Frühjahr noch zu weit weg', () {
      // Juni: März ist neun Monate hin, nicht drei.
      expect(nurFruehjahr(_vorlauf(reference: DateTime(2026, 6, 15))),
          isEmpty);
    });

    test('der Vorlauf rechnet über den Jahreswechsel', () {
      // Januar + 2 = März.
      final v = nurFruehjahr(_vorlauf(reference: DateTime(2027, 1, 10)));
      expect(v.single.previewMonth, 3);
    });

    test('asFreshRun lässt Aufgaben und Völker stehen', () {
      final laufend = _fruehjahr(
        hives: [_hive('h1'), _hive('h2')],
        actions: [
          _action(
            hiveId: 'h1',
            date: DateTime(2026, 4, 2),
            type: HiveActionTypes.inspection,
            seasonTask: 'auswinterung',
          ),
        ],
      );
      expect(laufend.doneCount, 1);

      final frisch = SeasonService.asFreshRun(laufend, 3);
      expect(frisch.bundle, same(laufend.bundle));
      expect(frisch.tasks.map((t) => t.task.id),
          laufend.tasks.map((t) => t.task.id));
      expect(frisch.hiveCount, 2);
      expect(frisch.total, 8);
      expect(frisch.doneCount, 0);
      expect(frisch.openHives.length, 2);
      // Der laufende Stand bleibt unberührt.
      expect(laufend.doneCount, 1);
    });

    test('ohne Vorlauf ist previewMonth null', () {
      expect(_fruehjahr(hives: [_hive('h1')]).isPreview, isFalse);
      expect(_fruehjahr(hives: [_hive('h1')]).previewMonth, isNull);
    });
  });

  group('Packliste gegen das Lager', () {
    test('was in Reparatur liegt, zählt nicht als mitnehmbar', () {
      const posten = PackListEntry(
        item: PackItem('Beuten', perHive: 1, unit: 'Stk'),
        quantity: 8,
      );
      final bestand = [
        StockBalance(
          item: _item(name: 'Beuten'),
          quantity: 10,
          inRepair: 4,
        ),
      ];
      final abgleich = StockService.coverage([posten], bestand).single;
      expect(abgleich.isShort, isTrue);
      expect(abgleich.missing, 2); // 8 gebraucht, 6 einsatzbereit
      expect(abgleich.stockLabel, '10 Stk im Lager · 4 Stk kaputt');
    });

    test('ohne Schaden steht nur der Bestand da', () {
      const posten = PackListEntry(
        item: PackItem('Beuten', perHive: 1, unit: 'Stk'),
        quantity: 8,
      );
      final bestand = [
        StockBalance(item: _item(name: 'Beuten'), quantity: 10),
      ];
      final abgleich = StockService.coverage([posten], bestand).single;
      expect(abgleich.isShort, isFalse);
      expect(abgleich.missing, 0);
      expect(abgleich.stockLabel, '10 Stk im Lager');
    });

    test('Werkzeug kann nicht fehlen', () {
      const posten = PackListEntry(item: PackItem('Stockmeißel'));
      final bestand = [
        StockBalance(
          item: _item(name: 'Stockmeißel'),
          quantity: 1,
          inRepair: 1,
        ),
      ];
      final abgleich = StockService.coverage([posten], bestand).single;
      expect(abgleich.required, isNull);
      expect(abgleich.isShort, isFalse);
    });

    test('ein unbekannter Posten gilt nicht als Fehlmenge', () {
      const posten = PackListEntry(
        item: PackItem('Schiede', perHive: 2, unit: 'Stk'),
        quantity: 20,
      );
      final abgleich = StockService.coverage([posten], const []).single;
      expect(abgleich.isUnknown, isTrue);
      expect(abgleich.isShort, isFalse);
      expect(abgleich.stockLabel, 'nicht im Lager geführt');
    });
  });
}

/// Ein Aufgabenstand mit einem offenen Volk und dem gegebenen Material.
SeasonTaskStatus _taskStatus(List<PackItem> material) => SeasonTaskStatus(
      task: SeasonTask(
        id: 'x-${material.first.name}',
        title: 'Test',
        startMonth: 3,
        endMonth: 5,
        actionType: HiveActionTypes.other,
        description: 'Test',
        material: material,
      ),
      hives: [SeasonHiveStatus(hive: _hive('h1'))],
      window: SeasonWindow(
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 5, 31),
      ),
      isDue: true,
    );
