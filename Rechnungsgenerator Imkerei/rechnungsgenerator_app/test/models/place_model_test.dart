import 'package:beebrain/models/place_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reine Modelltests für [PlaceSplit] und [PlaceModel].
///
/// Festgenagelt wird, was eine Mutationsrunde bisher nicht gefangen hat:
/// die Regel „eine 0 oder eine unlesbare Zahl ist keine Platznummer" und die
/// Vorgabe `wennLeer: true` beim Lesen des Lagerort-Hakens.
void main() {
  group('PlaceSplit', () {
    test('liest die Zahl am Ende als Platznummer', () {
      final s = PlaceSplit.of('Keller', 'Regal 1');
      expect(s.name, 'Keller Regal');
      expect(s.number, 1);
    });

    test('ist die 0 am Ende keine Nummer, bleibt sie im Namen', () {
      // Gezählt wird ab 1. Eine 0 ist kein Fach, also steht sie als Text im
      // Ortsnamen und die Nummer bleibt leer.
      final s = PlaceSplit.of('Keller', 'Regal 0');
      expect(s.name, 'Keller Regal 0');
      expect(s.number, isNull);
    });

    test('ist eine 0 allein keine Nummer', () {
      // Auch ohne Text davor: die 0 ist kein Fach, sie bleibt im Namen.
      final s = PlaceSplit.of('Keller', '0');
      expect(s.name, 'Keller 0');
      expect(s.number, isNull);
    });

    test('ist eine Zahl, die nicht am Ende steht, keine Nummer', () {
      final s = PlaceSplit.of('Keller', 'Regal 1 oben');
      expect(s.name, 'Keller Regal 1 oben');
      expect(s.number, isNull);
    });

    test('ist eine Zahl ohne Leerzeichen davor ein Teil des Namens', () {
      // „Regal1" ist ein Name, keine Nummer: die Zahl braucht ein Leerzeichen.
      final s = PlaceSplit.of('Keller', 'Regal1');
      expect(s.name, 'Keller Regal1');
      expect(s.number, isNull);
    });

    test('ist ein Platz aus nur einer Zahl die Nummer, der Ort bleibt', () {
      final s = PlaceSplit.of('Keller', '3');
      expect(s.name, 'Keller');
      expect(s.number, 3);
    });

    test('hat ein leerer Platz weder Nummer noch Zusatz', () {
      final leerText = PlaceSplit.of('Keller', '');
      expect(leerText.name, 'Keller');
      expect(leerText.number, isNull);

      final ohneText = PlaceSplit.of('Keller', null);
      expect(ohneText.name, 'Keller');
      expect(ohneText.number, isNull);
    });

    test('ist ohne Ort und ohne Platz der Name leer', () {
      final s = PlaceSplit.of(null, null);
      expect(s.isEmpty, isTrue);
    });

    test('wird ein leerer Ort vom Platz allein getragen', () {
      final s = PlaceSplit.of('', 'Regal 2');
      expect(s.name, 'Regal');
      expect(s.number, 2);
    });

    test('schneidet Leerzeichen an beiden Enden ab', () {
      final s = PlaceSplit.of('  Keller  ', '  Regal 1  ');
      expect(s.name, 'Keller Regal');
      expect(s.number, 1);
    });

    test('ist eine sehr lange Ziffernkette keine Nummer', () {
      // Die Regel lässt höchstens sechs Stellen zu; sieben Stellen bleiben
      // im Namen stehen.
      final s = PlaceSplit.of('Keller', 'Regal 1234567');
      expect(s.number, isNull);
      expect(s.name, contains('1234567'));
      expect(s.name, 'Keller Regal 1234567');
    });
  });

  group('PlaceModel.fromMap', () {
    Map<String, dynamic> karte({Map<String, dynamic> extra = const {}}) => {
          'id': 'ort-1',
          'name': 'Keller Regal',
          'created_at': '2026-03-04T10:30:00.000',
          ...extra,
        };

    test('ist ein Ort ohne Spalte stores ein Lagerort', () {
      // Eine Zeile ohne jede Angabe zum Haken ist ein Lagerort: lieber
      // zeigt der Ort sich in der Auswahl, als dass ein Eimer nicht
      // einzulagern ist.
      final ort = PlaceModel.fromMap(karte());
      expect(ort.stores, isTrue);
    });

    test('liest stores 0 als kein Lagerort', () {
      final ort = PlaceModel.fromMap(karte(extra: {'stores': 0}));
      expect(ort.stores, isFalse);
    });

    test('liest stores 1 als Lagerort', () {
      final ort = PlaceModel.fromMap(karte(extra: {'stores': 1}));
      expect(ort.stores, isTrue);
    });

    test('macht einen unbekannten Ablauf zu keinem Ablauf', () {
      final ort = PlaceModel.fromMap(karte(extra: {'flow': 'quatsch'}));
      expect(ort.flow, isNull);
      expect(ort.works, isFalse);
    });

    test('behält einen bekannten Ablauf', () {
      final ort = PlaceModel.fromMap(karte(extra: {'flow': 'waermeschrank'}));
      expect(ort.flow, PlaceFlows.warmer);
      expect(ort.works, isTrue);
    });

    test('ist ein fehlendes sort_order 0', () {
      final ort = PlaceModel.fromMap(karte());
      expect(ort.sortOrder, 0);
    });
  });

  group('PlaceModel toMap und fromMap', () {
    test('sind umkehrbar bei allen Feldern', () {
      final original = PlaceModel(
        id: 'ort-7',
        name: 'Wärmeschrank',
        stores: false,
        flow: PlaceFlows.warmer,
        note: 'Hinten links',
        sortOrder: 4,
        createdAt: DateTime(2026, 3, 4, 10, 30),
        updatedAt: DateTime(2026, 5, 6, 8, 15),
      );

      final zurueck = PlaceModel.fromMap(original.toMap());

      expect(zurueck.id, original.id);
      expect(zurueck.name, original.name);
      expect(zurueck.stores, original.stores);
      expect(zurueck.flow, original.flow);
      expect(zurueck.note, original.note);
      expect(zurueck.sortOrder, original.sortOrder);
      expect(zurueck.createdAt, original.createdAt);
      expect(zurueck.updatedAt, original.updatedAt);
    });
  });

  group('PlaceModel.copyWith', () {
    final ort = PlaceModel(
      id: 'ort-9',
      name: 'Abfüllplatz',
      stores: false,
      flow: PlaceFlows.bottling,
      createdAt: DateTime(2026, 3, 4),
    );

    test('mit flowLoeschen nimmt den Ablauf weg', () {
      final ohneAblauf = ort.copyWith(flowLoeschen: true);
      expect(ohneAblauf.flow, isNull);
      expect(ohneAblauf.works, isFalse);
    });

    test('mit stores lässt den Namen stehen', () {
      final geaendert = ort.copyWith(stores: true);
      expect(geaendert.name, 'Abfüllplatz');
      expect(geaendert.stores, isTrue);
    });
  });
}
