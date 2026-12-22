import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was beim Umsetzen gerechnet wird – ohne Datenbank.
///
/// Der Umzug ist das einzige am Volk, was sich **nicht** ableiten lässt: Der
/// neue Platz steht am Volk, der alte nirgends. Darum muss die Spur stimmen,
/// die in den Verlauf geschrieben wird.
HiveModel _volk({
  int? number,
  String? name,
  String? ort,
  String? platz,
}) =>
    HiveModel(
      id: 'v1',
      number: number,
      name: name,
      qrId: 'qr-v1',
      location: ort,
      position: platz,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('Fortlaufende Nummern', () {
    test('zählt ab der nächsten freien weiter', () {
      expect(HiveMove.numbersFrom(5, 3), [5, 6, 7]);
    });

    test('ohne Völker am Ziel fängt es bei 1 an', () {
      expect(HiveMove.numbersFrom(1, 2), [1, 2]);
    });

    test('kein Volk, keine Nummer', () {
      expect(HiveMove.numbersFrom(8, 0), isEmpty);
    });
  });

  group('Die Spur im Verlauf', () {
    test('nennt den alten Namen und das Ziel', () {
      final spur = HiveMove.traceNote(
        _volk(number: 1, ort: 'Zuhause', platz: 'Reihe 1'),
        location: 'Heidkamp',
        position: 'Reihe 2',
        number: 3,
      );
      expect(spur, contains('Heidkamp'));
      expect(spur, contains('Reihe 2'));
      expect(spur, contains('Nr. 3'));
    });

    test('die alte Nummer steht nicht als neue dabei', () {
      final spur = HiveMove.traceNote(
        _volk(number: 1, ort: 'Zuhause'),
        location: 'Heidkamp',
        number: 1,
      );
      expect(spur, isNot(contains('Nr.')));
    });

    test('ohne Ziel heißt es „ohne Stand", nicht „nach "', () {
      final spur = HiveMove.traceNote(_volk(number: 1, ort: 'Zuhause'));
      expect(spur, contains('ohne Stand'));
      expect(spur, isNot(contains('nach')));
    });

    test('der alte Name steht drin, auch wenn er selbst vergeben war', () {
      final spur = HiveMove.traceNote(
        _volk(number: 1, name: 'Lotte', ort: 'Zuhause'),
        location: 'Heidkamp',
      );
      expect(spur, contains('Lotte'));
    });

    test('nur umnummeriert, ohne Stand: die Nummer steht als Ziel da', () {
      // Ein Volk ohne Stand bekommt eine neue Nummer. Das ist kein
      // „weggenommen": Es steht hinterher woanders in der Zählung.
      final spur = HiveMove.traceNote(_volk(number: 1), number: 5);
      expect(spur, contains('nach Nr. 5'));
      expect(spur, isNot(contains('weggenommen')));
    });

    test('nur ein Aufstellungsort, kein Stand: er steht als Ziel da', () {
      final spur = HiveMove.traceNote(
        _volk(number: 1, ort: 'Zuhause'),
        position: 'Reihe 2',
      );
      expect(spur, contains('nach Reihe 2'));
      expect(spur, isNot(contains('weggenommen')));
    });
  });

  /// Der Name wird **nicht** gespeichert, sondern bei jedem Lesen gebildet.
  /// Darum braucht der Umzug keine eigene Rechnung dafür: Stehen am Volk die
  /// neuen Werte, stimmt der Name von selbst. Bis Build 93 stand in
  /// `HiveMove.nameAfter` dieselbe Rechnung ein zweites Mal – gerufen hat sie
  /// niemand. Geprüft wird hier also das, was nach dem Umzug wirklich zählt.
  group('Der Name nach dem Umzug', () {
    setUp(() {
      // Das Kürzel hängt am Aufstellungsort, nicht am Volk.
      PlaceShorts.use({'Reihe 2': 'R2'});
      addTearDown(() => PlaceShorts.use(const {}));
    });

    test('ein eigener Name bleibt stehen', () {
      expect(
        _volk(number: 3, name: 'Lotte', ort: 'Heidkamp', platz: 'Reihe 2')
            .effectiveName,
        'Lotte',
      );
    });

    test('der gebildete Name nimmt das Kürzel des Platzes', () {
      expect(
        _volk(number: 3, ort: 'Heidkamp', platz: 'Reihe 2').effectiveName,
        '3 R2 Heidkamp',
      );
    });

    test('ohne Ort und ohne Namen bleibt „Volk #N"', () {
      expect(_volk(number: 4).effectiveName, 'Volk #4');
    });
  });

  group('Ändert sich überhaupt etwas?', () {
    final steht = _volk(number: 1, ort: 'Zuhause', platz: 'Reihe 1');

    test('derselbe Platz und dieselbe Nummer ändern nichts', () {
      expect(
        HiveMove.changesAnything(steht,
            location: 'Zuhause', position: 'Reihe 1', number: 1),
        isFalse,
      );
    });

    test('ein anderer Standort ändert etwas', () {
      expect(
        HiveMove.changesAnything(steht,
            location: 'Heidkamp', position: 'Reihe 1', number: 1),
        isTrue,
      );
    });

    test('eine andere Nummer am selben Platz ändert etwas', () {
      expect(
        HiveMove.changesAnything(steht,
            location: 'Zuhause', position: 'Reihe 1', number: 2),
        isTrue,
      );
    });

    test('keine Nummer heißt „die alte bleibt" und ändert nichts', () {
      expect(
        HiveMove.changesAnything(steht,
            location: 'Zuhause', position: 'Reihe 1'),
        isFalse,
      );
    });

    test('Leerzeichen am Rand sind kein Unterschied', () {
      expect(
        HiveMove.changesAnything(steht,
            location: ' Zuhause ', position: ' Reihe 1 ', number: 1),
        isFalse,
      );
    });

    test('vom Stand nehmen ändert etwas', () {
      expect(HiveMove.changesAnything(steht), isTrue);
    });
  });
}
