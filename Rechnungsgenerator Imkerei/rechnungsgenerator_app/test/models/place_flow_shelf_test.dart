import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Ablauf Regal am Ort.
///
/// Bis Build 62 war „Regal" eine Rolle am Ort-Aufkleber (`ScanRoles`). Seit
/// Build 63 steht der Ablauf am Ort (`places.flow`, `PlaceFlows`). Reine
/// Modelltests: Hier steht fest, dass der Ablauf da ist, wie er heißt, dass
/// Unbekanntes nicht als Ablauf durchgeht und dass jeder Ablauf seine eigene
/// Erklärung hat – sonst stünde bei zwei Abläufen derselbe Satz in der Auswahl.
void main() {
  group('Der Ablauf Regal', () {
    test('steht in der Liste aller Abläufe', () {
      expect(PlaceFlows.all, contains(PlaceFlows.shelf));
    });

    test('heißt auf dem Bildschirm „Regal"', () {
      expect(PlaceFlows.label(PlaceFlows.shelf), 'Regal');
    });

    test('ohne Ablauf heißt der Ort „nur Lagerort"', () {
      expect(PlaceFlows.label(null), 'nur Lagerort');
    });

    test('auf dem Regal darf etwas liegen', () {
      expect(PlaceFlows.canStore(PlaceFlows.shelf), isTrue);
    });
  });

  group('normalize', () {
    test('lässt einen bekannten Ablauf durch', () {
      expect(PlaceFlows.normalize('regal'), 'regal');
    });

    test('verwirft einen unbekannten Ablauf', () {
      expect(PlaceFlows.normalize('quatsch'), isNull,
          reason: 'ein Wert aus einer neueren Fassung führt nicht ins Leere');
    });

    test('verwirft einen fehlenden Ablauf', () {
      expect(PlaceFlows.normalize(null), isNull);
    });

    test('schneidet Leerzeichen ab, bevor geprüft wird', () {
      expect(PlaceFlows.normalize('  regal  '), 'regal');
    });
  });

  group('hint', () {
    test('jeder Ablauf und „kein Ablauf" hat einen nicht leeren Satz', () {
      for (final ablauf in [...PlaceFlows.all, null]) {
        expect(PlaceFlows.hint(ablauf).trim(), isNotEmpty,
            reason: 'Ablauf: ${ablauf ?? "keiner"}');
      }
    });

    test('keine zwei Abläufe haben denselben Satz', () {
      final saetze = <String>{
        for (final ablauf in [...PlaceFlows.all, null])
          PlaceFlows.hint(ablauf),
      };
      expect(saetze, hasLength(PlaceFlows.all.length + 1),
          reason: 'bei zwei gleichen Sätzen wüsste man in der Auswahl nicht, '
              'was am Ort geschieht');
    });
  });
}
