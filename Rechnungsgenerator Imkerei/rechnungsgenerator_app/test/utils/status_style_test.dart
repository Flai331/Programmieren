import 'package:beebrain/utils/status_style.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Farbe eines Stands kam bis Build 21 aus zwei Schaltern – einem in der
/// Liste, einem auf dem Start-Bildschirm. Mit drei Dokumenttypen wären daraus
/// zwei Stellen geworden, an denen „Geliefert" verschieden aussieht.
void main() {
  test('erledigt ist grün, unterwegs ist gelb', () {
    final gruen = StatusStyle.color('paid');
    expect(StatusStyle.color('accepted'), gruen);
    expect(StatusStyle.color('delivered'), gruen,
        reason: 'geliefert ist so erledigt wie bezahlt');

    final gelb = StatusStyle.color('sent');
    expect(StatusStyle.color('ready'), gelb,
        reason: 'abgefüllt und bereit ist unterwegs, nicht fertig');
    expect(gelb, isNot(gruen));
  });

  test('abgelehnt ist rot und hat eine eigene Farbe', () {
    expect(StatusStyle.color('rejected'), isNot(StatusStyle.color('paid')));
    expect(StatusStyle.color('rejected'), isNot(StatusStyle.color('sent')));
    expect(StatusStyle.color('rejected'), isNot(StatusStyle.color('draft')));
  });

  test('der Anfang und das Unbekannte sind grau', () {
    final grau = StatusStyle.color('draft');
    expect(StatusStyle.color('open'), grau,
        reason: 'die offene Bestellung steht am Anfang wie der Entwurf');
    expect(StatusStyle.color(''), grau);
    expect(StatusStyle.color('gibt-es-nicht'), grau,
        reason: 'ein unbekannter Stand darf nicht aussehen wie erledigt');
  });
}
