import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/apiary_model.dart';

/// Der Bienenstand und seine Koordinaten.
///
/// Die Koordinate wird aus dem gelesen, was der Imker eintippt. Was sich
/// nicht eindeutig als zwei Zahlen lesen lässt, wird abgelehnt — ein Stand
/// an der falschen Stelle ist schlimmer als ein Stand ohne Koordinate.
void main() {
  group('Coordinates.parse', () {
    test('Breite, Komma, Länge — wie aus der Karte kopiert', () {
      final c = Coordinates.parse('52.1234, 9.5678');
      expect(c, isNotNull);
      expect(c!.latitude, 52.1234);
      expect(c.longitude, 9.5678);
    });

    test('Leerzeichen statt Komma ergibt dieselbe Koordinate', () {
      final c = Coordinates.parse('52.1234 9.5678');
      expect(c!.latitude, 52.1234);
      expect(c.longitude, 9.5678);
    });

    test('deutsche Dezimalkommas ohne Trennkomma', () {
      final c = Coordinates.parse('52,1234 9,5678');
      expect(c!.latitude, 52.1234);
      expect(c.longitude, 9.5678);
    });

    test('Schrägstrich als Trenner wird wie Leerzeichen gelesen', () {
      final c = Coordinates.parse('52.1234 / 9.5678');
      expect(c!.latitude, 52.1234);
      expect(c.longitude, 9.5678);
    });

    test('leer, nur Leerzeichen und null sind keine Koordinate', () {
      expect(Coordinates.parse(null), isNull);
      expect(Coordinates.parse(''), isNull);
      expect(Coordinates.parse('   '), isNull);
    });

    test('eine einzige Zahl ist keine Koordinate', () {
      expect(Coordinates.parse('52.1234'), isNull);
    });

    test('drei Zahlen sind keine Koordinate', () {
      expect(Coordinates.parse('52.1 9.5 3'), isNull);
    });

    test('Buchstaben sind keine Koordinate', () {
      expect(Coordinates.parse('Hausstand'), isNull);
      expect(Coordinates.parse('52.1 Nord'), isNull);
    });

    test('drei Kommas sind mehrdeutig und werden abgelehnt', () {
      expect(Coordinates.parse('52,1234, 9,5678'), isNull);
    });

    test('Breite außerhalb von −90..90 wird abgelehnt', () {
      expect(Coordinates.parse('90.0001, 9.5'), isNull);
      expect(Coordinates.parse('-90.0001, 9.5'), isNull);
    });

    test('Länge außerhalb von −180..180 wird abgelehnt', () {
      expect(Coordinates.parse('52.1, 180.0001'), isNull);
      expect(Coordinates.parse('52.1, -180.0001'), isNull);
    });

    test('die Grenzwerte selbst gehen durch', () {
      final oben = Coordinates.parse('90, 180');
      expect(oben, isNotNull);
      expect(oben!.latitude, 90);
      expect(oben.longitude, 180);

      final unten = Coordinates.parse('-90, -180');
      expect(unten, isNotNull);
      expect(unten!.latitude, -90);
      expect(unten.longitude, -180);
    });
  });

  group('ApiaryModel', () {
    final jetzt = DateTime(2026, 12, 4, 9);

    ApiaryModel stand({double? lat, double? lon}) => ApiaryModel(
          id: 's1',
          name: 'Hausstand',
          latitude: lat,
          longitude: lon,
          createdAt: jetzt,
        );

    test('hasCoordinates nur, wenn beide Werte da sind', () {
      expect(stand(lat: 52.1, lon: 9.5).hasCoordinates, isTrue);
      expect(stand(lat: 52.1).hasCoordinates, isFalse,
          reason: 'eine halbe Koordinate zeigt nirgendwohin');
      expect(stand(lon: 9.5).hasCoordinates, isFalse);
      expect(stand().hasCoordinates, isFalse);
    });

    test('coordinateText hat sechs Nachkommastellen', () {
      expect(stand(lat: 52.1, lon: 9.5678).coordinateText,
          '52.100000, 9.567800');
    });

    test('coordinateText ist leer ohne Koordinaten', () {
      expect(stand().coordinateText, '');
      expect(stand(lat: 52.1).coordinateText, '');
    });

    test('toMap und fromMap ergeben denselben Stand', () {
      final voll = ApiaryModel(
        id: 's2',
        name: 'Waldstand',
        address: 'Forstweg 4',
        latitude: 52.123456,
        longitude: 9.567891,
        landowner: 'Familie Muster',
        landownerNote: 'Pacht bis 2030',
        note: 'Zaun abschließen',
        sortOrder: 3,
        createdAt: jetzt,
        updatedAt: DateTime(2026, 12, 5, 10),
      );

      final zurueck = ApiaryModel.fromMap(voll.toMap());

      expect(zurueck.id, voll.id);
      expect(zurueck.name, voll.name);
      expect(zurueck.address, voll.address);
      expect(zurueck.latitude, voll.latitude);
      expect(zurueck.longitude, voll.longitude);
      expect(zurueck.landowner, voll.landowner);
      expect(zurueck.landownerNote, voll.landownerNote);
      expect(zurueck.note, voll.note);
      expect(zurueck.sortOrder, 3);
      expect(zurueck.createdAt, voll.createdAt);
      expect(zurueck.updatedAt, voll.updatedAt);
    });

    test('copyWith mit coordinatesCleared löscht beide Werte', () {
      final mit = stand(lat: 52.1, lon: 9.5);

      final ohne = mit.copyWith(coordinatesCleared: true);

      expect(ohne.latitude, isNull);
      expect(ohne.longitude, isNull);
      expect(ohne.hasCoordinates, isFalse);
    });

    test('copyWith ohne coordinatesCleared behält die Koordinaten', () {
      final mit = stand(lat: 52.1, lon: 9.5);

      final neu = mit.copyWith(name: 'Neu');

      expect(neu.name, 'Neu');
      expect(neu.latitude, 52.1);
      expect(neu.longitude, 9.5);
    });
  });
}
