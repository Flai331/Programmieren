import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Futterbedarf – gerechnet, ohne Datenbank.
///
/// Das Futterverhältnis und die Zielgewichte sind statische Einstellungen.
/// Jeder Test setzt sie selbst und räumt danach auf, damit die Tests sich
/// nicht gegenseitig färben.
void main() {
  setUp(() {
    FeedYield.useDefaults();
    HiveTargetWeights.useDefaults();
  });

  tearDown(() {
    FeedYield.useDefaults();
    HiveTargetWeights.useDefaults();
  });

  /// Ein Volk der Art Wirtschaftsvolk, am Stand [standort].
  HiveModel volk(String id, {String? standort, String? art, String? name}) =>
      HiveModel(
        id: id,
        number: 1,
        name: name,
        kind: art,
        qrId: 'qr-$id',
        location: standort,
        createdAt: DateTime(2026, 4, 1),
      );

  /// Eine Maßnahme am Volk [v] an [tag].
  HiveActionModel massnahme(
    String id, {
    required String v,
    required DateTime tag,
    required String art,
    double? menge,
    String? einheit,
  }) =>
      HiveActionModel(
        id: id,
        hiveId: v,
        date: tag,
        type: art,
        amount: menge,
        unit: einheit,
        createdAt: tag,
      );

  /// Eine Wiegung am Volk [v] an [tag] mit [kg] Stockgewicht.
  HiveActionModel wiegung(String id, {required String v, required DateTime tag, required double kg}) =>
      massnahme(id,
          v: v, tag: tag, art: HiveActionTypes.weighing, menge: kg, einheit: 'kg');

  /// Eine Fütterung am Volk [v] an [tag].
  HiveActionModel fuetterung(String id,
          {required String v,
          required DateTime tag,
          double? menge,
          String? einheit = 'kg'}) =>
      massnahme(id,
          v: v,
          tag: tag,
          art: HiveActionTypes.feeding,
          menge: menge,
          einheit: einheit);

  /// Ein Bedarf mit festen Zahlen, ohne Maßnahmen.
  FeedNeed bedarf({double? gewicht, double? ziel, DateTime? gewogen}) =>
      FeedNeed(
        hive: volk('v1'),
        weighing: gewicht == null
            ? null
            : wiegung('w1', v: 'v1', tag: gewogen ?? DateTime(2026, 9, 1), kg: gewicht),
        targetKg: ziel,
      );

  // ── Das Futterverhältnis lesen ───────────────────────────────────────────

  group('FeedYield.parse', () {
    test('mit Komma und mit Punkt ist es dieselbe Zahl', () {
      expect(FeedYield.parse('0,75'), 0.75);
      expect(FeedYield.parse('0.75'), 0.75);
    });

    test('leer gibt null', () {
      expect(FeedYield.parse(''), isNull);
      expect(FeedYield.parse('   '), isNull);
      expect(FeedYield.parse(null), isNull);
    });

    test('Buchstaben geben null', () {
      expect(FeedYield.parse('viel'), isNull);
      expect(FeedYield.parse('0,5 kg'), isNull);
    });

    test('unter dem Mindestwert und über dem Höchstwert gibt null', () {
      expect(FeedYield.parse('0,09'), isNull);
      expect(FeedYield.parse('1,01'), isNull);
    });

    test('genau der Mindest- und der Höchstwert sind erlaubt', () {
      expect(FeedYield.parse('0,1'), 0.1);
      expect(FeedYield.parse('1,0'), 1.0);
    });

    test('unendlich als Text gibt null', () {
      expect(FeedYield.parse('Infinity'), isNull);
    });
  });

  group('FeedYield.asText und feedFor', () {
    test('asText ist leer ohne Verhältnis', () {
      expect(FeedYield.asText, '');
    });

    test('asText zeigt die Zahl mit Komma', () {
      FeedYield.apply('0.75');

      expect(FeedYield.asText, '0,75');
    });

    test('feedFor ist null ohne Verhältnis', () {
      expect(FeedYield.feedFor(10), isNull);
    });

    test('10 kg Gewicht bei 0,5 brauchen 20 kg Futter', () {
      FeedYield.apply('0,5');

      expect(FeedYield.feedFor(10), 20);
    });
  });

  // ── Was am Volk fehlt ────────────────────────────────────────────────────

  group('FeedNeed.missingKg', () {
    test('ohne Wiegung ist es null', () {
      expect(bedarf(ziel: 20).missingKg, isNull);
    });

    test('ohne Ziel ist es null', () {
      expect(bedarf(gewicht: 17).missingKg, isNull);
    });

    test('bei erreichtem Ziel ist es 0', () {
      expect(bedarf(gewicht: 20, ziel: 20).missingKg, 0);
    });

    test('bei überschrittenem Ziel ist es 0, nicht negativ', () {
      expect(bedarf(gewicht: 23, ziel: 20).missingKg, 0);
    });

    test('sonst die Differenz', () {
      expect(bedarf(gewicht: 17.5, ziel: 20).missingKg, 2.5);
    });
  });

  group('FeedNeed.reasonMissing', () {
    test('ohne Wiegung steht „noch nicht gewogen"', () {
      expect(bedarf(ziel: 20).reasonMissing, 'noch nicht gewogen');
    });

    test('ohne Ziel steht „kein Zielgewicht"', () {
      expect(bedarf(gewicht: 17).reasonMissing, 'kein Zielgewicht');
    });

    test('fehlt beides, steht beides mit „ · " verbunden', () {
      expect(
        bedarf().reasonMissing,
        'noch nicht gewogen · kein Zielgewicht',
      );
    });

    test('steht eine Zahl da, ist der Grund leer', () {
      expect(bedarf(gewicht: 17, ziel: 20).reasonMissing, '');
    });
  });

  // ── Was seit der Wiegung gegeben wurde ───────────────────────────────────

  group('FeedNeed.fedSinceLabel', () {
    final wiegetag = DateTime(2026, 9, 1);

    test('ohne Fütterungen ist es leer', () {
      final n = FeedNeed(hive: volk('v1'), fedSince: const []);

      expect(n.fedSinceLabel, '');
    });

    test('eine Einheit steht mit ihrer Summe da', () {
      final n = FeedNeed(hive: volk('v1'), fedSince: [
        fuetterung('f1', v: 'v1', tag: wiegetag, menge: 4, einheit: 'kg'),
        fuetterung('f2', v: 'v1', tag: wiegetag, menge: 6, einheit: 'kg'),
      ]);

      expect(n.fedSinceLabel, 'seit dem Wiegen 10 kg gegeben');
    });

    test('zwei Einheiten stehen getrennt und werden nicht zusammengerechnet',
        () {
      final n = FeedNeed(hive: volk('v1'), fedSince: [
        fuetterung('f1', v: 'v1', tag: wiegetag, menge: 10, einheit: 'kg'),
        fuetterung('f2', v: 'v1', tag: wiegetag, menge: 5, einheit: 'l'),
      ]);

      expect(n.fedSinceLabel, 'seit dem Wiegen 10 kg · 5 l gegeben');
    });

    test('Fütterung ohne Menge gibt die Anzahl ohne Summe', () {
      final n = FeedNeed(hive: volk('v1'), fedSince: [
        fuetterung('f1', v: 'v1', tag: wiegetag, menge: null, einheit: null),
      ]);

      expect(n.fedSinceLabel, 'seit dem Wiegen 1× gefüttert, ohne Menge');
    });
  });

  // ── Der Bedarf aus den Maßnahmen ─────────────────────────────────────────

  group('FeedNeed.of', () {
    test('nimmt die jüngste Wiegung', () {
      final v = volk('v1');
      final n = FeedNeed.of(v, [
        wiegung('w1', v: 'v1', tag: DateTime(2026, 8, 1), kg: 15),
        wiegung('w2', v: 'v1', tag: DateTime(2026, 9, 20), kg: 18),
        wiegung('w3', v: 'v1', tag: DateTime(2026, 9, 5), kg: 16),
      ]);

      expect(n.weighing!.id, 'w2');
    });

    test('zählt nur Fütterungen ab dem Wiegetag', () {
      final v = volk('v1');
      final n = FeedNeed.of(v, [
        wiegung('w1', v: 'v1', tag: DateTime(2026, 9, 10), kg: 18),
        // Vom Tag davor: gehört zum Stand auf der Waage, nicht dazu.
        fuetterung('f0', v: 'v1', tag: DateTime(2026, 9, 9), menge: 5),
        // Am selben Tag schon: zählt.
        fuetterung('f1', v: 'v1', tag: DateTime(2026, 9, 10), menge: 3),
        fuetterung('f2', v: 'v1', tag: DateTime(2026, 9, 12), menge: 2),
      ]);

      expect(n.fedSince.map((a) => a.id), ['f1', 'f2']);
      expect(n.fedSinceLabel, 'seit dem Wiegen 5 kg gegeben');
    });

    test('die Uhrzeit entscheidet nicht: der Tag zählt', () {
      // Morgens gefüttert, mittags gewogen – beides am 10. September. Die
      // Fütterung zählt trotzdem dazu, denn die Waage sieht nur den Tag und
      // die Uhrzeit wird nirgends eingetragen.
      final v = volk('v1');
      final n = FeedNeed.of(v, [
        wiegung('w1', v: 'v1', tag: DateTime(2026, 9, 10, 14), kg: 18),
        fuetterung('f1', v: 'v1', tag: DateTime(2026, 9, 10, 9), menge: 3),
      ]);

      expect(n.fedSince.map((a) => a.id), ['f1']);
    });

    test('ohne Wiegung zählen alle Fütterungen', () {
      final v = volk('v1');
      final n = FeedNeed.of(v, [
        fuetterung('f1', v: 'v1', tag: DateTime(2026, 8, 1), menge: 4),
        fuetterung('f2', v: 'v1', tag: DateTime(2026, 9, 1), menge: 6),
      ]);

      expect(n.weighing, isNull);
      expect(n.fedSince, hasLength(2));
    });

    test('das Ziel kommt aus der Art des Volkes', () {
      HiveTargetWeights.apply('20, Ableger:12');
      final ableger = volk('v1', art: 'Ableger');

      final n = FeedNeed.of(ableger, [
        wiegung('w1', v: 'v1', tag: DateTime(2026, 9, 1), kg: 10),
      ]);

      expect(n.targetKg, 12);
      expect(n.missingKg, 2);
    });
  });

  // ── Die Liste der Völker ─────────────────────────────────────────────────

  group('FeedPlan', () {
    /// Ein Volk mit Wiegung [kg] und Ziel 20 – oder ohne Wiegung, wenn null.
    FeedNeed mitGewicht(String id, double? kg, {String? standort, double ziel = 20}) =>
        FeedNeed(
          hive: volk(id, standort: standort),
          weighing: kg == null
              ? null
              : wiegung('w$id', v: id, tag: DateTime(2026, 9, 1), kg: kg),
          targetKg: ziel,
        );

    test('needing: das größte Fehlgewicht steht vorn, nur die mit Bedarf', () {
      final plan = FeedPlan([
        mitGewicht('a', 18), // fehlt 2
        mitGewicht('b', 20), // erreicht
        mitGewicht('c', 12), // fehlt 8
        mitGewicht('d', null), // unbekannt
        mitGewicht('e', 17), // fehlt 3
      ]);

      expect(plan.needing.map((n) => n.hive.id), ['c', 'e', 'a']);
    });

    test('unknown: die ohne Zahl, nach Name sortiert', () {
      final plan = FeedPlan([
        FeedNeed(hive: volk('b', name: 'Zeisig'), targetKg: 20),
        FeedNeed(hive: volk('a', name: 'Amsel'), weighing: null, targetKg: 20),
        FeedNeed(
          hive: volk('c', name: 'Bussard'),
          weighing: wiegung('wc', v: 'c', tag: DateTime(2026, 9, 1), kg: 18),
          targetKg: 20,
        ),
      ]);

      expect(plan.unknown.map((n) => n.hive.id), ['a', 'b']);
    });

    test('doneCount zählt die, die ihr Ziel erreicht haben', () {
      final plan = FeedPlan([
        mitGewicht('a', 20),
        mitGewicht('b', 25),
        mitGewicht('c', 18),
        mitGewicht('d', null),
      ]);

      expect(plan.doneCount, 2);
    });

    test('totalMissingKg summiert nur die mit Zahl', () {
      final plan = FeedPlan([
        mitGewicht('a', 18), // 2
        mitGewicht('b', 15), // 5
        mitGewicht('c', null), // zählt nicht
        mitGewicht('d', 22), // erreicht, zählt nicht
      ]);

      expect(plan.totalMissingKg, 7);
    });

    test('totalFeedKg ist null ohne Verhältnis', () {
      final plan = FeedPlan([mitGewicht('a', 15)]);

      expect(plan.totalFeedKg, isNull);
    });

    test('totalFeedKg rechnet über das Verhältnis', () {
      FeedYield.apply('0,5');
      final plan = FeedPlan([
        mitGewicht('a', 15), // 5 kg fehlen
        mitGewicht('b', 10), // 10 kg fehlen
      ]);

      expect(plan.totalFeedKg, 30);
    });

    test('byLocation: Stände nach Name, „ohne Stand" ganz am Ende', () {
      final plan = FeedPlan([
        mitGewicht('a', 18, standort: 'Hausstand'),
        mitGewicht('b', 18, standort: null),
        mitGewicht('c', 18, standort: 'Acker'),
        mitGewicht('d', 18, standort: '  '),
        mitGewicht('e', 18, standort: 'Hausstand'),
      ]);

      final stande = plan.byLocation;

      expect(stande.keys.toList(), ['Acker', 'Hausstand', '']);
      expect(stande['Hausstand']!.needs, hasLength(2));
      expect(stande['']!.needs.map((n) => n.hive.id), ['b', 'd']);
    });
  });
}
