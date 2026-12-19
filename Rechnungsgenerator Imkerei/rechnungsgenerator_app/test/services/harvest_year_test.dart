import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/harvest_year_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Erntebilanz – ohne Datenbank und ohne Bildschirm.
///
/// Die Regeln, die hier geprüft werden:
/// * Gezählt wird, was als Maßnahme „Honigernte" mit einer Menge in Kilo am
///   Volk steht. Nichts wird umgerechnet, nichts geschätzt.
/// * Der Stand einer Ernte ist der, an dem das Volk **am Erntetag** stand –
///   aus dem Wanderbuch abgelesen, nicht der Platz von heute.
/// * Was nirgends mitzählt, wird gezählt: Ernten ohne Menge, Ernten in
///   anderer Einheit, Kilo ohne ablesbaren Stand.
HiveModel _volk({
  String id = 'v1',
  int? number,
  String? ort,
  String status = 'aktiv',
}) =>
    HiveModel(
      id: id,
      number: number,
      qrId: 'qr-$id',
      location: ort,
      status: status,
      createdAt: DateTime(2020, 1, 1),
    );

HiveActionModel _ernte({
  String id = 'e1',
  String volk = 'v1',
  required DateTime wann,
  double? kg = 20,
  String? einheit = 'kg',
}) =>
    HiveActionModel(
      id: id,
      hiveId: volk,
      date: wann,
      type: HiveActionTypes.harvest,
      amount: kg,
      unit: einheit,
      createdAt: wann,
    );

HiveActionModel _umzug({
  String id = 'u1',
  String volk = 'v1',
  required DateTime wann,
  String? vonOrt,
}) =>
    HiveActionModel(
      id: id,
      hiveId: volk,
      date: wann,
      type: HiveActionTypes.moved,
      fromLocation: vonOrt,
      createdAt: wann,
    );

HarvestYear _bilanz(
  List<HiveModel> voelker,
  List<HiveActionModel> massnahmen,
  int jahr,
) =>
    HarvestYearService.of(hives: voelker, actions: massnahmen, year: jahr);

void main() {
  group('Was als Kilo zählt', () {
    test('kg, in jeder Schreibweise', () {
      expect(HarvestYearService.isKg('kg'), isTrue);
      expect(HarvestYearService.isKg('KG'), isTrue);
      expect(HarvestYearService.isKg(' kg '), isTrue);
    });

    // Kilo ist die Vorbelegung der Ernte: Wer das Feld leer lässt, meint
    // Kilo.
    test('eine leere Einheit auch', () {
      expect(HarvestYearService.isKg(''), isTrue);
      expect(HarvestYearService.isKg(null), isTrue);
    });

    test('Eimer und Liter nicht', () {
      expect(HarvestYearService.isKg('Eimer'), isFalse);
      expect(HarvestYearService.isKg('l'), isFalse);
    });
  });

  group('Die Jahre', () {
    test('sind die Jahre mit Ernte, das jüngste zuerst', () {
      final jahre = HarvestYearService.years([
        _ernte(id: 'a', wann: DateTime(2024, 7, 1)),
        _ernte(id: 'b', wann: DateTime(2026, 6, 1)),
        _ernte(id: 'c', wann: DateTime(2026, 8, 1)),
      ]);
      expect(jahre, [2026, 2024]);
    });

    // Das Jahr steht in der Leiste, obwohl die Kilo fehlen: Sonst käme man
    // nie an den Hinweis, dass dort eine Ernte ohne Menge liegt.
    test('ein Jahr mit einer Ernte ohne Menge zählt mit', () {
      final jahre = HarvestYearService.years([
        _ernte(wann: DateTime(2025, 7, 1), kg: null),
      ]);
      expect(jahre, [2025]);
    });

    test('ein Jahr mit einer Ernte in anderer Einheit zählt mit', () {
      final jahre = HarvestYearService.years([
        _ernte(wann: DateTime(2025, 7, 1), einheit: 'Eimer'),
      ]);
      expect(jahre, [2025]);
    });

    test('ein solches Jahr steht trotzdem leer da', () {
      final j = _bilanz(
        [_volk(ort: 'Heidkamp')],
        [_ernte(wann: DateTime(2025, 7, 1), einheit: 'Eimer')],
        2025,
      );
      expect(j.isEmpty, isTrue);
      expect(j.kg, 0);
      expect(j.otherUnitCount, 1);
    });

    test('eine Wiegung ist keine Ernte', () {
      final jahre = HarvestYearService.years([
        HiveActionModel(
          id: 'w',
          hiveId: 'v1',
          date: DateTime(2025, 9, 1),
          type: HiveActionTypes.weighing,
          amount: 22,
          unit: 'kg',
          createdAt: DateTime(2025, 9, 1),
        ),
      ]);
      expect(jahre, isEmpty);
    });
  });

  group('Je Volk', () {
    test('mehrere Ernten eines Jahres kommen zusammen', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(id: 'a', wann: DateTime(2026, 6, 1), kg: 18),
          _ernte(id: 'b', wann: DateTime(2026, 7, 20), kg: 12.5),
        ],
        2026,
      );
      expect(j.kg, 30.5);
      expect(j.rows.single.times, 2);
      expect(j.times, 2);
    });

    test('die neueste Ernte steht vorn', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(id: 'alt', wann: DateTime(2026, 6, 1)),
          _ernte(id: 'neu', wann: DateTime(2026, 7, 20)),
        ],
        2026,
      );
      expect(j.rows.single.harvests.first.id, 'neu');
    });

    test('ein anderes Jahr bleibt draußen', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [_ernte(wann: DateTime(2025, 7, 1), kg: 40)],
        2026,
      );
      expect(j.kg, 0);
      expect(j.isEmpty, isTrue);
    });

    test('eine Ernte ohne Menge zählt nicht mit, steht aber da', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(id: 'a', wann: DateTime(2026, 6, 1), kg: 20),
          _ernte(id: 'b', wann: DateTime(2026, 7, 1), kg: null),
        ],
        2026,
      );
      expect(j.kg, 20);
      expect(j.times, 1);
      expect(j.withoutAmountCount, 1);
    });

    test('eine Ernte in Eimern zählt nicht mit, steht aber da', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(id: 'a', wann: DateTime(2026, 6, 1), kg: 20),
          _ernte(id: 'b', wann: DateTime(2026, 7, 1), kg: 5, einheit: 'Eimer'),
        ],
        2026,
      );
      expect(j.kg, 20);
      expect(j.otherUnitCount, 1);
    });

    test('die ergiebigsten Völker stehen vorn', () {
      final j = _bilanz(
        [
          _volk(id: 'v1', number: 1, ort: 'Zuhause'),
          _volk(id: 'v2', number: 2, ort: 'Zuhause'),
        ],
        [
          _ernte(id: 'a', volk: 'v1', wann: DateTime(2026, 6, 1), kg: 10),
          _ernte(id: 'b', volk: 'v2', wann: DateTime(2026, 6, 1), kg: 30),
        ],
        2026,
      );
      expect(j.rows.first.hive.id, 'v2');
    });

    test('Völker ohne Ernte stehen am Ende, nach Nummer', () {
      final j = _bilanz(
        [
          _volk(id: 'v9', number: 9, ort: 'Zuhause'),
          _volk(id: 'v2', number: 2, ort: 'Zuhause'),
          _volk(id: 'v1', number: 1, ort: 'Zuhause'),
        ],
        [_ernte(volk: 'v9', wann: DateTime(2026, 6, 1), kg: 10)],
        2026,
      );
      expect([for (final r in j.rows) r.hive.id], ['v9', 'v1', 'v2']);
      expect(j.notHarvestedCount, 2);
      expect(j.harvestedCount, 1);
    });

    // Ein Volk ohne Nummer bekommt keine erfundene 0, es geht nach hinten.
    test('ein Volk ohne Nummer steht hinter den nummerierten', () {
      final j = _bilanz(
        [
          _volk(id: 'ohne', ort: 'Zuhause'),
          _volk(id: 'mit', number: 5, ort: 'Zuhause'),
        ],
        const [],
        2026,
      );
      expect([for (final r in j.rows) r.hive.id], ['mit', 'ohne']);
    });

    test('ein abgegebenes Volk ohne Ernte bleibt draußen', () {
      final j = _bilanz(
        [_volk(id: 'weg', ort: 'Zuhause', status: 'abgegeben')],
        const [],
        2026,
      );
      expect(j.rows, isEmpty);
    });

    // Die Kilo sind gekommen, und sie gehören ins Jahr – auch wenn das Volk
    // danach abgegeben wurde.
    test('ein abgegebenes Volk mit Ernte zählt mit', () {
      final j = _bilanz(
        [_volk(id: 'weg', ort: 'Zuhause', status: 'abgegeben')],
        [_ernte(volk: 'weg', wann: DateTime(2026, 6, 1), kg: 25)],
        2026,
      );
      expect(j.kg, 25);
      expect(j.rows.single.hive.id, 'weg');
    });

    test('der Schnitt rechnet nur die geernteten Völker', () {
      final j = _bilanz(
        [
          _volk(id: 'v1', number: 1, ort: 'Zuhause'),
          _volk(id: 'v2', number: 2, ort: 'Zuhause'),
          _volk(id: 'v3', number: 3, ort: 'Zuhause'),
        ],
        [
          _ernte(id: 'a', volk: 'v1', wann: DateTime(2026, 6, 1), kg: 10),
          _ernte(id: 'b', volk: 'v2', wann: DateTime(2026, 6, 1), kg: 30),
        ],
        2026,
      );
      expect(j.averageKg, 20);
      expect(j.weakestKg, 10);
      expect(j.bestKg, 30);
    });

    // Ohne Ernte gibt es keinen Schnitt – kein 0, das wäre eine Behauptung.
    test('ohne Ernte gibt es keinen Schnitt', () {
      final j = _bilanz([_volk(ort: 'Zuhause')], const [], 2026);
      expect(j.averageKg, isNull);
      expect(j.bestKg, isNull);
      expect(j.weakestKg, isNull);
      expect(j.isEmpty, isTrue);
    });
  });

  group('Je Stand', () {
    test('ohne Umzug zählt der Platz von heute', () {
      final j = _bilanz(
        [_volk(ort: 'Heidkamp')],
        [_ernte(wann: DateTime(2026, 6, 1), kg: 22)],
        2026,
      );
      expect(j.apiaries.single.apiary, 'Heidkamp');
      expect(j.apiaries.single.kg, 22);
      expect(j.apiaries.single.hiveCount, 1);
      expect(j.apiaries.single.times, 1);
    });

    // Der Kern dieses Builds: Das Volk schleuderte im Juli am Heidkamp und
    // kam erst im August nach Hause. Die Kilo gehören dem Heidkamp.
    test('der Stand zum Erntetag, nicht der von heute', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(wann: DateTime(2026, 7, 10), kg: 22),
          _umzug(wann: DateTime(2026, 8, 1), vonOrt: 'Heidkamp'),
        ],
        2026,
      );
      expect(j.apiaries.single.apiary, 'Heidkamp');
      expect(j.apiaries.single.kg, 22);
    });

    test('zwei Ernten an zwei Ständen teilen sich auf', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(id: 'frueh', wann: DateTime(2026, 5, 20), kg: 15),
          _umzug(id: 'u1', wann: DateTime(2026, 6, 1), vonOrt: 'Zuhause'),
          _ernte(id: 'spaet', wann: DateTime(2026, 7, 20), kg: 25),
          _umzug(id: 'u2', wann: DateTime(2026, 8, 1), vonOrt: 'Heidkamp'),
        ],
        2026,
      );
      expect(j.kg, 40);
      expect(j.apiaries.first.apiary, 'Heidkamp');
      expect(j.apiaries.first.kg, 25);
      expect(j.apiaries.last.apiary, 'Zuhause');
      expect(j.apiaries.last.kg, 15);
    });

    test('ein Volk ohne Stand bekommt eine eigene Zeile am Ende', () {
      final j = _bilanz(
        [
          _volk(id: 'v1', number: 1, ort: 'Heidkamp'),
          _volk(id: 'v2', number: 2),
        ],
        [
          _ernte(id: 'a', volk: 'v1', wann: DateTime(2026, 6, 1), kg: 10),
          _ernte(id: 'b', volk: 'v2', wann: DateTime(2026, 6, 1), kg: 99),
        ],
        2026,
      );
      expect(j.apiaries.last.apiary, '');
      expect(j.apiaries.last.label, 'ohne Stand');
      expect(j.apiaries.last.kg, 99);
      // Trotz der größeren Zahl steht „ohne Stand" hinten: Es ist kein
      // Stand, sondern das, was übrig bleibt.
      expect(j.apiaries.first.apiary, 'Heidkamp');
    });

    // Build 84 schrieb die Herkunft nur in die Notiz. Daraus wird nichts
    // zurückgelesen: Die Kilo zählen in der Jahressumme, aber bei keinem
    // Stand.
    test('ein Umzug ohne Herkunft lässt den Stand offen', () {
      final j = _bilanz(
        [_volk(ort: 'Zuhause')],
        [
          _ernte(wann: DateTime(2026, 7, 10), kg: 22),
          _umzug(wann: DateTime(2026, 8, 1)),
        ],
        2026,
      );
      expect(j.kg, 22);
      expect(j.unknownApiaryKg, 22);
      expect(j.apiaries, isEmpty);
    });

    test('zwei Völker am selben Stand werden beide gezählt', () {
      final j = _bilanz(
        [
          _volk(id: 'v1', number: 1, ort: 'Heidkamp'),
          _volk(id: 'v2', number: 2, ort: 'Heidkamp'),
        ],
        [
          _ernte(id: 'a', volk: 'v1', wann: DateTime(2026, 6, 1), kg: 10),
          _ernte(id: 'b', volk: 'v2', wann: DateTime(2026, 6, 1), kg: 20),
          _ernte(id: 'c', volk: 'v2', wann: DateTime(2026, 7, 1), kg: 5),
        ],
        2026,
      );
      expect(j.apiaries.single.hiveCount, 2);
      expect(j.apiaries.single.times, 3);
      expect(j.apiaries.single.kg, 35);
    });

    // Der ergiebigste Stand steht oben – nicht der mit dem ersten
    // Buchstaben. „Anger" käme alphabetisch vor „Heidkamp", hat aber
    // weniger im Eimer.
    test('die Stände stehen nach Kilo, nicht nach Namen', () {
      final j = _bilanz(
        [
          _volk(id: 'v1', number: 1, ort: 'Anger'),
          _volk(id: 'v2', number: 2, ort: 'Heidkamp'),
        ],
        [
          _ernte(id: 'a', volk: 'v1', wann: DateTime(2026, 6, 1), kg: 8),
          _ernte(id: 'b', volk: 'v2', wann: DateTime(2026, 6, 1), kg: 30),
        ],
        2026,
      );
      expect(j.apiaries.map((e) => e.apiary).toList(), ['Heidkamp', 'Anger']);
    });
  });

  group('Was keine Ernte ist, zählt nicht', () {
    // Eine Wiegung steht auch in Kilo am Volk. Sie ist kein Honig.
    test('eine Wiegung in Kilo ist keine Ernte', () {
      final j = _bilanz(
        [_volk(ort: 'Heidkamp')],
        [
          _ernte(id: 'e', wann: DateTime(2026, 6, 1), kg: 12),
          HiveActionModel(
            id: 'w',
            hiveId: 'v1',
            date: DateTime(2026, 10, 1),
            type: HiveActionTypes.weighing,
            amount: 40,
            unit: 'kg',
            createdAt: DateTime(2026, 10, 1),
          ),
        ],
        2026,
      );
      expect(j.kg, 12);
      expect(j.times, 1);
      expect(j.apiaries.single.kg, 12);
    });

    test('eine Fütterung in Kilo ist keine Ernte', () {
      final j = _bilanz(
        [_volk(ort: 'Heidkamp')],
        [
          HiveActionModel(
            id: 'f',
            hiveId: 'v1',
            date: DateTime(2026, 9, 1),
            type: HiveActionTypes.feeding,
            amount: 15,
            unit: 'kg',
            createdAt: DateTime(2026, 9, 1),
          ),
        ],
        2026,
      );
      expect(j.isEmpty, isTrue);
      expect(j.kg, 0);
      expect(HarvestYearService.years([
        HiveActionModel(
          id: 'f',
          hiveId: 'v1',
          date: DateTime(2026, 9, 1),
          type: HiveActionTypes.feeding,
          amount: 15,
          unit: 'kg',
          createdAt: DateTime(2026, 9, 1),
        ),
      ]), isEmpty);
    });
  });

  group('Der Vorjahresvergleich', () {
    final voelker = [_volk(id: 'v1', number: 1, ort: 'Heidkamp')];
    final massnahmen = [
      _ernte(id: 'alt', wann: DateTime(2025, 7, 1), kg: 18),
      _ernte(id: 'neu', wann: DateTime(2026, 7, 1), kg: 25),
    ];

    test('steht am Volk', () {
      final j = _bilanz(voelker, massnahmen, 2026);
      expect(j.rows.single.previousKg, 18);
      expect(j.rows.single.difference, 7);
    });

    test('steht am Stand', () {
      final j = _bilanz(voelker, massnahmen, 2026);
      expect(j.apiaries.single.previousKg, 18);
      expect(j.apiaries.single.difference, 7);
    });

    test('steht an der Jahressumme', () {
      final j = _bilanz(voelker, massnahmen, 2026);
      expect(j.previousKg, 18);
      expect(j.difference, 7);
    });

    // Kein 0: „im Vorjahr nicht geerntet" und „im Vorjahr null Kilo" sind
    // zwei verschiedene Auskünfte.
    test('fehlt, wo es kein Vorjahr gibt', () {
      final j = _bilanz(voelker, [massnahmen.last], 2026);
      expect(j.previousKg, isNull);
      expect(j.difference, isNull);
      expect(j.rows.single.previousKg, isNull);
      expect(j.apiaries.single.previousKg, isNull);
    });

    test('weniger als im Vorjahr zählt negativ', () {
      final j = _bilanz(voelker, massnahmen, 2025);
      expect(j.previousKg, isNull);
      final zurueck = _bilanz(voelker, [
        _ernte(id: 'alt', wann: DateTime(2025, 7, 1), kg: 30),
        _ernte(id: 'neu', wann: DateTime(2026, 7, 1), kg: 10),
      ], 2026);
      expect(zurueck.difference, -20);
    });

    // Genau die Zeile, die man sucht: Der Stand brachte dieses Jahr nichts.
    test('ein Stand nur aus dem Vorjahr steht mit 0 kg da', () {
      final j = _bilanz(
        [
          _volk(id: 'v1', number: 1, ort: 'Zuhause'),
        ],
        [
          _ernte(id: 'alt', wann: DateTime(2025, 7, 10), kg: 40),
          _umzug(wann: DateTime(2025, 9, 1), vonOrt: 'Moorrand'),
          _ernte(id: 'neu', wann: DateTime(2026, 7, 10), kg: 30),
        ],
        2026,
      );
      final moorrand =
          j.apiaries.firstWhere((s) => s.apiary == 'Moorrand');
      expect(moorrand.kg, 0);
      expect(moorrand.previousKg, 40);
      expect(moorrand.difference, -40);
      expect(moorrand.hiveCount, 0);
      expect(moorrand.times, 0);
    });

    test('gleich viel ist ein Unterschied von null', () {
      final j = _bilanz(voelker, [
        _ernte(id: 'alt', wann: DateTime(2025, 7, 1), kg: 20),
        _ernte(id: 'neu', wann: DateTime(2026, 7, 1), kg: 20),
      ], 2026);
      expect(j.difference, 0);
    });
  });
}
