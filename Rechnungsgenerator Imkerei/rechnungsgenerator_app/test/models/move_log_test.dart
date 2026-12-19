import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Wanderbuch – ohne Datenbank.
///
/// Die Regel, die hier geprüft wird: **Das Ziel wird nicht gespeichert,
/// sondern abgelesen.** Wo ein Volk nach einem Umzug stand, ist die
/// Herkunft seines nächsten Umzugs; beim letzten der Platz, an dem es heute
/// steht.
HiveModel _volk({
  String id = 'v1',
  int? number,
  String? ort,
  String? platz,
}) =>
    HiveModel(
      id: id,
      number: number,
      qrId: 'qr-$id',
      location: ort,
      position: platz,
      createdAt: DateTime(2026, 1, 1),
    );

HiveActionModel _umzug({
  String id = 'a1',
  String volk = 'v1',
  required DateTime wann,
  String? vonOrt,
  String? vonPlatz,
  int? vonNummer,
  String? notiz,
  DateTime? angelegt,
}) =>
    HiveActionModel(
      id: id,
      hiveId: volk,
      date: wann,
      type: HiveActionTypes.moved,
      fromLocation: vonOrt,
      fromPosition: vonPlatz,
      fromNumber: vonNummer,
      note: notiz,
      createdAt: angelegt ?? wann,
    );

void main() {
  group('Ein Platz', () {
    test('steht als Stand, Platz und Nummer da', () {
      const p = MovePlace(
          location: 'Zuhause', position: 'Reihe 1', number: 3);
      expect(p.label, 'Zuhause · Reihe 1 · Nr. 3');
    });

    test('ohne jede Angabe heißt es „ohne Stand"', () {
      expect(const MovePlace().label, 'ohne Stand');
      expect(const MovePlace().isEmpty, isTrue);
      expect(const MovePlace().hasApiary, isFalse);
    });

    test('ein Stand allein ist schon ein Platz', () {
      expect(const MovePlace(location: 'Heidkamp').isEmpty, isFalse);
    });

    test('eine Nummer allein ist schon ein Platz', () {
      expect(const MovePlace(number: 7).isEmpty, isFalse);
    });

    test('ein Aufstellungsort allein ist schon ein Platz', () {
      expect(const MovePlace(position: 'Reihe 2').isEmpty, isFalse);
    });

    test('was fehlt, fällt weg – erfunden wird nichts', () {
      expect(const MovePlace(location: 'Heidkamp').label, 'Heidkamp');
      expect(const MovePlace(number: 7).label, 'Nr. 7');
    });

    test('kommt vom Volk, so wie es gerade dasteht', () {
      final p = MovePlace.ofHive(
          _volk(number: 2, ort: 'Zuhause', platz: 'Reihe 1'));
      expect(p.label, 'Zuhause · Reihe 1 · Nr. 2');
    });
  });

  group('Die Herkunft an der Maßnahme', () {
    test('steht in eigenen Spalten', () {
      final a = _umzug(
          wann: DateTime(2026, 5, 1),
          vonOrt: 'Zuhause',
          vonPlatz: 'Reihe 1',
          vonNummer: 3);
      expect(a.origin!.label, 'Zuhause · Reihe 1 · Nr. 3');
    });

    test('fehlt sie ganz, gibt es keine – Umzüge aus Build 84', () {
      expect(_umzug(wann: DateTime(2026, 5, 1)).origin, isNull);
    });

    test('ein Volk ohne Stand ist nicht dasselbe wie keine Angabe', () {
      final a = _umzug(wann: DateTime(2026, 5, 1), vonOrt: '', vonPlatz: '');
      expect(a.origin, isNotNull);
      expect(a.origin!.label, 'ohne Stand');
    });

    test('steht in der Zusammenfassung – sonst bliebe die Zeile leer', () {
      final a = _umzug(wann: DateTime(2026, 5, 1), vonOrt: 'Zuhause');
      expect(a.summary, 'Von Zuhause');
    });
  });

  group('Die Kette eines Volkes', () {
    test('das Ziel ist die Herkunft des nächsten Umzugs', () {
      final volk = _volk(number: 4, ort: 'Lindenhof');
      final kette = MoveLog.chain(hive: volk, actions: [
        _umzug(
            id: 'a1',
            wann: DateTime(2026, 4, 1),
            vonOrt: 'Zuhause',
            vonNummer: 1),
        _umzug(
            id: 'a2',
            wann: DateTime(2026, 6, 1),
            vonOrt: 'Heidkamp',
            vonNummer: 2),
      ]);

      expect(kette, hasLength(2));
      expect(kette.first.from!.label, 'Zuhause · Nr. 1');
      expect(kette.first.to!.label, 'Heidkamp · Nr. 2');
    });

    test('der letzte Umzug endet dort, wo das Volk heute steht', () {
      final volk = _volk(number: 4, ort: 'Lindenhof', platz: 'Reihe 3');
      final kette = MoveLog.chain(hive: volk, actions: [
        _umzug(wann: DateTime(2026, 4, 1), vonOrt: 'Zuhause', vonNummer: 1),
      ]);

      expect(kette.single.to!.label, 'Lindenhof · Reihe 3 · Nr. 4');
    });

    test('fehlt der nächsten Zeile die Herkunft, bleibt das Ziel offen', () {
      final volk = _volk(number: 4, ort: 'Lindenhof');
      final kette = MoveLog.chain(hive: volk, actions: [
        _umzug(id: 'a1', wann: DateTime(2026, 4, 1), vonOrt: 'Zuhause'),
        // Aus Build 84: keine Spalten, die Herkunft stand nur im Text.
        _umzug(id: 'a2', wann: DateTime(2026, 6, 1)),
      ]);

      expect(kette.first.to, isNull);
      expect(kette.first.label, 'Zuhause → ?');
      expect(kette.last.from, isNull);
      expect(kette.last.label, '? → Lindenhof · Nr. 4');
    });

    test('der älteste zuerst, auch wenn sie verdreht hereinkommen', () {
      final volk = _volk(ort: 'Lindenhof');
      final kette = MoveLog.chain(hive: volk, actions: [
        _umzug(id: 'spaet', wann: DateTime(2026, 6, 1), vonOrt: 'Heidkamp'),
        _umzug(id: 'frueh', wann: DateTime(2026, 4, 1), vonOrt: 'Zuhause'),
      ]);

      expect([for (final e in kette) e.action.id], ['frueh', 'spaet']);
    });

    test('am selben Tag entscheidet, wann der Eintrag angelegt wurde', () {
      final tag = DateTime(2026, 5, 20);
      final volk = _volk(ort: 'Lindenhof');
      final kette = MoveLog.chain(hive: volk, actions: [
        // Die Kennungen stehen mit Absicht verkehrt im Alphabet: Fiele die
        // Anlagezeit weg, käme „a-nachmittags" zuerst.
        _umzug(
            id: 'a-nachmittags',
            wann: tag,
            vonOrt: 'Heidkamp',
            angelegt: DateTime(2026, 5, 20, 18)),
        _umzug(
            id: 'b-morgens',
            wann: tag,
            vonOrt: 'Zuhause',
            angelegt: DateTime(2026, 5, 20, 9)),
      ]);

      expect([for (final e in kette) e.action.id],
          ['b-morgens', 'a-nachmittags']);
      expect(kette.first.to!.label, 'Heidkamp');
    });

    test('was kein Umzug ist, fällt heraus', () {
      final volk = _volk(ort: 'Lindenhof');
      final kette = MoveLog.chain(hive: volk, actions: [
        HiveActionModel(
          id: 'durchsicht',
          hiveId: 'v1',
          date: DateTime(2026, 5, 1),
          type: HiveActionTypes.inspection,
          createdAt: DateTime(2026, 5, 1),
        ),
        _umzug(wann: DateTime(2026, 6, 1), vonOrt: 'Zuhause'),
      ]);

      expect(kette, hasLength(1));
    });

    test('Maßnahmen fremder Völker zählen nicht mit', () {
      final volk = _volk(ort: 'Lindenhof');
      final kette = MoveLog.chain(hive: volk, actions: [
        _umzug(volk: 'anderes', wann: DateTime(2026, 6, 1), vonOrt: 'X'),
      ]);

      expect(kette, isEmpty);
    });

    test('kein Umzug, keine Zeile – auch nicht der heutige Stand', () {
      expect(MoveLog.chain(hive: _volk(ort: 'Zuhause'), actions: const []),
          isEmpty);
    });

    test('die Notiz ist die des Imkers, nichts Gebautes', () {
      final kette = MoveLog.chain(hive: _volk(ort: 'Lindenhof'), actions: [
        _umzug(
            wann: DateTime(2026, 6, 1),
            vonOrt: 'Zuhause',
            notiz: 'mit dem Hänger'),
      ]);
      expect(kette.single.note, 'mit dem Hänger');
    });
  });

  group('Alle Völker zusammen', () {
    List<HiveModel> voelker() => [
          _volk(id: 'a', number: 1, ort: 'Lindenhof'),
          _volk(id: 'b', number: 2, ort: 'Zuhause'),
        ];

    List<HiveActionModel> umzuege() => [
          _umzug(
              id: 'a1', volk: 'a', wann: DateTime(2026, 4, 1),
              vonOrt: 'Zuhause', vonNummer: 1),
          _umzug(
              id: 'b1', volk: 'b', wann: DateTime(2026, 6, 15),
              vonOrt: 'Heidkamp', vonNummer: 9),
          _umzug(
              id: 'a2', volk: 'a', wann: DateTime(2025, 7, 1),
              vonOrt: 'Raps', vonNummer: 5),
        ];

    test('der neueste zuerst', () {
      final alle = MoveLog.forAll(hives: voelker(), actions: umzuege());
      expect([for (final e in alle) e.action.id], ['b1', 'a1', 'a2']);
    });

    test('jedes Volk behält seine eigene Kette', () {
      final alle = MoveLog.forAll(hives: voelker(), actions: umzuege());
      // Der ältere Umzug von a (2025) führt zum jüngeren (2026) – und nicht
      // etwa zum Umzug des anderen Volkes dazwischen.
      final aelter = alle.firstWhere((e) => e.action.id == 'a2');
      expect(aelter.to!.label, 'Zuhause · Nr. 1');
    });

    test('Völker ohne Umzug kommen gar nicht vor', () {
      final alle = MoveLog.forAll(
        hives: [...voelker(), _volk(id: 'c', number: 3, ort: 'Zuhause')],
        actions: umzuege(),
      );
      expect(alle.any((e) => e.hive.id == 'c'), isFalse);
    });

    test('die Jahre, das jüngste zuerst', () {
      final alle = MoveLog.forAll(hives: voelker(), actions: umzuege());
      expect(MoveLog.years(alle), [2026, 2025]);
    });

    test('die Stände – als Herkunft und als Ziel, alphabetisch', () {
      final alle = MoveLog.forAll(hives: voelker(), actions: umzuege());
      expect(MoveLog.apiaries(alle),
          ['Heidkamp', 'Lindenhof', 'Raps', 'Zuhause']);
    });

    test('ein Stand ohne Namen steht nicht in der Liste', () {
      final alle = MoveLog.forAll(
        hives: [_volk(id: 'a', number: 1)],
        actions: [
          _umzug(volk: 'a', wann: DateTime(2026, 4, 1), vonOrt: 'Zuhause'),
        ],
      );
      expect(MoveLog.apiaries(alle), ['Zuhause']);
    });
  });

  group('Ein Stand ist betroffen', () {
    MoveEntry eintrag() => MoveLog.chain(
          hive: _volk(number: 4, ort: 'Lindenhof'),
          actions: [
            _umzug(wann: DateTime(2026, 6, 1), vonOrt: 'Zuhause'),
          ],
        ).single;

    test('als Herkunft', () {
      expect(eintrag().touches('Zuhause'), isTrue);
    });

    test('als Ziel', () {
      expect(eintrag().touches('Lindenhof'), isTrue);
    });

    test('Groß- und Kleinschreibung spielt keine Rolle', () {
      expect(eintrag().touches('zuhause'), isTrue);
    });

    test('ein fremder Stand nicht', () {
      expect(eintrag().touches('Heidkamp'), isFalse);
    });

    test('ein leerer Name trifft nichts', () {
      expect(eintrag().touches('  '), isFalse);
    });
  });

  group('Wo ein Volk an einem Tag stand', () {
    // Das Volk steht heute Zuhause. Es kam im Juni vom Heidkamp dorthin,
    // und zum Heidkamp war es im April vom Moorrand gefahren.
    final volk = _volk(ort: 'Zuhause', platz: 'Reihe 1');
    final umzuege = [
      _umzug(id: 'a-juni', wann: DateTime(2026, 6, 15), vonOrt: 'Heidkamp'),
      _umzug(id: 'a-april', wann: DateTime(2026, 4, 10), vonOrt: 'Moorrand'),
    ];

    MovePlace? wo(DateTime tag) =>
        MoveLog.placeAt(hive: volk, actions: umzuege, date: tag);

    test('vor dem ersten Umzug: dessen Herkunft', () {
      expect(wo(DateTime(2026, 3, 1))?.location, 'Moorrand');
    });

    test('zwischen zwei Umzügen: die Herkunft des nächsten', () {
      expect(wo(DateTime(2026, 5, 1))?.location, 'Heidkamp');
    });

    test('nach dem letzten Umzug: der Platz von heute', () {
      final jetzt = wo(DateTime(2026, 8, 1));
      expect(jetzt?.location, 'Zuhause');
      expect(jetzt?.position, 'Reihe 1');
    });

    // Am Stand wird erst gearbeitet und dann gefahren: Was am Umzugstag
    // geschah, gehört noch zum alten Platz.
    test('am Tag des Umzugs: noch der alte Platz', () {
      expect(wo(DateTime(2026, 6, 15))?.location, 'Heidkamp');
    });

    test('die Uhrzeit spielt keine Rolle', () {
      expect(wo(DateTime(2026, 6, 15, 23, 59))?.location, 'Heidkamp');
    });

    test('ohne jeden Umzug: der Platz von heute', () {
      expect(
        MoveLog.placeAt(
                hive: volk, actions: const [], date: DateTime(2020, 7, 1))
            ?.location,
        'Zuhause',
      );
    });

    // Build 84 schrieb die Herkunft nur in die Notiz. Daraus wird nichts
    // zurückgelesen – dann steht da nichts, und nicht „ohne Stand".
    test('ein Umzug ohne Herkunft lässt sich nicht ablesen', () {
      expect(
        MoveLog.placeAt(
          hive: volk,
          actions: [_umzug(wann: DateTime(2026, 6, 1))],
          date: DateTime(2026, 5, 1),
        ),
        isNull,
      );
    });

    test('Maßnahmen anderer Arten ändern nichts', () {
      final mit = [
        ...umzuege,
        HiveActionModel(
          id: 'ernte',
          hiveId: 'v1',
          date: DateTime(2026, 5, 20),
          type: HiveActionTypes.harvest,
          amount: 18,
          unit: 'kg',
          createdAt: DateTime(2026, 5, 20),
        ),
      ];
      expect(
        MoveLog.placeAt(hive: volk, actions: mit, date: DateTime(2026, 5, 1))
            ?.location,
        'Heidkamp',
      );
    });
  });
}
