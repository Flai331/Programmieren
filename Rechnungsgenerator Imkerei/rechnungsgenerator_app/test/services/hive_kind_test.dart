import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Art eines Volkes: drei Vorschläge, freier Text erlaubt.
void main() {
  group('normalize', () {
    test('leer heißt „nichts gesagt“', () {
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
          reason: '„Ableger“ ist schon kurz genug');
    });

    test('lässt fremden Text ungekürzt stehen', () {
      // Geraten wird nicht: Aus „Kunstschwarm" wird kein „KS", das
      // niemand lesen kann.
      expect(HiveKinds.shortOf('Kunstschwarm'), 'Kunstschwarm');
    });
  });

  test('die Werkseinstellung sind die vier aus der Skizze', () {
    // „Schwarm" steht zwischen Ableger und MiniPlus: Ein Ableger ist
    // gemacht, ein Schwarm ist gekommen – beides gehört nebeneinander.
    expect(HiveKinds.defaultAll,
        ['Wirtschaftsvolk', 'Ableger', 'Schwarm', 'MiniPlus']);
  });

  test('der Schlüssel ist der Name der Werkseinstellung', () {
    // Umbenennen ändert nur die Beschriftung. Stünde in `hives.kind` ein
    // Kürzel, müsste jedes Umbenennen die Spalte mit umschreiben – und
    // dabei ginge einmal etwas schief.
    for (final art in HiveKinds.defaultAll) {
      expect(HiveKinds.defaultLabels[art], art, reason: art);
    }
  });

  test('shortOf kürzt nur, was noch so heißt wie ab Werk', () {
    // Wer „Wirtschaftsvolk" in „Standvolk" umbenannt hat, will auf dem
    // Start-Bildschirm nicht „WV" lesen.
    HiveKinds.catalog.useDefaults();
    expect(HiveKinds.shortOf(HiveKinds.production), 'WV');
    expect(HiveKinds.shortOf(HiveKinds.miniplus), 'MP');

    HiveKinds.catalog.apply([
      CatalogEntry(
          catalog: Catalogs.hiveKind,
          key: HiveKinds.production,
          label: 'Standvolk',
          sortOrder: 0),
      CatalogEntry(
          catalog: Catalogs.hiveKind,
          key: HiveKinds.miniplus,
          label: HiveKinds.miniplus,
          sortOrder: 1),
    ]);
    addTearDown(HiveKinds.catalog.useDefaults);

    expect(HiveKinds.shortOf(HiveKinds.production), 'Standvolk',
        reason: 'der eigene Name geht vor dem Kürzel');
    expect(HiveKinds.shortOf(HiveKinds.miniplus), 'MP',
        reason: 'unverändert heißt weiter MP');
  });

  test('all folgt dem Verzeichnis, nicht der Werkseinstellung', () {
    // Umsortieren muss durchschlagen: Die Reihenfolge entscheidet, wie die
    // Völker unter einem Stand stehen.
    HiveKinds.catalog.apply([
      CatalogEntry(
          catalog: Catalogs.hiveKind,
          key: HiveKinds.miniplus,
          label: HiveKinds.miniplus,
          sortOrder: 0),
      CatalogEntry(
          catalog: Catalogs.hiveKind,
          key: HiveKinds.production,
          label: HiveKinds.production,
          sortOrder: 1),
      CatalogEntry(
          catalog: Catalogs.hiveKind,
          key: 'Zuchtvolk',
          label: 'Zuchtvolk',
          sortOrder: 2),
    ]);
    addTearDown(HiveKinds.catalog.useDefaults);

    expect(HiveKinds.all,
        [HiveKinds.miniplus, HiveKinds.production, 'Zuchtvolk']);
    expect(HiveKinds.all, isNot(HiveKinds.defaultAll));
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
