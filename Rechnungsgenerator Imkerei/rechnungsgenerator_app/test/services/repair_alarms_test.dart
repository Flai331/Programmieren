import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/repair_alarms.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Die Meldung zum Reparaturtermin, soweit sie ohne Handy prüfbar ist.
///
/// Was hier steht: wann die Weckzeit fällig ist, was in der Meldung steht,
/// und dass Dart die richtigen Aufrufe mit den richtigen Namen abschickt.
///
/// Was hier NICHT steht und nur am Gerät zu sehen ist: ob Android die
/// Weckzeit über Wochen hält und ob die Meldung tatsächlich kommt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final alarme = WarmerAlarms();
  final datenbank = DatabaseService();
  final gerufen = <MethodCall>[];

  /// Die Kotlin-Seite gibt es im Test nicht – also einer, der mitschreibt.
  void kanalErsatz() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      return true;
    });
  }

  StockItemModel posten({
    String id = 'p1',
    String name = 'Zander-Beute',
    String unit = 'Stk',
  }) =>
      StockItemModel(
        id: id,
        name: name,
        category: StockCategories.other,
        unit: unit,
        createdAt: DateTime(2026, 3, 1),
      );

  RepairModel schaden({
    String id = 'r1',
    String itemId = 'p1',
    double quantity = 2,
    String? place,
    String problem = 'Loch in der Beute',
    DateTime? dueAt,
    DateTime? fixedAt,
  }) =>
      RepairModel(
        id: id,
        itemId: itemId,
        quantity: quantity,
        place: place,
        problem: problem,
        reportedAt: DateTime(2026, 5, 1, 8),
        dueAt: dueAt,
        fixedAt: fixedAt,
        createdAt: DateTime(2026, 5, 1, 8),
      );

  setUp(() async {
    gerufen.clear();
    // Im Test läuft kein Android; der Dienst hält sich sonst zurück.
    alarme.available = true;
    kanalErsatz();
    // Die Datenbank im Speicher steht über alle Tests hinweg: Ein Schaden
    // aus dem vorigen Test käme beim Laden wieder mit.
    for (final alt in await datenbank.getRepairs()) {
      await datenbank.deleteRepair(alt.id);
    }
    gerufen.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, null);
    alarme.available = false;
  });

  group('Wann die Meldung fällig ist', () {
    test('ohne Termin gar nicht', () {
      expect(RepairAlarms.dueAtOf(null), isNull);
    });

    test('am Termin um acht', () {
      expect(RepairAlarms.dueAtOf(DateTime(2026, 5, 20)),
          DateTime(2026, 5, 20, 8));
    });

    test('eine Uhrzeit am Termin ändert nichts', () {
      // Der Termin ist ein Tag; gespeichert wird er auf dem Tagesanfang,
      // aber eine Zeile aus einer älteren Fassung könnte eine Uhrzeit
      // tragen.
      expect(RepairAlarms.dueAtOf(DateTime(2026, 5, 20, 23, 55)),
          DateTime(2026, 5, 20, 8));
    });

    test('ein Termin, der vorbei ist, bleibt vorbei', () {
      // Anders als beim Stichtag eines Gangs wird NICHT aufs nächste Jahr
      // weitergerechnet: Die Beute wird einmal geflickt.
      expect(RepairAlarms.dueAtOf(DateTime(2020, 4, 1)),
          DateTime(2020, 4, 1, 8));
    });
  });

  group('Was in der Meldung steht', () {
    test('der Titel nennt den Posten', () {
      expect(RepairAlarms.titleFor(schaden(), posten()),
          'Zander-Beute: Reparatur fällig');
    });

    test('ohne bekannten Posten steht nur die Sache da', () {
      expect(RepairAlarms.titleFor(schaden(), null), 'Reparatur fällig');
    });

    test('der Text nennt Menge, Schaden und Ort', () {
      expect(
          RepairAlarms.textFor(schaden(place: 'Keller'), posten()),
          '2 Stk: Loch in der Beute · Keller');
    });

    test('ohne Ort bleibt der Ort weg', () {
      expect(RepairAlarms.textFor(schaden(), posten()),
          '2 Stk: Loch in der Beute');
    });

    test('der Text sagt nicht „heute"', () {
      // Die Meldung kommt ungenau (Doze); nach Mitternacht wäre „heute"
      // falsch, der Termin steht ohnehin im Lager am Schaden.
      final text = RepairAlarms.textFor(schaden(place: 'Keller'), posten());
      expect(text.toLowerCase(), isNot(contains('heute')));
    });
  });

  group('Was an die Kotlin-Seite geht', () {
    test('ohne Termin wird nichts gesetzt', () async {
      expect(await RepairAlarms().scheduleFor(schaden(), posten()), isFalse);
      expect(gerufen, isEmpty);
    });

    test('ein erledigter Schaden bekommt keine Weckzeit', () async {
      final s = schaden(
        dueAt: DateTime(2026, 5, 20),
        fixedAt: DateTime(2026, 5, 10),
      );
      expect(
          await RepairAlarms()
              .scheduleFor(s, posten(), now: DateTime(2026, 5, 10)),
          isFalse);
      expect(gerufen, isEmpty,
          reason: 'eine geflickte Beute meldet sich nicht mehr');
    });

    test('mit Termin geht ein schedule unter dem Reparatur-Kanal hinaus',
        () async {
      final gesetzt = await RepairAlarms().scheduleFor(
        schaden(dueAt: DateTime(2026, 5, 20), place: 'Keller'),
        posten(),
        now: DateTime(2026, 5, 1),
      );

      expect(gesetzt, isTrue);
      expect(gerufen.single.method, 'schedule');
      final argumente = gerufen.single.arguments as Map;
      expect(argumente['bucketId'], 'r1',
          reason: 'die Kennung rechnet Kotlin aus Schaden und Art');
      expect(argumente['kind'], 'reparatur');
      expect(argumente['channel'], 'reparatur',
          reason: 'sonst stünde über der Meldung „Wärmeschrank"');
      expect(argumente['dueAtMillis'],
          DateTime(2026, 5, 20, 8).millisecondsSinceEpoch);
      expect(argumente['title'], 'Zander-Beute: Reparatur fällig');
      expect(argumente['text'], '2 Stk: Loch in der Beute · Keller');
    });

    test('ein Termin in der Vergangenheit wird nicht gesetzt', () async {
      final gesetzt = await RepairAlarms().scheduleFor(
        schaden(dueAt: DateTime(2026, 5, 1)),
        posten(),
        now: DateTime(2026, 5, 10),
      );
      expect(gesetzt, isFalse,
          reason: 'eine Weckzeit von vorletzter Woche weckte nie mehr');
    });

    test('ein weggenommener Termin nimmt die Weckzeit ab', () async {
      final steht = await RepairAlarms()
          .applyDue(schaden(), posten(), now: DateTime(2026, 5, 1));

      expect(steht, isFalse);
      expect(gerufen.map((r) => r.method), ['cancel'],
          reason: 'ohne das Abnehmen meldete sich die alte Weckzeit weiter');
    });

    test('ein gesetzter Termin wird abgenommen und neu gesetzt', () async {
      final steht = await RepairAlarms().applyDue(
        schaden(dueAt: DateTime(2026, 5, 20)),
        posten(),
        now: DateTime(2026, 5, 1),
      );

      expect(steht, isTrue);
      expect(gerufen.map((r) => r.method), ['cancel', 'schedule']);
    });

    test('abnehmen nennt nur die eigene Art', () async {
      await RepairAlarms().cancelFor('r1');
      expect(gerufen.single.method, 'cancel');
      final argumente = gerufen.single.arguments as Map;
      expect(argumente['bucketId'], 'r1');
      expect(argumente['kinds'], ['reparatur'],
          reason: 'die Wärmeschrank-Weckzeiten gehen das nichts an');
    });
  });

  group('Alle abnehmen, bevor der Bestand weg ist', () {
    test('ohne Schäden passiert nichts', () async {
      expect(await RepairAlarms().cancelAll(), 0);
      expect(gerufen, isEmpty);
    });

    test('jeder Schaden wird abgenommen, auch der ohne Termin', () async {
      // Sonst bliebe die Weckzeit eines Schadens stehen, den es nach dem
      // Löschen gar nicht mehr gibt.
      await datenbank.insertRepair(schaden(id: 'r1'));
      await datenbank
          .insertRepair(schaden(id: 'r2', dueAt: DateTime(2026, 5, 20)));

      expect(await RepairAlarms().cancelAll(), 2);
      expect(gerufen.map((r) => r.method).toSet(), {'cancel'});
      expect(
          gerufen
              .map((r) => (r.arguments as Map)['bucketId'])
              .toSet(),
          {'r1', 'r2'});
    });
  });

  group('Beim Start neu anmelden', () {
    test('ohne Schäden steht nichts an', () async {
      expect(await RepairAlarms().reregister(), 0);
      expect(gerufen, isEmpty);
    });

    test('nur Schäden mit Termin bekommen eine Weckzeit', () async {
      await datenbank.insertRepair(schaden(id: 'r1'));
      await datenbank
          .insertRepair(schaden(id: 'r2', dueAt: DateTime(2026, 5, 20)));

      final gesetzt =
          await RepairAlarms().reregister(now: DateTime(2026, 5, 1));

      expect(gesetzt, 1);
      final gesetzte = gerufen.where((r) => r.method == 'schedule').toList();
      expect(gesetzte.length, 1);
      expect((gesetzte.single.arguments as Map)['bucketId'], 'r2');
    });

    test('jeder Schaden wird zuerst abgenommen', () async {
      // Auch der erledigte: Der hätte sonst noch seine Weckzeit von
      // gestern stehen.
      await datenbank.insertRepair(schaden(
        id: 'r1',
        dueAt: DateTime(2026, 5, 20),
        fixedAt: DateTime(2026, 5, 10),
      ));

      expect(await RepairAlarms().reregister(now: DateTime(2026, 5, 1)), 0);
      expect(gerufen.map((r) => r.method), ['cancel']);
    });

    test('der Titel kommt aus dem Lagerposten der Zeile', () async {
      await datenbank.insertStockItem(posten(name: 'Hohlwand'));
      await datenbank
          .insertRepair(schaden(id: 'r2', dueAt: DateTime(2026, 5, 20)));

      await RepairAlarms().reregister(now: DateTime(2026, 5, 1));

      final gesetzte = gerufen.where((r) => r.method == 'schedule').single;
      expect((gesetzte.arguments as Map)['title'],
          'Hohlwand: Reparatur fällig');
    });
  });
}
