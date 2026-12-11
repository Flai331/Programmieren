import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Absender-Modell: Umwandlung in die Zeile und zurück, Kopie mit
/// geänderten Feldern, die Anschrift in einer Zeile.
void main() {
  final jetzt = DateTime(2026, 12, 11, 9);

  SenderModel absender({DateTime? aktualisiert}) => SenderModel(
    id: 's-1',
    name: 'Zweigstelle Nord',
    street: 'Dorfweg 3',
    zipcode: '26123',
    city: 'Nordstadt',
    createdAt: jetzt,
    updatedAt: aktualisiert,
  );

  group('toMap und fromMap', () {
    test('die Zeile kommt unverändert zurück', () {
      final a = absender(aktualisiert: jetzt.add(const Duration(days: 2)));

      final zurueck = SenderModel.fromMap(a.toMap());

      expect(zurueck.id, a.id);
      expect(zurueck.name, a.name);
      expect(zurueck.street, a.street);
      expect(zurueck.zipcode, a.zipcode);
      expect(zurueck.city, a.city);
      expect(zurueck.createdAt, a.createdAt);
      expect(zurueck.updatedAt, a.updatedAt);
    });

    test('toMap nutzt die Spaltennamen der Tabelle', () {
      final m = absender().toMap();

      expect(m.keys.toSet(), {
        'id',
        'name',
        'street',
        'zipcode',
        'city',
        'created_at',
        'updated_at',
      });
      expect(m['updated_at'], isNull);
    });

    test('fehlende Texte in der Zeile werden leere Texte', () {
      final a = SenderModel.fromMap({
        'id': 's-2',
        'name': null,
        'street': null,
        'zipcode': null,
        'city': null,
        'created_at': jetzt.toIso8601String(),
        'updated_at': null,
      });

      expect(a.name, '');
      expect(a.street, '');
      expect(a.zipcode, '');
      expect(a.city, '');
      expect(a.updatedAt, isNull);
    });
  });

  group('copyWith', () {
    test('ändert nur die angegebenen Felder und behält Kennung und Anlage', () {
      final spaeter = jetzt.add(const Duration(days: 1));

      final kopie = absender().copyWith(city: 'Neustadt', updatedAt: spaeter);

      expect(kopie.city, 'Neustadt');
      expect(kopie.name, 'Zweigstelle Nord');
      expect(kopie.street, 'Dorfweg 3');
      expect(kopie.zipcode, '26123');
      expect(kopie.id, 's-1');
      expect(kopie.createdAt, jetzt);
      expect(kopie.updatedAt, spaeter);
    });

    test('ohne Angaben bleibt alles gleich, auch updatedAt', () {
      final a = absender();

      final kopie = a.copyWith();

      expect(kopie.toMap(), a.toMap());
    });
  });

  group('oneLine', () {
    test('Name, Straße und Ort mit Trennpunkten', () {
      expect(
        absender().oneLine,
        'Zweigstelle Nord · Dorfweg 3 · 26123 Nordstadt',
      );
    });
  });
}
