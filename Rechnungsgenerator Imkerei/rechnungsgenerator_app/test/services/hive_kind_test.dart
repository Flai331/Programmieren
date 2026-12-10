import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Art eines Volkes: drei Vorschläge, freier Text erlaubt.
void main() {
  group('normalize', () {
    test('leer heißt „nichts gesagt"', () {
      expect(HiveKinds.normalize(null), isNull);
      expect(HiveKinds.normalize(''), isNull);
      expect(HiveKinds.normalize('   '), isNull);
    });

    test('Leerzeichen rundherum fallen weg', () {
      expect(HiveKinds.normalize('  Ableger '), 'Ableger');
    });

    test('ein eigener Name bleibt, wie er ist', () {
      // Nicht kleingeschrieben, nicht zurechtgebogen: Was der Imker
      // einträgt, steht so da.
      expect(HiveKinds.normalize('Begattungskästchen'), 'Begattungskästchen');
    });
  });

  group('shortOf', () {
    test('kürzt die drei, die die App kennt', () {
      expect(HiveKinds.shortOf(HiveKinds.production), 'WV');
      expect(HiveKinds.shortOf(HiveKinds.miniplus), 'MP');
      expect(HiveKinds.shortOf(HiveKinds.nucleus), 'Ableger',
          reason: '„Ableger" ist schon kurz genug');
    });

    test('lässt fremden Text ungekürzt stehen', () {
      // Geraten wird nicht: Aus „Kunstschwarm" wird kein „KS", das
      // niemand lesen kann.
      expect(HiveKinds.shortOf('Kunstschwarm'), 'Kunstschwarm');
    });
  });

  test('die Vorschläge sind die vier aus der Skizze', () {
    // „Schwarm" steht zwischen Ableger und MiniPlus: Ein Ableger ist
    // gemacht, ein Schwarm ist gekommen – beides gehört nebeneinander.
    expect(HiveKinds.suggestions,
        ['Wirtschaftsvolk', 'Ableger', 'Schwarm', 'MiniPlus']);
  });

  test('das Volk trägt die Art durch toMap und zurück', () {
    final volk = HiveModel(
      id: 'v1',
      number: 3,
      kind: HiveKinds.miniplus,
      qrId: 'hive-abc',
      createdAt: DateTime(2026, 5, 2),
    );

    final zurueck = HiveModel.fromMap(volk.toMap());

    expect(zurueck.kind, 'MiniPlus');
    expect(volk.copyWith(kind: HiveKinds.nucleus).kind, 'Ableger');
  });
}
