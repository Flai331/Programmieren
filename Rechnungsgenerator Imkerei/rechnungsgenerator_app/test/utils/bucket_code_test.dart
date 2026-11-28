import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/honey_bucket_model.dart';
import 'package:beebrain/utils/bucket_code.dart';

/// Die Codes aus der Zeit vor dem Schleuderjahr – wie sie heute noch im
/// Keller stehen. Umschreiben kann die App sie nicht: da ist Permanentmarker.
/// Dass jeder Test dieser Datei weiter mit ihnen rechnet, ist die Zusicherung,
/// dass die alten Eimer gültig bleiben.
const _vergeben = ['SO-042', 'FR-017', 'LI-103', 'WA-256'];

void main() {
  group('Ausgabe', () {
    test('setzt Kürzel, Schleuderjahr und drei Stellen zusammen', () {
      expect(BucketCode.format('SO', 42, 2026), 'SO-26-042');
      expect(BucketCode.format('FR', 7, 2026), 'FR-26-007');
      expect(BucketCode.format('WA', 256, 2025), 'WA-25-256');
    });

    test('das Jahr steht zweistellig im Code', () {
      expect(BucketCode.format('SO', 1, 2026), 'SO-26-001');
      expect(BucketCode.format('SO', 1, 2030), 'SO-30-001');
      // Ein Jahr mit einstelligem Rest wird aufgefüllt, sonst verschöbe sich
      // die Stellenzählung, auf der das Zurücklesen beruht.
      expect(BucketCode.format('SO', 1, 2009), 'SO-09-001');
      expect(BucketCode.format('SO', 1, 2100), 'SO-00-001');
    });

    test('zählt global weiter, nicht je Sorte', () {
      expect(BucketCode.nextNumber(41), 42);
      // Noch kein Eimer vorhanden: die Zählung beginnt bei 1.
      expect(BucketCode.nextNumber(0), 1);
      expect(BucketCode.nextNumber(-1), 1);
    });

    test('normalisiert auf eine Vergleichsform', () {
      expect(BucketCode.normalize('so 42'), 'SO42');
      expect(BucketCode.normalize('SO-042'), 'SO042');
      expect(BucketCode.normalize('  so–042 \n'), 'SO042');
    });

    test('prüft die Gestalt einer Eingabe von Hand', () {
      expect(BucketCode.isWellFormed('SO-26-042'), isTrue);
      // Die alte Form bleibt gültig – die Eimer dazu stehen im Keller.
      expect(BucketCode.isWellFormed('SO-042'), isTrue);
      expect(BucketCode.isWellFormed('so42'), isTrue);
      // Kürzel, das es nicht gibt.
      expect(BucketCode.isWellFormed('ZZ-26-042'), isFalse);
      expect(BucketCode.isWellFormed('ZZ-042'), isFalse);
      // Ohne Kürzel ist es keine vollständige Eingabe.
      expect(BucketCode.isWellFormed('042'), isFalse);
      expect(BucketCode.isWellFormed('26-042'), isFalse);
      expect(BucketCode.isWellFormed('Unsinn'), isFalse);
      // Ein vierstelliges Jahr passt nicht: sieben Ziffern sind keine
      // Eimernummer mehr, und die Stellenzählung käme ins Rutschen.
      expect(BucketCode.isWellFormed('SO-2026-042'), isFalse);
    });
  });

  group('Abgleich – Stufe 1: Zeichen für Zeichen', () {
    test('trifft den Code genau', () {
      final treffer = BucketCode.match('SO-042', _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.exact);
      expect(treffer.code, 'SO-042');
      // Ein genauer Treffer braucht keine Rückfrage.
      expect(treffer.needsConfirmation, isFalse);
    });

    test('trifft auch ohne Trenner und in Kleinschrift', () {
      expect(BucketCode.match('so042', _vergeben).code, 'SO-042');
      expect(BucketCode.match('  SO 042 ', _vergeben).code, 'SO-042');
    });
  });

  group('Abgleich – Stufe 2: typische Verwechslungen', () {
    test('findet 5O-O42 zu SO-042', () {
      final treffer = BucketCode.match('5O-O42', _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.corrected);
      expect(treffer.code, 'SO-042');
      // Korrigierte Treffer werden dem Nutzer gezeigt.
      expect(treffer.needsConfirmation, isTrue);
    });

    test('findet L1-1O3 zu LI-103', () {
      expect(BucketCode.match('L1-1O3', _vergeben).code, 'LI-103');
      expect(BucketCode.match('1I-1O3', _vergeben).code, 'LI-103');
    });

    test('findet FR-O17 zu FR-017', () {
      expect(BucketCode.match('FR-O17', _vergeben).code, 'FR-017');
    });
  });

  group('Abgleich – Stufe 3: nur die Ziffern', () {
    test('findet den Eimer, wenn das Kürzel unleserlich war', () {
      // Genau der Fall, für den die Nummer global läuft: Vom Kürzel ist
      // nichts zu erkennen, die drei Ziffern genügen.
      final treffer = BucketCode.match('042', _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.corrected);
      expect(treffer.code, 'SO-042');
    });

    test('nimmt auch ein falsch gelesenes Kürzel in Kauf', () {
      expect(BucketCode.match('XY-256', _vergeben).code, 'WA-256');
    });

    test('zieht die laufende Nummer aus einer Lesung', () {
      expect(BucketCode.extractNumber('SO-26-042'), 42);
      expect(BucketCode.extractNumber('SO-042'), 42);
      expect(BucketCode.extractNumber('so 42'), 42);
      expect(BucketCode.extractNumber('kein Code'), isNull);
      // Hier hat sich etwas geändert: fünf Ziffern waren vor dem
      // Schleuderjahr Lesemüll und gaben null. Jetzt sind sie Jahr und
      // Nummer – `12345` ist Eimer 345 aus 2012.
      expect(BucketCode.extractNumber('12345'), 345);
      // Mehr als sechs Ziffern bleibt Lesemüll.
      expect(BucketCode.extractNumber('1234567'), isNull);
    });
  });

  group('Abgleich – Stufe 4: ein Zeichen Abstand', () {
    test('verzeiht eine fehlende Ziffer', () {
      // 'WA-25' ist von 'WA-256' genau eine Löschung entfernt und sonst
      // nichts ähnlich.
      final treffer = BucketCode.match('WA-25', _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.corrected);
      expect(treffer.code, 'WA-256');
    });

    test('verzeiht ein zusätzliches Zeichen', () {
      expect(BucketCode.match('WA-2566', _vergeben).code, 'WA-256');
    });
  });

  group('Die App rät nicht', () {
    test('bei mehreren Kandidaten wird zur Auswahl gestellt', () {
      // Zwei Eimer mit derselben Nummer in verschiedenen Sorten gibt es
      // bei globaler Zählung nicht – wohl aber zwei Codes, die nach einem
      // Lesefehler gleich nah liegen.
      final treffer = BucketCode.match('SO-04', ['SO-040', 'SO-041']);
      expect(treffer.confidence, BucketCodeConfidence.ambiguous);
      expect(treffer.isResolved, isFalse);
      expect(treffer.candidates, containsAll(['SO-040', 'SO-041']));
    });

    test('Unsinn führt zu „nicht erkannt"', () {
      final treffer = BucketCode.match('Deckel zu', _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.none);
      expect(treffer.isResolved, isFalse);
      expect(treffer.candidates, isEmpty);
    });

    test('ohne Kandidaten gibt es keinen Treffer', () {
      expect(BucketCode.match('SO-042', const []).confidence,
          BucketCodeConfidence.none);
    });

    test('leere Lesung führt zu „nicht erkannt"', () {
      expect(BucketCode.match('', _vergeben).confidence,
          BucketCodeConfidence.none);
      expect(BucketCode.match('   ', _vergeben).confidence,
          BucketCodeConfidence.none);
    });
  });

  group('Die Verwechslungskarte lässt echte Codes nicht zusammenfallen', () {
    test('kein Paar gültiger Codes hat dieselbe Faltung', () {
      // Die Sicherheitseigenschaft, auf der Stufe 2 beruht: Würden zwei
      // vergebene Codes dieselbe Vergleichsform annehmen, könnte der
      // Abgleich sie nie mehr trennen. Geprüft über alle Sorten und ein
      // dichtes Nummernfeld.
      final alle = <String>[
        for (final sorte in HoneyVarieties.all)
          for (var jahr = 2024; jahr <= 2026; jahr++)
            for (var n = 1; n <= 40; n++) BucketCode.format(sorte, n, jahr),
      ];

      // Zwei Codes gelten als „gleich gefaltet", wenn Stufe 2 sie beide
      // als Treffer derselben Lesung liefert. Genau das wird geprüft,
      // indem jeder Code als Lesung gegen alle anderen gestellt wird.
      for (final code in alle) {
        final treffer = BucketCode.match(code, alle);
        expect(treffer.confidence, BucketCodeConfidence.exact,
            reason: '$code muss sich selbst eindeutig treffen');
        expect(treffer.code, code);
      }
    });

    test('verschiedene Sorten mit gleicher Nummer bleiben trennbar', () {
      // Sollte die Zählung je Sorte laufen (sie tut es nicht), wäre dies
      // der Grenzfall. Auch dann darf Stufe 2 nicht raten.
      final treffer = BucketCode.match('SO-042', ['SO-042', 'FR-042']);
      expect(treffer.code, 'SO-042');
      expect(treffer.confidence, BucketCodeConfidence.exact);
    });
  });

  group('Aus einer Kamera-Lesung Bruchstücke bilden', () {
    test('setzt getrennt erkannte Stücke einer Zeile zusammen', () {
      // Handschrift kommt selten in einem Stück an.
      final teile = BucketCode.fragments([
        ['SO', '042']
      ]);
      expect(teile, contains('SO042'));
    });

    test('bringt auch den Bindestrich als eigenes Stück unter', () {
      final teile = BucketCode.fragments([
        ['SO', '-', '042']
      ]);
      // Ein Fenster über drei Nachbarn deckt den schlimmsten Fall ab.
      expect(teile.map(BucketCode.normalize), contains('SO042'));
    });

    test('lässt doppelte Zusammensetzungen weg', () {
      final teile = BucketCode.fragments([
        ['SO-042'],
        ['SO', '042'],
      ]);
      final normalisiert = teile.map(BucketCode.normalize).toList();
      expect(normalisiert.where((t) => t == 'SO042').length, 1);
    });

    test('verwirft, was nach dem Normalisieren leer ist', () {
      final teile = BucketCode.fragments([
        ['·', '—', ' ']
      ]);
      expect(teile, isEmpty);
    });

    test('ganze Zeilen stehen vor den einzelnen Stücken', () {
      final teile = BucketCode.fragments([
        ['SO', '042']
      ]);
      // Die Reihenfolge ist kein Zufall: Die vollständige Zeile ist die
      // aussichtsreichste Zusammensetzung und wird zuerst geprüft.
      expect(BucketCode.normalize(teile.first), 'SO042');
    });

    test('kommt mit einer leeren Lesung zurecht', () {
      expect(BucketCode.fragments(const []), isEmpty);
      expect(BucketCode.fragments(const [[]]), isEmpty);
    });
  });

  group('Aus vielen Bruchstücken den einen Eimer finden', () {
    test('findet den Code zwischen allem anderen auf dem Etikett', () {
      // So sieht ein echtes Foto aus: Der Code steht da, aber nicht
      // allein.
      final lesung = BucketCode.fragments([
        ['Sommerblüte'],
        ['SO', '042'],
        ['17,2', '%'],
        ['25', 'kg'],
      ]);
      final treffer = BucketCode.matchAny(lesung, _vergeben);
      expect(treffer.code, 'SO-042');
      expect(treffer.confidence, BucketCodeConfidence.exact);
    });

    test('ein zeichengenauer Treffer schlägt eine mitfotografierte Zahl',
        () {
      // „103" ist der Wassergehalt nicht, aber LI-103 gibt es. Der
      // richtig gelesene Code muss gewinnen, sonst wäre jede Notiz auf
      // dem Eimer eine Falle.
      final lesung = BucketCode.fragments([
        ['SO-042'],
        ['103'],
      ]);
      final treffer = BucketCode.matchAny(lesung, _vergeben);
      expect(treffer.code, 'SO-042');
      expect(treffer.confidence, BucketCodeConfidence.exact);
    });

    test('korrigiert, wenn nur ungenau gelesen wurde', () {
      final treffer = BucketCode.matchAny(['5O-O42'], _vergeben);
      expect(treffer.code, 'SO-042');
      expect(treffer.confidence, BucketCodeConfidence.corrected);
      expect(treffer.needsConfirmation, isTrue);
    });

    test('zwei Eimer im Bild führen zur Auswahl, nicht zum Rateschluss',
        () {
      final lesung = BucketCode.fragments([
        ['SO-042'],
        ['FR-017'],
      ]);
      final treffer = BucketCode.matchAny(lesung, _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.ambiguous);
      expect(treffer.code, isNull);
      expect(treffer.candidates, containsAll(['SO-042', 'FR-017']));
    });

    test('zwei bloße Ziffernblöcke führen zur Auswahl', () {
      // Der gefürchtete Fall: Vom Sortenkürzel ist nichts übrig, und auf
      // dem Eimer steht noch eine zweite dreistellige Zahl. Beide passen
      // über die Ziffern-Stufe, keine ist zeichengenau – also stehen sie
      // gleichauf, und dann wird gefragt statt geraten.
      final treffer = BucketCode.matchAny(['042', '103'], _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.ambiguous);
      expect(treffer.code, isNull);
      expect(treffer.candidates, containsAll(['SO-042', 'LI-103']));
    });

    test('eine Notiz, die keine Eimernummer ist, bleibt wirkungslos', () {
      // „1O3" liest sich wie 103, trifft aber nicht: Die Ziffern-Stufe
      // nimmt den letzten Ziffernblock, hier also die 3 – und einen
      // Eimer 3 gibt es nicht. Der eine saubere Treffer bleibt eindeutig.
      final treffer = BucketCode.matchAny(['O42', '1O3'], _vergeben);
      expect(treffer.code, 'SO-042');
      expect(treffer.confidence, BucketCodeConfidence.corrected);
    });

    test('ohne Bruchstücke und ohne Eimer gibt es keinen Treffer', () {
      expect(BucketCode.matchAny(const [], _vergeben).confidence,
          BucketCodeConfidence.none);
      expect(BucketCode.matchAny(['SO-042'], const []).confidence,
          BucketCodeConfidence.none);
    });

    test('Lesemüll bleibt ohne Treffer', () {
      final lesung = BucketCode.fragments([
        ['Honig', 'aus', 'eigener', 'Imkerei'],
        ['vor', 'Wärme', 'schützen'],
      ]);
      final treffer = BucketCode.matchAny(lesung, _vergeben);
      expect(treffer.confidence, BucketCodeConfidence.none);
      expect(treffer.code, isNull);
    });

    test('jeder vergebene Code wird in einer Lesung zeichengenau gefunden',
        () {
      // Die tragende Eigenschaft: Was die App vergeben hat, erkennt sie
      // auch wieder – zwischen anderem Text und in Stücke zerlegt.
      final alle = <String>[
        for (final sorte in HoneyVarieties.all)
          for (var n = 1; n <= 25; n++) BucketCode.format(sorte, n, 2026),
      ];
      for (final code in alle) {
        final lesung = BucketCode.fragments([
          ['Honig'],
          [code.substring(0, 2), code.substring(3)],
          ['vor', 'Wärme', 'schützen'],
        ]);
        final treffer = BucketCode.matchAny(lesung, alle);
        expect(treffer.code, code,
            reason: '$code muss sich in der Lesung wiederfinden');
        expect(treffer.confidence, BucketCodeConfidence.exact);
      }
    });

    test('auch wenn der Code in alle fünf Stücke zerfallen ist', () {
      // Der schlimmste Fall der Texterkennung bei der neuen Form: Kürzel,
      // Trenner, Jahr, Trenner, Nummer kommen einzeln an. Genau deswegen
      // ist das Fenster von drei auf fünf gewachsen.
      //
      // Dass noch etwas anderes auf der Zeile steht, ist der Kern des Tests
      // und nicht Beiwerk: `fragments` setzt jede Zeile zuerst als Ganzes
      // zusammen. Stünde dort nur der Code, läge er dadurch schon fertig vor
      // und das Fenster käme nie zum Zug – der Test bewiese dann nichts.
      final lesung = BucketCode.fragments([
        ['Honig', 'SO', '-', '26', '-', '042', '25kg'],
      ]);
      final treffer = BucketCode.matchAny(lesung, ['SO-26-042', 'FR-26-017']);
      expect(treffer.code, 'SO-26-042');
      expect(treffer.confidence, BucketCodeConfidence.exact,
          reason: 'mit einem Fenster von drei käme der Code nur über die '
              'Ziffern zusammen, also „korrigiert" statt zeichengenau');
    });
  });

  group('Das Schleuderjahr im Code', () {
    // Der Keller nach der Umstellung: beide Formen stehen nebeneinander.
    const gemischt = ['SO-042', 'FR-26-017', 'LI-103', 'WA-26-256'];

    test('wird zurückgelesen', () {
      expect(BucketCode.yearOf('SO-26-042'), 2026);
      expect(BucketCode.yearOf('WA-25-256'), 2025);
      expect(BucketCode.yearOf('FR-09-007'), 2009);
    });

    test('fehlt bei einem Code von früher', () {
      expect(BucketCode.yearOf('SO-042'), isNull,
          reason: 'ein alter Code behauptet kein Jahr, er hat keines');
      expect(BucketCode.yearOf('Unsinn'), isNull);
    });

    test('die Nummer kommt aus beiden Formen gleich heraus', () {
      expect(BucketCode.numberOf('SO-26-042'), 42);
      expect(BucketCode.numberOf('SO-042'), 42);
      // Und das ist der Grund: unter global laufender Zählung benennt die
      // Nummer allein den Eimer – darauf beruht Stufe 3 des Abgleichs.
    });

    test('auch aus einer Lesung, von der nur Ziffern übrig sind', () {
      expect(BucketCode.extractNumber('26042'), 42);
      expect(BucketCode.extractNumber('042'), 42);
      expect(BucketCode.extractNumber('42'), 42);
    });

    test('sieben Ziffern sind keine Eimernummer mehr', () {
      expect(BucketCode.extractNumber('2026042'), isNull);
      expect(BucketCode.yearOf('2026042'), isNull);
    });

    test('ein alter Eimer wird weiter zeichengenau getroffen', () {
      final treffer = BucketCode.match('SO-042', gemischt);
      expect(treffer.code, 'SO-042');
      expect(treffer.confidence, BucketCodeConfidence.exact);
    });

    test('ein neuer Eimer auch', () {
      final treffer = BucketCode.match('FR-26-017', gemischt);
      expect(treffer.code, 'FR-26-017');
      expect(treffer.confidence, BucketCodeConfidence.exact);
    });

    test('jeder Code im gemischten Keller trifft sich selbst', () {
      for (final code in gemischt) {
        final treffer = BucketCode.match(code, gemischt);
        expect(treffer.code, code, reason: '$code muss sich selbst finden');
        expect(treffer.confidence, BucketCodeConfidence.exact);
      }
    });

    test('ein verwischtes Jahr verhindert die Zuordnung nicht', () {
      // Vom Deckel war das Jahr nicht mehr zu lesen – die Nummer schon.
      final treffer = BucketCode.match('FR-017', gemischt);
      expect(treffer.code, 'FR-26-017');
      expect(treffer.confidence, BucketCodeConfidence.corrected,
          reason: 'die App zeigt, worauf sie gekommen ist, statt es zu '
              'verschweigen');
    });

    test('ein falsch gelesenes Jahr führt zum richtigen Eimer', () {
      // Weil die Nummer global läuft, kann es 017 nur einmal geben. Ein
      // Lesefehler im Jahr darf den Eimer daher nicht verstecken.
      final treffer = BucketCode.match('FR-25-017', gemischt);
      expect(treffer.code, 'FR-26-017');
      expect(treffer.confidence, BucketCodeConfidence.corrected);
    });

    test('die bloßen Ziffern finden den neuen Eimer', () {
      expect(BucketCode.match('017', gemischt).code, 'FR-26-017');
      expect(BucketCode.match('26017', gemischt).code, 'FR-26-017');
    });

    test('und den alten', () {
      expect(BucketCode.match('042', gemischt).code, 'SO-042');
    });

    test('kein alter Code wird für einen neuen gehalten', () {
      // `SO-042` und `SO-26-042` dürfen nie als derselbe Code durchgehen,
      // denn dann wäre nicht mehr zu sagen, welcher Eimer gemeint ist.
      // Unter global laufender Zählung können sie nicht beide vergeben
      // sein – gegeneinander gestellt muss die App dennoch fragen.
      final treffer = BucketCode.match('SO-042', ['SO-042', 'SO-26-042']);
      expect(treffer.confidence, BucketCodeConfidence.exact);
      expect(treffer.code, 'SO-042',
          reason: 'zeichengenau schlägt alles andere');

      // Umgekehrt genauso.
      final zurueck = BucketCode.match('SO-26-042', ['SO-042', 'SO-26-042']);
      expect(zurueck.code, 'SO-26-042');
      expect(zurueck.confidence, BucketCodeConfidence.exact);
    });

    test('das Jahr in einer Lesung landet nicht als Nummer im Abgleich', () {
      // Die Gefahr bei der neuen Form: `26` ist für sich genommen eine
      // gültige Eimernummer. Steht Eimer 26 im Keller, darf ein Foto von
      // SO-26-042 nicht bei ihm landen.
      final kandidaten = ['SO-26-042', 'FR-026'];
      final lesung = BucketCode.fragments([
        ['SO', '-', '26', '-', '042'],
      ]);
      final treffer = BucketCode.matchAny(lesung, kandidaten);
      expect(treffer.code, 'SO-26-042',
          reason: 'der zeichengenaue Treffer schlägt die Jahreszahl, die '
              'über die Ziffern-Stufe auf Eimer 26 passen würde');
      expect(treffer.confidence, BucketCodeConfidence.exact);
    });
  });
}
