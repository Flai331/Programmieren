import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/scan_service.dart';

/// Die Ortsvorschläge — gelesen, nicht gespeichert.
///
/// Lagerort, Stand und Wärmeschrank gibt es in der Datenbank nicht als
/// Zeile: Es sind Texte an Eimern und Völkern. Für die Rückfrage „Wozu
/// gehört diese Nummer?" sammelt [ScanService.placesFrom] zusammen, was in
/// den Daten schon vorkommt. Ein Verzeichnis daneben wäre eine zweite
/// Wahrheit — und eine Pflegeaufgabe.
///
/// Rein und ohne Datenbank, darum hier ohne jeden Aufbau.
void main() {
  HoneyBucketModel eimer(String id, String? platz) => HoneyBucketModel(
        id: id,
        code: 'SO-26-0$id',
        number: int.parse(id),
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        location: platz,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14),
      );

  HiveModel volk(String id, {String? standort, String? platz}) => HiveModel(
        id: id,
        qrId: 'hive-$id',
        location: standort,
        position: platz,
        createdAt: DateTime(2026, 4, 1),
      );

  test('sammelt aus Eimern und Völkern', () {
    final orte = ScanService.placesFrom(
      buckets: [eimer('1', 'Keller Regal B3')],
      hives: [volk('h1', standort: 'Hausstand', platz: 'Reihe 2')],
    );
    expect(orte, ['Hausstand', 'Keller Regal B3', 'Reihe 2']);
  });

  test('trimmt die Namen', () {
    final orte = ScanService.placesFrom(
      buckets: [eimer('1', '  Wärmeschrank 1 ')],
      hives: const [],
    );
    expect(orte, ['Wärmeschrank 1']);
  });

  test('leere und reine Leerzeichen fallen weg', () {
    // Ein Platz „ " ist kein Ort. Käme er durch, stünde im Auswahlblatt
    // eine leere Zeile, die sich antippen lässt.
    final orte = ScanService.placesFrom(
      buckets: [eimer('1', ''), eimer('2', '   '), eimer('3', null)],
      hives: [volk('h1', standort: ' ', platz: '')],
    );
    expect(orte, isEmpty);
  });

  test('derselbe Ort an zwei Dingen steht einmal da', () {
    final orte = ScanService.placesFrom(
      buckets: [eimer('1', 'Keller'), eimer('2', ' Keller ')],
      hives: [volk('h1', standort: 'Keller')],
    );
    expect(orte, ['Keller']);
  });

  test('sortiert, und zwar ohne Rücksicht auf Groß und Klein', () {
    // Nach Zeichencodes stünde „stand" hinter „Wärmeschrank", weil kleine
    // Buchstaben höher liegen. In einer Liste, die der Imker liest, wäre
    // das eine Überraschung.
    final orte = ScanService.placesFrom(
      buckets: [eimer('1', 'Wärmeschrank 1'), eimer('2', 'stand Waldrand')],
      hives: [volk('h1', standort: 'Keller')],
    );
    expect(orte, ['Keller', 'stand Waldrand', 'Wärmeschrank 1']);
  });

  test('ohne Daten keine Vorschläge', () {
    expect(ScanService.placesFrom(buckets: const [], hives: const []),
        isEmpty);
  });
}
