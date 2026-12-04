import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Rolle „Regal" am Ort-Aufkleber.
///
/// Reine Modelltests: Hier steht fest, dass die Rolle da ist, wie sie heißt,
/// dass Unbekanntes nicht als Rolle durchgeht und dass jede Rolle ihre eigene
/// Erklärung hat – sonst stünde bei zwei Rollen derselbe Satz in der Auswahl.
void main() {
  group('Die Rolle Regal', () {
    test('steht in der Liste aller Rollen', () {
      expect(ScanRoles.all, contains(ScanRoles.shelf));
    });

    test('heißt auf dem Bildschirm „Regal"', () {
      expect(ScanRoles.label(ScanRoles.shelf), 'Regal');
    });

    test('ohne Rolle heißt der Code „gewöhnlicher Ort"', () {
      expect(ScanRoles.label(null), 'gewöhnlicher Ort');
    });
  });

  group('normalize', () {
    test('lässt eine bekannte Rolle durch', () {
      expect(ScanRoles.normalize('regal'), 'regal');
    });

    test('verwirft eine unbekannte Rolle', () {
      expect(ScanRoles.normalize('quatsch'), isNull,
          reason: 'ein Wert aus einer neueren Fassung führt nicht ins Leere');
    });

    test('verwirft fehlende Rolle', () {
      expect(ScanRoles.normalize(null), isNull);
    });

    test('schneidet Leerzeichen ab, bevor geprüft wird', () {
      expect(ScanRoles.normalize('  regal  '), 'regal');
    });
  });

  group('hint', () {
    test('jede Rolle und „keine" hat einen nicht leeren Satz', () {
      for (final rolle in [...ScanRoles.all, null]) {
        expect(ScanRoles.hint(rolle).trim(), isNotEmpty,
            reason: 'Rolle: ${rolle ?? "keine"}');
      }
    });

    test('keine zwei Rollen haben denselben Satz', () {
      final saetze = <String>{
        for (final rolle in [...ScanRoles.all, null]) ScanRoles.hint(rolle),
      };
      expect(saetze, hasLength(ScanRoles.all.length + 1),
          reason: 'bei zwei gleichen Sätzen wüsste man in der Auswahl nicht, '
              'was der Aufkleber tut');
    });
  });
}
