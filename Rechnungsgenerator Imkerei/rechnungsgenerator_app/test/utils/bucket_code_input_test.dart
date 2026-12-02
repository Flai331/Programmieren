import 'package:beebrain/utils/bucket_code.dart';
import 'package:beebrain/utils/bucket_code_input.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Bindestriche setzt das Feld selbst – aber nur die, die der Code
/// hergibt.
void main() {
  const formatierer = BucketCodeInputFormatter();

  /// Einen Tastendruck nachstellen: Was stünde im Feld, wenn aus [alt]
  /// durch Tippen [neu] würde?
  TextEditingValue tippe(String alt, String neu, {int? cursor}) {
    return formatierer.formatEditUpdate(
      TextEditingValue(
        text: alt,
        selection: TextSelection.collapsed(offset: alt.length),
      ),
      TextEditingValue(
        text: neu,
        selection: TextSelection.collapsed(offset: cursor ?? neu.length),
      ),
    );
  }

  group('Die Striche stehen da, wo der Code sie hat', () {
    test('Kürzel, Jahr und Nummer werden getrennt', () {
      expect(BucketCodeInputFormatter.format('FR26002'), 'FR-26-002');
    });

    test('Klein getippt wird groß – wie der Code auf dem Deckel', () {
      expect(BucketCodeInputFormatter.format('fr26002'), 'FR-26-002');
    });

    test('Wer schon Striche tippt, bekommt keine doppelten', () {
      expect(BucketCodeInputFormatter.format('FR-26-002'), 'FR-26-002');
      expect(BucketCodeInputFormatter.format('FR--26--002'), 'FR-26-002');
    });

    test('Leerzeichen und Punkte zählen wie Striche', () {
      expect(BucketCodeInputFormatter.format('fr 26.002'), 'FR-26-002');
    });

    test('Jahr und Nummer ohne Kürzel', () {
      expect(BucketCodeInputFormatter.format('26042'), '26-042');
    });

    test('Das Ergebnis liest die App auch wieder als denselben Eimer', () {
      // Der eigentliche Punkt: Die Striche dürfen den Abgleich nicht
      // verändern. Täten sie es, wäre das Feld hübscher und kaputt.
      expect(
        BucketCode.normalize(BucketCodeInputFormatter.format('fr26002')),
        BucketCode.normalize('FR-26-002'),
      );
    });
  });

  group('Wo der Code keinen Strich hergibt, steht keiner', () {
    test('Drei Ziffern bleiben drei Ziffern', () {
      // Ein Strich davor wäre eine Behauptung über ein Schleuderjahr,
      // das gar nicht dasteht.
      expect(BucketCodeInputFormatter.format('042'), '042');
    });

    test('Vier Ziffern sind noch der Zähler allein', () {
      expect(BucketCodeInputFormatter.format('1234'), '1234');
    });

    test('Kürzel und alte Nummer ohne Jahr', () {
      expect(BucketCodeInputFormatter.format('SO042'), 'SO-042');
    });

    test('Mehr als sechs Ziffern ist keine Eimernummer', () {
      expect(BucketCodeInputFormatter.format('1234567'), '1234567');
    });

    test('Buchstaben mitten in den Ziffern werden nicht zerlegt', () {
      expect(BucketCodeInputFormatter.format('FR26A02'), 'FR26A02');
    });

    test('Nur das Kürzel steht für sich', () {
      expect(BucketCodeInputFormatter.format('FR'), 'FR');
    });

    test('Nichts bleibt nichts', () {
      expect(BucketCodeInputFormatter.format(''), '');
      expect(BucketCodeInputFormatter.format('---'), '');
    });
  });

  group('Beim Tippen wandert der Cursor mit', () {
    test('Nach dem letzten Zeichen steht er hinten', () {
      final wert = tippe('FR-26-00', 'FR-26-002');
      expect(wert.text, 'FR-26-002');
      expect(wert.selection.baseOffset, 'FR-26-002'.length);
    });

    test('Der neu gesetzte Strich schiebt ihn nicht nach links', () {
      // Aus `FR-2600` wird durch die siebte Ziffer `FR-26-002`: Es kommt
      // ein Zeichen dazu, das der Imker nicht getippt hat. Der Cursor
      // gehört trotzdem hinter seine Ziffer.
      final wert = tippe('FR-2600', 'FR-26002');
      expect(wert.text, 'FR-26-002');
      expect(wert.selection.baseOffset, 'FR-26-002'.length);
    });

    test('Mitten im Text bleibt er an seinem Zeichen', () {
      // Aus `FR-26-02` wird mit einer eingefügten 0 an Stelle 7
      // `FR-26-002`; der Cursor steht danach hinter dieser 0.
      final wert = tippe('FR-26-02', 'FR-26-002', cursor: 8);
      expect(wert.text, 'FR-26-002');
      expect(wert.selection.baseOffset, 8);
    });
  });

  group('Löschen bleibt Löschen', () {
    test('Rückwärts über einen Strich nimmt das Zeichen davor mit', () {
      // Der Fehler, den fast jeder solche Formatierer hat: Der Strich
      // kommt sofort zurück, die Taste tritt auf der Stelle, und der
      // Code lässt sich nicht mehr zurückbauen.
      final wert = tippe('FR-26-002', 'FR-26002', cursor: 5);
      expect(wert.text, 'FR-2002',
          reason: 'die 6 vor dem Strich ist weg, nicht nur der Strich');
    });

    test('Ein Zeichen löschen löscht genau eines', () {
      final wert = tippe('FR-26-002', 'FR-26-00');
      expect(wert.text, 'FR-2600');
    });

    test('Rückwärts bis auf nichts geht durch', () {
      var text = 'FR-26-002';
      for (var i = 0; i < 20 && text.isNotEmpty; i++) {
        final wert = tippe(text, text.substring(0, text.length - 1));
        expect(wert.text.length, lessThan(text.length),
            reason: 'bei „$text" ging es nicht weiter');
        text = wert.text;
      }
      expect(text, isEmpty);
    });
  });
}
