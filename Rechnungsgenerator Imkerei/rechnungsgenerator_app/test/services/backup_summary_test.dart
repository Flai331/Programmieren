/// Die Zahlen, die der Imker vor und nach dem Sichern sieht.
///
/// Vor dem Zurücklesen steht da, was in der Sicherung ist, und daneben,
/// was gerade in der App steht — sonst ersetzt er etwas, ohne zu wissen,
/// wie viel es war. Deshalb müssen die Worte stimmen, die Reihenfolge
/// stabil sein und keine Zeile verschwinden, auch wenn sie keinen Namen
/// hat. Die Größenangabe der Datei soll dasselbe in Deutsch sagen, mit
/// Komma statt Punkt.
///
/// Reine Funktionen, deshalb ohne Datenbank.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/services/backup_service.dart';
import 'package:beebrain/utils/backup_sharing.dart';

void main() {
  group('BackupService.summarize', () {
    test('eine leere Karte ergibt keine Daten', () {
      expect(BackupService.summarize({}), 'keine Daten');
    });

    test('nur Tabellen mit 0 Zeilen ergeben ebenfalls keine Daten', () {
      expect(
        BackupService.summarize({'hives': 0, 'orders': 0, 'zz_leer': 0}),
        'keine Daten',
      );
    });

    test('Tabellen mit 0 Zeilen werden weggelassen, solche mit Zeilen genannt',
        () {
      expect(
        BackupService.summarize({
          'hives': 38,
          'honey_buckets': 0,
          'orders': 3,
        }),
        '38 Völker · 3 Bestellungen',
      );
    });

    test('die Reihenfolge folgt plainNames, nicht der Karte', () {
      // Die Karte ist absichtlich falsch herum sortiert.
      expect(
        BackupService.summarize({
          'purchases': 1,
          'honey_buckets': 142,
          'hives': 2,
        }),
        '2 Völker · 142 Eimer · 1 Einkauf',
      );
    });

    test('Tabellen ohne Klartext-Wort stehen als weitere Zeilen am Ende', () {
      expect(
        BackupService.summarize({
          'zz_unbekannt': 5,
          'hives': 38,
          'app_settings': 10,
        }),
        '38 Völker · 15 weitere Zeilen',
      );
    });

    test('ohne Klartext-Wort allein zählt die Summe trotzdem', () {
      expect(
        BackupService.summarize({'zz_eins': 4}),
        '4 weitere Zeilen',
      );
    });

    test('eine einzelne namenlose Zeile steht in der Einzahl', () {
      // „1 weitere Zeilen" sähe in der Rückfrage aus wie ein Fehler.
      expect(BackupService.summarize({'zz_eins': 1}), '1 weitere Zeile');
    });

    test('die Summe stimmt: alles ohne Klartext-Wort wird zusammengezählt', () {
      expect(
        BackupService.summarize({
          'hives': 1,
          'a_tabelle': 10,
          'b_tabelle': 20,
          'c_tabelle': 0,
        }),
        '1 Volk · 30 weitere Zeilen',
      );
    });

    test('die Teile werden mit „ · " getrennt', () {
      final text = BackupService.summarize({'hives': 1, 'customers': 2});
      expect(text, '1 Volk · 2 Kunden');
      expect(text.split(' · '), hasLength(2));
    });
  });

  group('readableBytes', () {
    test('0 Bytes sind 0 Bytes', () {
      expect(readableBytes(0), '0 Bytes');
    });

    test('unter 1024 steht die Zahl in Bytes', () {
      expect(readableBytes(1023), '1023 Bytes');
    });

    test('genau 1024 ist 1 KB', () {
      expect(readableBytes(1024), '1 KB');
    });

    test('Kilobyte werden kaufmännisch gerundet', () {
      // 1500 / 1024 = 1,46 → 1 KB; 1536 / 1024 = 1,5 → 2 KB.
      expect(readableBytes(1500), '1 KB');
      expect(readableBytes(1536), '2 KB');
    });

    test('knapp unter 1 MB springt auf MB, nicht auf 1024 KB', () {
      // Die Grenze liegt an der gerundeten Zahl: 1048575 / 1024 rundet auf
      // 1024, und „1024 KB" gibt es in dieser Einheit nicht.
      expect(readableBytes(1024 * 1024 - 1), '1,0 MB');
      expect(readableBytes(1024 * 1023), '1023 KB');
    });

    test('ab 1 MB steht eine Nachkommastelle mit Komma', () {
      expect(readableBytes(1024 * 1024), '1,0 MB');
      expect(readableBytes(1572864), '1,5 MB');
      expect(readableBytes(2516582), '2,4 MB');
    });
  });
}
