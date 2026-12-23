import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Reihenfolge, in der Völker am Stand stehen.
///
/// Eine Regel an einer Stelle: Völkerliste, Standseite und der Durchgang am
/// Stand fragen alle [HiveOrder]. Läuft die auseinander, läuft man am Stand
/// in der falschen Richtung.
HiveModel _volk(
  String id, {
  int? number,
  String? ort,
  String? platz,
  String? art,
}) =>
    HiveModel(
      id: id,
      number: number,
      qrId: 'qr-$id',
      location: ort,
      position: platz,
      kind: art,
      createdAt: DateTime(2026, 1, 1),
    );

List<String> _ids(List<HiveModel> liste) =>
    liste.map((h) => h.id).toList(growable: false);

void main() {
  group('Reihenfolge', () {
    test('die Art steht vor dem Platz', () {
      // Am Stand sucht man die Wirtschaftsvölker beieinander: „Reihe 1"
      // zieht nicht mehr vor, nur weil sie vorn steht.
      final sortiert = HiveOrder.byApiary([
        _volk('mp1', number: 1, ort: 'Zuhause', platz: 'Reihe 1',
            art: HiveKinds.miniplus),
        _volk('wv2', number: 2, ort: 'Zuhause', platz: 'Reihe 2',
            art: HiveKinds.production),
        _volk('wv1', number: 1, ort: 'Zuhause', platz: 'Reihe 2',
            art: HiveKinds.production),
      ]);
      expect(_ids(sortiert), ['wv1', 'wv2', 'mp1']);
    });

    test('ohne Art steht hinter allen Arten', () {
      // Eine fehlende Art ist keine Art und keine erste – sonst stünde das
      // Volk, an dem noch nichts eingetragen ist, ganz oben.
      final sortiert = HiveOrder.byApiary([
        _volk('leer', number: 1, ort: 'Zuhause'),
        _volk('eigen', number: 2, ort: 'Zuhause', art: 'Zuchtvolk'),
        _volk('wv', number: 3, ort: 'Zuhause', art: HiveKinds.production),
      ]);
      expect(_ids(sortiert), ['wv', 'eigen', 'leer']);
    });

    test('der Stand geht weiter vor der Art', () {
      final sortiert = HiveOrder.byApiary([
        _volk('b', number: 1, ort: 'Zuhause', art: HiveKinds.production),
        _volk('a', number: 1, ort: 'Heidkamp', art: HiveKinds.miniplus),
      ]);
      expect(_ids(sortiert), ['a', 'b'],
          reason: 'erst der Stand, dann die Art');
    });

    test('erst Standort, dann Aufstellungsort, dann Nummer', () {
      final sortiert = HiveOrder.byApiary([
        _volk('c', number: 1, ort: 'Zuhause', platz: 'Reihe 2'),
        _volk('d', number: 2, ort: 'Zuhause', platz: 'Reihe 2'),
        _volk('a', number: 5, ort: 'Heidkamp', platz: 'Reihe 1'),
        _volk('b', number: 1, ort: 'Zuhause', platz: 'Reihe 1'),
      ]);
      expect(_ids(sortiert), ['a', 'b', 'c', 'd']);
    });

    test('Groß- und Kleinschreibung trennt keinen Stand', () {
      // Klein geschrieben steht im Alphabet hinter allen Großbuchstaben:
      // Würde die Schreibweise zählen, stünde „zuhause" als eigener Stand
      // hinter „Zuhause" — und die 1 käme nach der 2.
      final sortiert = HiveOrder.byApiary([
        _volk('zwei', number: 2, ort: 'Zuhause'),
        _volk('eins', number: 1, ort: 'zuhause'),
      ]);
      expect(_ids(sortiert), ['eins', 'zwei']);
    });

    test('auch der Aufstellungsort trennt nicht nach Schreibweise', () {
      final sortiert = HiveOrder.byApiary([
        _volk('zwei', number: 2, ort: 'Zuhause', platz: 'Reihe 1'),
        _volk('eins', number: 1, ort: 'Zuhause', platz: 'reihe 1'),
      ]);
      expect(_ids(sortiert), ['eins', 'zwei']);
    });

    test('Völker ohne Standort stehen am Ende, nicht unter „A“', () {
      final sortiert = HiveOrder.byApiary([
        _volk('ohne', number: 1),
        _volk('zett', number: 1, ort: 'Zuhause'),
        _volk('anton', number: 1, ort: 'Anton'),
      ]);
      expect(_ids(sortiert), ['anton', 'zett', 'ohne']);
    });

    test('ohne Nummer hinter die nummerierten des Platzes, nicht davor', () {
      final sortiert = HiveOrder.byApiary([
        _volk('leer', ort: 'Zuhause', platz: 'Reihe 1'),
        _volk('eins', number: 1, ort: 'Zuhause', platz: 'Reihe 1'),
      ]);
      expect(_ids(sortiert), ['eins', 'leer']);
    });

    test('Nummern werden als Zahl verglichen, nicht als Text', () {
      final sortiert = HiveOrder.byApiary([
        _volk('zehn', number: 10, ort: 'Zuhause'),
        _volk('zwei', number: 2, ort: 'Zuhause'),
      ]);
      expect(_ids(sortiert), ['zwei', 'zehn']);
    });

    test('gleiche Angaben ergeben dieselbe Reihenfolge, nicht irgendeine',
        () {
      final roh = [
        _volk('bbb', ort: 'Zuhause'),
        _volk('aaa', ort: 'Zuhause'),
      ];
      expect(_ids(HiveOrder.byApiary(roh)), ['aaa', 'bbb']);
      expect(_ids(HiveOrder.byApiary(roh.reversed)), ['aaa', 'bbb']);
    });

    test('die Vorlage bleibt unverändert', () {
      final roh = [
        _volk('b', number: 2, ort: 'Zuhause'),
        _volk('a', number: 1, ort: 'Zuhause'),
      ];
      HiveOrder.byApiary(roh);
      expect(_ids(roh), ['b', 'a']);
    });
  });

  group('Blöcke je Stand', () {
    test('Stände alphabetisch, „ohne Stand“ zuletzt', () {
      final gruppen = HiveOrder.groupByApiary([
        _volk('x', number: 1),
        _volk('z', number: 1, ort: 'Zuhause'),
        _volk('h', number: 1, ort: 'Heidkamp'),
      ]);
      expect(gruppen.keys.toList(),
          ['Heidkamp', 'Zuhause', HiveOrder.withoutApiary]);
    });

    test('in jedem Block gilt dieselbe Reihenfolge wie in der Liste', () {
      final gruppen = HiveOrder.groupByApiary([
        _volk('zwei', number: 2, ort: 'Zuhause', platz: 'Reihe 1'),
        _volk('eins', number: 1, ort: 'Zuhause', platz: 'Reihe 1'),
        _volk('reihe2', number: 1, ort: 'Zuhause', platz: 'Reihe 2'),
      ]);
      expect(_ids(gruppen['Zuhause']!), ['eins', 'zwei', 'reihe2']);
    });

    test('nach Art, und die Blöcke stehen in der Reihenfolge der Arten', () {
      final gruppen = HiveOrder.groupByKind([
        _volk('mp', number: 1, ort: 'Zuhause', art: HiveKinds.miniplus),
        _volk('ohne', number: 2, ort: 'Zuhause'),
        _volk('wv', number: 3, ort: 'Zuhause', art: HiveKinds.production),
        _volk('eigen', number: 4, ort: 'Zuhause', art: 'Zuchtvolk'),
      ]);
      expect(gruppen.keys.toList(), [
        HiveKinds.production,
        HiveKinds.miniplus,
        'Zuchtvolk',
        HiveOrder.withoutKind,
      ]);
    });

    test('kein Volk geht verloren', () {
      final voelker = [
        _volk('a', ort: 'Zuhause'),
        _volk('b'),
        _volk('c', ort: 'Heidkamp'),
      ];
      final gruppen = HiveOrder.groupByApiary(voelker);
      final gezaehlt =
          gruppen.values.fold<int>(0, (summe, liste) => summe + liste.length);
      expect(gezaehlt, voelker.length);
    });
  });
}
