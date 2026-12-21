import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Deutsche Schreibweise auf jedem Ausdruck – festgehalten an der Quelle.
///
/// Bis Build 89 standen im Rechnungs-PDF Beträge wie `1234.56 €`: Punkt statt
/// Komma, kein Tausenderpunkt, auf einem Beleg, der an Kunden geht. Gemerkt
/// hat es niemand, weil kein einziger Test die PDF-Dienste je angefasst hat.
///
/// Der Inhalt eines fertigen PDF lässt sich nicht einfach nachlesen – die
/// Seiten liegen komprimiert darin. Darum hält dieser Test die Regel dort,
/// wo sie entsteht: In den Druckdiensten wird ein Geldbetrag über
/// `AppUtils.formatCurrency` gesetzt und nicht von Hand zusammengebaut.
/// `toStringAsFixed` liefert immer englische Schreibweise.
void main() {
  const dienste = [
    'lib/services/pdf_service.dart',
    'lib/services/pdf_harvest_service.dart',
    'lib/services/pdf_hive_service.dart',
    'lib/services/pdf_letter_service.dart',
    'lib/services/pdf_pack_list_service.dart',
    'lib/services/pdf_travel_log_service.dart',
  ];

  group('Beträge auf dem Ausdruck', () {
    for (final pfad in dienste) {
      test('$pfad baut keinen Betrag von Hand zusammen', () {
        final datei = File(pfad);
        expect(datei.existsSync(), isTrue,
            reason: 'Den Druckdienst $pfad gibt es nicht mehr – '
                'diese Liste muss mit.');
        final quelle = datei.readAsStringSync();

        expect(quelle, isNot(contains('toStringAsFixed')),
            reason: 'Ein Betrag, der mit toStringAsFixed gesetzt wird, steht '
                'als 1234.56 auf dem Blatt. Auf einem deutschen Beleg gehört '
                'dort 1.234,56 – also AppUtils.formatCurrency.');
      });
    }

    test('der Rechnungs-Editor zeigt die Vorschau genauso', () {
      // Die Vorschau im Editor soll aussehen wie der spätere Ausdruck. Stand
      // sie anders da, hieße das: am Bildschirm stimmt es, auf dem Papier
      // nicht – oder umgekehrt.
      final quelle =
          File('lib/screens/invoice_edit_screen.dart').readAsStringSync();
      expect(quelle, isNot(contains('toStringAsFixed')),
          reason: 'Auch in der Vorschau gehört AppUtils.formatCurrency hin.');
    });

    test('die MwSt-Zeile steht auf Blatt und Bildschirm gleich', () {
      // Im Deutschen steht ein Leerzeichen vor dem Prozentzeichen. Das PDF
      // schrieb `MwSt. (7%)`, der Editor `MwSt. (7 %)` – dieselbe Zeile in
      // zwei Schreibweisen. Wer beides nebeneinander hält, sieht einen
      // Unterschied, wo keiner sein darf.
      final blatt = File('lib/services/pdf_service.dart').readAsStringSync();
      final schirm =
          File('lib/screens/invoice_edit_screen.dart').readAsStringSync();

      for (final MapEntry(key: wo, value: quelle)
          in {'das PDF': blatt, 'der Editor': schirm}.entries) {
        expect(quelle, isNot(contains(RegExp(r'MwSt\. \(\$\{[^}]+\}%'))),
            reason: 'In $wo fehlt das Leerzeichen vor dem Prozentzeichen.');
        expect(quelle, contains(RegExp(r'MwSt\. \(\$\{[^}]+\} %')),
            reason: 'In $wo steht keine MwSt-Zeile mehr – '
                'dann stimmt dieser Test nicht mehr.');
      }
    });
  });
}
