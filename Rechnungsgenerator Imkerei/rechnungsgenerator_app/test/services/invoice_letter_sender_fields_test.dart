import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die beiden neuen Felder an Rechnung und Brief: `senderId` (die Spur zum
/// Absender) und bei der Rechnung `cashPaid` (der Barhaken). Beide gehen
/// durch `toMap`/`fromMap` und `copyWith` – und `clearSenderId` ist der
/// einzige Weg, die Spur bewusst zu lösen.
void main() {
  final jetzt = DateTime(2026, 12, 11, 9);

  InvoiceModel rechnung({String? senderId, bool cashPaid = false}) =>
      InvoiceModel(
        id: 'r-1',
        invoiceNumber: 'RE-2026-001',
        companyId: 'firma-1',
        customerId: 'kunde-1',
        date: jetzt,
        paymentTerms: 14,
        taxRate: 7,
        subtotal: 100,
        vat: 7,
        total: 107,
        createdAt: jetzt,
        senderId: senderId,
        cashPaid: cashPaid,
      );

  LetterModel brief({String? senderId}) =>
      LetterModel(id: 'b-1', senderId: senderId, createdAt: jetzt);

  group('InvoiceModel', () {
    test('senderId und cashPaid gehen durch toMap und fromMap', () {
      final r = rechnung(senderId: 's-1', cashPaid: true);

      final m = r.toMap();
      expect(m['sender_id'], 's-1');
      expect(m['cash_paid'], 1);

      final zurueck = InvoiceModel.fromMap(m);
      expect(zurueck.senderId, 's-1');
      expect(zurueck.cashPaid, isTrue);
    });

    test('ohne Absender und ohne Barhaken: null und false, Zeile hat 0', () {
      final r = rechnung();

      final m = r.toMap();
      expect(m['sender_id'], isNull);
      expect(m['cash_paid'], 0);

      final zurueck = InvoiceModel.fromMap(m);
      expect(zurueck.senderId, isNull);
      expect(zurueck.cashPaid, isFalse);
    });

    test('fromMap ohne die Spalten (alte Zeile) gibt null und false', () {
      final m = rechnung().toMap()
        ..remove('sender_id')
        ..remove('cash_paid');

      final zurueck = InvoiceModel.fromMap(m);

      expect(zurueck.senderId, isNull);
      expect(zurueck.cashPaid, isFalse);
    });

    test('copyWith setzt senderId und cashPaid', () {
      final kopie = rechnung().copyWith(senderId: 's-2', cashPaid: true);

      expect(kopie.senderId, 's-2');
      expect(kopie.cashPaid, isTrue);
    });

    test('copyWith ohne Angabe behält beide Felder', () {
      final r = rechnung(senderId: 's-1', cashPaid: true);

      final kopie = r.copyWith(invoiceNumber: 'RE-2026-002');

      expect(kopie.senderId, 's-1');
      expect(kopie.cashPaid, isTrue);
    });

    test('copyWith(clearSenderId: true) setzt die Spur auf null', () {
      final r = rechnung(senderId: 's-1');

      final kopie = r.copyWith(clearSenderId: true);

      expect(kopie.senderId, isNull);
    });

    test('clearSenderId rührt den Barhaken nicht an', () {
      final r = rechnung(senderId: 's-1', cashPaid: true);

      final kopie = r.copyWith(clearSenderId: true);

      expect(kopie.cashPaid, isTrue);
    });
  });

  group('LetterModel', () {
    test('senderId geht durch toMap und fromMap', () {
      final m = brief(senderId: 's-1').toMap();
      expect(m['sender_id'], 's-1');

      expect(LetterModel.fromMap(m).senderId, 's-1');
    });

    test('ohne Absender bleibt senderId null', () {
      final m = brief().toMap();
      expect(m['sender_id'], isNull);

      expect(LetterModel.fromMap(m).senderId, isNull);
    });

    test('copyWith setzt senderId und behält es ohne Angabe', () {
      final gesetzt = brief().copyWith(senderId: 's-3');
      expect(gesetzt.senderId, 's-3');

      expect(gesetzt.copyWith(subject: 'Betreff').senderId, 's-3');
    });

    test('copyWith(clearSenderId: true) setzt senderId auf null', () {
      final kopie = brief(senderId: 's-1').copyWith(clearSenderId: true);

      expect(kopie.senderId, isNull);
    });
  });
}
