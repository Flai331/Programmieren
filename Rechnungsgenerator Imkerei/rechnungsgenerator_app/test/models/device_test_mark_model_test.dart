import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/device_test_mark_model.dart';

void main() {
  test('eine Zuordnung allein macht die Marke nicht leer', () {
    const marke = DeviceTestMarkModel(line: '1', screen: 'kunden');

    expect(marke.isEmpty, isFalse,
        reason: 'Eine selbst gesetzte Zuordnung ist eine Antwort auf die '
            'Liste und darf nicht als leer verworfen werden');
  });

  test('eine ganz leere Marke ist leer', () {
    const marke = DeviceTestMarkModel(line: '1');

    expect(marke.isEmpty, isTrue,
        reason: 'Ohne Haken, Notiz, Bild und Zuordnung steht nichts an der '
            'Zeile, und sie darf im Ergebnis nicht auftauchen');
  });

  test('der Bildschirm übersteht den Rundlauf über die Datenbank', () {
    const marke = DeviceTestMarkModel(
        line: '7', checked: true, screen: 'kunden');

    final zurueck = DeviceTestMarkModel.fromMap(marke.toMap());

    expect(zurueck.screen, 'kunden',
        reason: 'Speichern und Lesen dürfen die Zuordnung nicht verlieren, '
            'sonst kehrt der Imker am Gerät zu einer falschen Seite zurück');
  });

  test('ohne Bildschirm kommt ein leerer Text zurück, kein null', () {
    const marke = DeviceTestMarkModel(line: '7', checked: true);

    expect(marke.toMap()['screen'], isNull,
        reason: 'Eine leere Zuordnung wird als null gespeichert, damit die '
            'Spalte bei Zeilen ohne Zuordnung leer bleibt');
    final zurueck = DeviceTestMarkModel.fromMap(marke.toMap());
    expect(zurueck.screen, '',
        reason: 'Beim Lesen ist eine fehlende Zuordnung der leere Text, '
            'damit der Aufrufer nicht auf null prüfen muss');
  });
}
