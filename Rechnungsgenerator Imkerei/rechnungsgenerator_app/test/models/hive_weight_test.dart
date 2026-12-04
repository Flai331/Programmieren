import 'package:beebrain/models/hive_action_model.dart';
import 'package:beebrain/models/hive_weight.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Zielgewicht und was am Volk daraus wird.
///
/// Gerechnet wird ohne Datenbank: Beide Klassen sind rein, und genau darum
/// sind sie hier prüfbar.
void main() {
  setUp(HiveTargetWeights.useDefaults);
  tearDown(HiveTargetWeights.useDefaults);

  HiveActionModel wiegung(String tag, double kg) => HiveActionModel(
        id: 'w-$tag-$kg',
        hiveId: 'v1',
        date: DateTime.parse(tag),
        type: HiveActionTypes.weighing,
        amount: kg,
        unit: 'kg',
        createdAt: DateTime.parse(tag),
      );

  HiveActionModel andere(String tag, String art) => HiveActionModel(
        id: 'a-$tag-$art',
        hiveId: 'v1',
        date: DateTime.parse(tag),
        type: art,
        amount: 5,
        unit: 'kg',
        createdAt: DateTime.parse(tag),
      );

  group('das Zielgewicht lesen', () {
    test('werkseitig steht nichts da', () {
      expect(HiveTargetWeights.isSet, isFalse);
      expect(HiveTargetWeights.forKind('Ableger'), isNull);
      expect(HiveTargetWeights.forKind(null), isNull);
      expect(HiveTargetWeights.asText, '');
    });

    test('eine Zahl ohne Art gilt fuer jedes Volk', () {
      HiveTargetWeights.apply('20');
      expect(HiveTargetWeights.forKind(null), 20);
      expect(HiveTargetWeights.forKind(''), 20);
      expect(HiveTargetWeights.forKind('Wirtschaftsvolk'), 20);
      expect(HiveTargetWeights.isSet, isTrue);
    });

    test('die Art geht vor der allgemeinen Zahl', () {
      HiveTargetWeights.apply('20, Ableger:12, MiniPlus:6');
      expect(HiveTargetWeights.forKind('Ableger'), 12);
      expect(HiveTargetWeights.forKind('MiniPlus'), 6);
      expect(HiveTargetWeights.forKind('Wirtschaftsvolk'), 20);
      expect(HiveTargetWeights.forKind(null), 20);
    });

    test('ohne allgemeine Zahl bleibt die fremde Art ohne Ziel', () {
      HiveTargetWeights.apply('Ableger:12');
      expect(HiveTargetWeights.forKind('Ableger'), 12);
      expect(HiveTargetWeights.forKind('Wirtschaftsvolk'), isNull);
      expect(HiveTargetWeights.forKind(null), isNull);
      expect(HiveTargetWeights.isSet, isTrue);
    });

    test('Komma als Dezimalzeichen und Leerzeichen rundherum', () {
      HiveTargetWeights.apply('  17,5 ,  Ableger : 9,25  ');
      expect(HiveTargetWeights.forKind(null), 17.5);
      expect(HiveTargetWeights.forKind('Ableger'), 9.25);
    });

    test('Semikolon und Zeilenumbruch trennen auch', () {
      HiveTargetWeights.apply('20;Ableger:12\nMiniPlus:6');
      expect(HiveTargetWeights.forKind(null), 20);
      expect(HiveTargetWeights.forKind('Ableger'), 12);
      expect(HiveTargetWeights.forKind('MiniPlus'), 6);
    });

    test('ein unsinniges Stueck nimmt die anderen nicht mit', () {
      HiveTargetWeights.apply('20, Ableger:zwoelf, MiniPlus:6');
      expect(HiveTargetWeights.forKind(null), 20);
      expect(HiveTargetWeights.forKind('Ableger'), 20,
          reason: 'die kaputte Zeile faellt heraus, die allgemeine greift');
      expect(HiveTargetWeights.forKind('MiniPlus'), 6);
    });

    test('Zahlen ausserhalb der Grenzen zaehlen nicht', () {
      HiveTargetWeights.apply('0,2, Ableger:400, MiniPlus:-5, Kasten:0.5');
      expect(HiveTargetWeights.forKind(null), isNull);
      expect(HiveTargetWeights.forKind('Ableger'), isNull);
      expect(HiveTargetWeights.forKind('MiniPlus'), isNull);
      expect(HiveTargetWeights.forKind('Kasten'), HiveTargetWeights.min);
    });

    test('eine Art ohne Namen kommt nicht in die Zuordnung', () {
      // Sonst stünde unter dem leeren Schlüssel eine Zahl, die jedes Volk
      // ohne eingetragene Art einfängt – und zwar vor der allgemeinen.
      final gelesen = HiveTargetWeights.parse('20, :12, Ableger:9');
      expect(gelesen.byKind.containsKey(''), isFalse);
      expect(gelesen.byKind, {'Ableger': 9.0});

      HiveTargetWeights.apply('20, :12, Ableger:9');
      expect(HiveTargetWeights.forKind(null), 20);
      expect(HiveTargetWeights.forKind(''), 20);
      expect(HiveTargetWeights.forKind('   '), 20);
    });

    test('dieselbe Art zweimal: die letzte gilt', () {
      HiveTargetWeights.apply('Ableger:12, Ableger:14');
      expect(HiveTargetWeights.forKind('Ableger'), 14);
    });

    test('ein leeres Feld loescht das Ziel wieder', () {
      HiveTargetWeights.apply('20, Ableger:12');
      HiveTargetWeights.apply('');
      expect(HiveTargetWeights.isSet, isFalse);
      expect(HiveTargetWeights.forKind('Ableger'), isNull);
    });

    test('asText schreibt, was parse wieder liest', () {
      HiveTargetWeights.apply('20, MiniPlus:6, Ableger:12,5');
      expect(HiveTargetWeights.asText, '20, Ableger:12,5, MiniPlus:6');

      final nochmal = HiveTargetWeights.asText;
      HiveTargetWeights.apply(nochmal);
      expect(HiveTargetWeights.forKind(null), 20);
      expect(HiveTargetWeights.forKind('Ableger'), 12.5);
      expect(HiveTargetWeights.forKind('MiniPlus'), 6);
    });

    test('parse rechnet ohne die Einstellung anzufassen', () {
      final gelesen = HiveTargetWeights.parse('20, Ableger:12');
      expect(gelesen.general, 20);
      expect(gelesen.byKind, {'Ableger': 12.0});
      expect(HiveTargetWeights.isSet, isFalse,
          reason: 'parse ist rein und setzt nichts');
    });
  });

  group('die jüngste Wiegung', () {
    test('ohne Wiegung ist nichts da', () {
      expect(HiveWeighing.latest(const []), isNull);
      expect(
          HiveWeighing.latest([
            andere('2026-09-01', HiveActionTypes.inspection),
            andere('2026-09-02', HiveActionTypes.feeding),
          ]),
          isNull);
    });

    test('die jüngste nach Datum, nicht die zuletzt eingetippte', () {
      final neuere = wiegung('2026-09-20', 19);
      final gefunden = HiveWeighing.latest([
        wiegung('2026-09-12', 17.5),
        neuere,
        wiegung('2026-08-30', 15),
      ]);
      expect(gefunden?.id, neuere.id);
      expect(gefunden?.amount, 19);
    });

    test('nachgetragen zaehlt der Wiegetag, nicht der Eintippzeitpunkt', () {
      // Wer die Wiegung von vorletzter Woche heute nachträgt, hat nicht
      // heute gewogen – sonst stünde das alte Gewicht als das neueste da.
      final gewogen = wiegung('2026-09-18', 19);
      final nachgetragen = HiveActionModel(
        id: 'spaet',
        hiveId: 'v1',
        date: DateTime.parse('2026-09-12'),
        type: HiveActionTypes.weighing,
        amount: 17.5,
        unit: 'kg',
        createdAt: DateTime.parse('2026-10-01'),
      );

      expect(HiveWeighing.latest([gewogen, nachgetragen])?.id, gewogen.id);
      expect(HiveWeighing.latest([nachgetragen, gewogen])?.id, gewogen.id);
    });

    test('eine Wiegung ohne Zahl zaehlt nicht', () {
      final ohneZahl = HiveActionModel(
        id: 'leer',
        hiveId: 'v1',
        date: DateTime.parse('2026-10-01'),
        type: HiveActionTypes.weighing,
        createdAt: DateTime.parse('2026-10-01'),
      );
      final gefunden = HiveWeighing.latest([
        wiegung('2026-09-12', 17.5),
        ohneZahl,
      ]);
      expect(gefunden?.amount, 17.5);
    });

    test('andere Maßnahmen mit Menge werden nicht verwechselt', () {
      final gefunden = HiveWeighing.latest([
        wiegung('2026-09-12', 17.5),
        andere('2026-10-05', HiveActionTypes.feeding),
        andere('2026-10-06', HiveActionTypes.harvest),
      ]);
      expect(gefunden?.amount, 17.5);
    });
  });

  group('was noch fehlt', () {
    test('ohne eine der beiden Zahlen ist nichts zu sagen', () {
      expect(HiveWeighing.missing(null, 20), isNull);
      expect(HiveWeighing.missing(17.5, null), isNull);
      expect(HiveWeighing.missing(null, null), isNull);
    });

    test('der Unterschied, nicht gerundet', () {
      expect(HiveWeighing.missing(17.5, 20), 2.5);
      expect(HiveWeighing.missing(19.8, 20), closeTo(0.2, 0.0001));
    });

    test('erreicht und darüber sind beide null Fehlgewicht', () {
      expect(HiveWeighing.missing(20, 20), 0);
      expect(HiveWeighing.missing(24, 20), 0);
    });
  });

  group('der Satz am Volk', () {
    test('ohne Wiegung und ohne Ziel steht nichts da', () {
      expect(HiveWeighing.line(const []), '');
      expect(
          HiveWeighing.line(
              [andere('2026-09-01', HiveActionTypes.inspection)]),
          '');
    });

    test('Ziel ohne Wiegung sagt, dass noch nicht gewogen wurde', () {
      HiveTargetWeights.apply('20');
      expect(HiveWeighing.line(const []), 'Ziel 20 kg · noch nicht gewogen');
    });

    test('Wiegung ohne Ziel nennt nur die Wiegung', () {
      expect(HiveWeighing.line([wiegung('2026-09-12', 17.5)]),
          'Zuletzt 17,5 kg am 12.09.2026');
    });

    test('beides zusammen nennt das Fehlgewicht', () {
      HiveTargetWeights.apply('20');
      expect(HiveWeighing.line([wiegung('2026-09-12', 17.5)]),
          'Zuletzt 17,5 kg am 12.09.2026 · Ziel 20 kg · 2,5 kg fehlen');
    });

    test('erreicht steht da, wenn es reicht', () {
      HiveTargetWeights.apply('20');
      expect(HiveWeighing.line([wiegung('2026-09-12', 21)]),
          'Zuletzt 21 kg am 12.09.2026 · Ziel 20 kg · erreicht');
    });

    test('genau auf dem Ziel ist erreicht', () {
      HiveTargetWeights.apply('20');
      expect(HiveWeighing.line([wiegung('2026-09-12', 20)]),
          'Zuletzt 20 kg am 12.09.2026 · Ziel 20 kg · erreicht');
    });

    test('die Art des Volkes entscheidet über das Ziel im Satz', () {
      HiveTargetWeights.apply('20, Ableger:12');
      expect(HiveWeighing.line([wiegung('2026-09-12', 10)], kind: 'Ableger'),
          'Zuletzt 10 kg am 12.09.2026 · Ziel 12 kg · 2 kg fehlen');
      expect(
          HiveWeighing.line([wiegung('2026-09-12', 10)],
              kind: 'Wirtschaftsvolk'),
          'Zuletzt 10 kg am 12.09.2026 · Ziel 20 kg · 10 kg fehlen');
    });
  });

  group('die Maßnahmenart Wiegen', () {
    test('steht in der Werkseinstellung und heißt Wiegen', () {
      expect(HiveActionTypes.defaultAll, contains(HiveActionTypes.weighing));
      expect(HiveActionTypes.defaultLabels[HiveActionTypes.weighing],
          'Wiegen');
    });

    test('hat eine Menge in kg und keine Wabenzählung', () {
      expect(HiveActionTypes.hasAmount(HiveActionTypes.weighing), isTrue);
      expect(HiveActionTypes.defaultUnitOf(HiveActionTypes.weighing), 'kg');
      expect(HiveActionTypes.hasColonyMetrics(HiveActionTypes.weighing),
          isFalse);
      expect(HiveActionTypes.hasTreatment(HiveActionTypes.weighing), isFalse);
    });
  });
}
