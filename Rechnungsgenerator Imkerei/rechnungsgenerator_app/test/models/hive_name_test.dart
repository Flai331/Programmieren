import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/models.dart';

/// Wie ein Volk heißt.
///
/// Wunsch vom 03.12.2026: „der Name aus der Nummer, Abkürzung des
/// Aufstellungsorts und dem Standort erstellt werden (1 WS Zuhause)".
/// Die Nummer zählt je Stand, das Kürzel hängt am Aufstellungsort – und
/// der Name ist nirgends gespeichert, sondern immer gerade gebildet.
HiveModel _hive({
  int? number = 1,
  String? name,
  String? location,
  String? position,
}) =>
    HiveModel(
      id: 'h1',
      number: number,
      name: name,
      qrId: 'qr-h1',
      location: location,
      position: position,
      createdAt: DateTime(2026, 8, 23),
    );

void main() {
  setUp(() {
    PlaceShorts.use({'Wirtschaftsstand': 'WS', 'Reihe 2': 'R2'});
  });

  tearDown(() => PlaceShorts.use(const {}));

  group('Name aus Nummer, Kürzel und Standort', () {
    test('setzt sich aus den drei Teilen zusammen', () {
      final h = _hive(location: 'Zuhause', position: 'Wirtschaftsstand');
      expect(h.derivedName, '1 WS Zuhause');
      expect(h.effectiveName, '1 WS Zuhause');
      expect(h.usesDerivedName, isTrue);
    });

    test('ohne Kürzel steht der Aufstellungsort ganz da', () {
      // Geraten wird nicht: Solange niemand ein Kürzel eingetippt hat,
      // steht der Ort selbst im Namen.
      final h = _hive(location: 'Zuhause', position: 'Buchenweg');
      expect(h.derivedName, '1 Buchenweg Zuhause');
    });

    test('nur Standort reicht aus', () {
      expect(_hive(location: 'Wiese am Bach').derivedName, '1 Wiese am Bach');
    });

    test('nur Aufstellungsort reicht aus', () {
      expect(_hive(position: 'Reihe 2').derivedName, '1 R2');
    });

    test('ohne Nummer bleibt der Ort', () {
      final h =
          _hive(number: null, location: 'Zuhause', position: 'Reihe 2');
      expect(h.derivedName, 'R2 Zuhause');
    });

    test('Leerzeichen zählen nicht als Angabe', () {
      final h = _hive(location: '   ', position: '  ');
      expect(h.derivedName, '', reason: 'die Nummer allein ist kein Name');
      expect(h.usesDerivedName, isFalse);
      expect(h.effectiveName, 'Volk #1');
    });

    test('ohne Ortsangaben bleibt die Nummer', () {
      expect(_hive().effectiveName, 'Volk #1');
      expect(_hive(number: null).effectiveName, 'Volk');
    });

    test('Groß- und Kleinschreibung des Ortes trifft das Kürzel', () {
      expect(_hive(position: 'wirtschaftsstand').derivedName, '1 WS');
      expect(_hive(position: ' Wirtschaftsstand ').derivedName, '1 WS');
    });
  });

  group('Name zieht bei einem Ortswechsel mit', () {
    test('neuer Standort ändert den Namen', () {
      final vorher = _hive(location: 'Zuhause', position: 'Wirtschaftsstand');
      final nachher = vorher.copyWith(location: 'Rapsfeld');

      expect(vorher.effectiveName, '1 WS Zuhause');
      expect(nachher.effectiveName, '1 WS Rapsfeld');
    });

    test('neuer Aufstellungsort ändert das Kürzel im Namen', () {
      final nachher = _hive(location: 'Zuhause', position: 'Wirtschaftsstand')
          .copyWith(position: 'Reihe 2');
      expect(nachher.effectiveName, '1 R2 Zuhause');
    });

    test('ein neues Kürzel ändert alle Namen an diesem Ort', () {
      final h = _hive(location: 'Zuhause', position: 'Wirtschaftsstand');
      PlaceShorts.use({'Wirtschaftsstand': 'West'});
      expect(h.effectiveName, '1 West Zuhause');
    });

    test('der Name wird nicht gespeichert, sondern gebildet', () {
      // Sonst bliebe im Datensatz ein veralteter Name stehen.
      final h = _hive(location: 'Zuhause', position: 'Wirtschaftsstand');
      expect(h.toMap()['name'], isNull);
      expect(h.toMap()['location'], 'Zuhause');
      expect(h.toMap()['position'], 'Wirtschaftsstand');
    });
  });

  group('Eigener Name hat Vorrang', () {
    test('übersteuert den gebildeten Namen', () {
      final h = _hive(
          name: 'Zuchtvolk Anna',
          location: 'Zuhause',
          position: 'Wirtschaftsstand');
      expect(h.effectiveName, 'Zuchtvolk Anna');
      expect(h.usesDerivedName, isFalse);
    });

    test('bleibt bei einem Ortswechsel stehen', () {
      final nachher = _hive(
        name: 'Zuchtvolk Anna',
        location: 'Zuhause',
        position: 'Wirtschaftsstand',
      ).copyWith(location: 'Rapsfeld');
      expect(nachher.effectiveName, 'Zuchtvolk Anna');
    });

    test('leerer Name fällt auf den gebildeten zurück', () {
      final h = _hive(name: '  ', location: 'Zuhause');
      expect(h.effectiveName, '1 Zuhause');
      expect(h.usesDerivedName, isTrue);
    });
  });

  group('displayLabel', () {
    test('der gebildete Name steht ohne „#" davor', () {
      // Die Nummer steht schon im Namen – und am nächsten Stand wäre
      // „#5" eine andere als die 5 im Namen.
      final h = _hive(number: 5, location: 'Zuhause', position: 'Reihe 2');
      expect(h.displayLabel, '5 R2 Zuhause');
    });

    test('ein eigener Name bekommt die Nummer davor', () {
      final h = _hive(number: 5, name: 'Lotte', location: 'Zuhause');
      expect(h.displayLabel, '#5 · Lotte');
    });

    test('ohne Ortsangabe nur die Nummer', () {
      expect(_hive(number: 5).displayLabel, '#5');
    });

    test('ganz ohne Angaben', () {
      expect(_hive(number: null).displayLabel, 'Volk');
    });
  });

  group('Datenbank-Umlauf', () {
    test('Aufstellungsort übersteht toMap/fromMap', () {
      final h = _hive(location: 'Zuhause', position: 'Wirtschaftsstand');
      final gelesen = HiveModel.fromMap(h.toMap());
      expect(gelesen.location, 'Zuhause');
      expect(gelesen.position, 'Wirtschaftsstand');
      expect(gelesen.effectiveName, '1 WS Zuhause');
    });

    test('Datensatz ohne Aufstellungsort bleibt lesbar', () {
      // So sehen Völker aus, die vor der Migration angelegt wurden.
      final map = _hive(location: 'Zuhause').toMap()..remove('position');
      final gelesen = HiveModel.fromMap(map);
      expect(gelesen.position, isNull);
      expect(gelesen.effectiveName, '1 Zuhause');
    });
  });

  group('Das Kürzel selbst', () {
    test('leere Kürzel zählen nicht', () {
      PlaceShorts.use({'Wirtschaftsstand': '  ', '  ': 'WS'});
      expect(PlaceShorts.of('Wirtschaftsstand'), isNull);
      expect(PlaceShorts.all, isEmpty);
    });

    test('ein unbekannter Ort hat keines', () {
      expect(PlaceShorts.of('Buchenweg'), isNull);
      expect(PlaceShorts.of(null), isNull);
    });
  });
}
