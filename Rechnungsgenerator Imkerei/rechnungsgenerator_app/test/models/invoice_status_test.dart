import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/models.dart';

/// Regression zum Fehlerbericht vom 21.08.2026:
/// „bei bezahlt und Rechnungen werden 4 und 5 angezeigt, beim Draufklicken
/// sind es nur jeweils 3."
///
/// Ursache war u.a., dass Dashboard und Rechnungsliste Status unterschiedlich
/// zählten. Beide nutzen jetzt [InvoiceModel.normalizedStatus] – diese Tests
/// halten den gemeinsamen Vertrag fest.
InvoiceModel _doc({
  required String status,
  String documentType = 'invoice',
  double total = 119.0,
}) {
  final now = DateTime.now();
  return InvoiceModel(
    id: 'doc-1',
    invoiceNumber: 'RE-2026-001',
    companyId: 'company-1',
    customerId: 'customer-1',
    date: now,
    paymentTerms: 14,
    taxRate: 19.0,
    subtotal: 100.0,
    vat: 19.0,
    total: total,
    createdAt: now,
    status: status,
    documentType: documentType,
  );
}

void main() {
  group('InvoiceModel Status-Normalisierung', () {
    test('gültige Rechnungs-Status bleiben unverändert', () {
      for (final s in InvoiceModel.invoiceStatuses) {
        expect(_doc(status: s).normalizedStatus, s);
      }
    });

    test('gültige Angebots-Status bleiben unverändert', () {
      for (final s in InvoiceModel.quoteStatuses) {
        expect(
          _doc(status: s, documentType: 'quote').normalizedStatus,
          s,
        );
      }
    });

    test('typfremder Status einer Rechnung fällt auf Entwurf zurück', () {
      // Kann entstehen, wenn ein Angebot mit 'accepted' zur Rechnung wird.
      expect(_doc(status: 'accepted').normalizedStatus, 'draft');
      expect(_doc(status: 'rejected').normalizedStatus, 'draft');
    });

    test('unbekannter Status fällt auf Entwurf zurück', () {
      expect(_doc(status: 'irgendwas').normalizedStatus, 'draft');
      expect(_doc(status: '').normalizedStatus, 'draft');
    });

    test('statusOrder passt zum Dokumenttyp', () {
      expect(_doc(status: 'draft').statusOrder, InvoiceModel.invoiceStatuses);
      expect(
        _doc(status: 'draft', documentType: 'quote').statusOrder,
        InvoiceModel.quoteStatuses,
      );
    });

    test('normalizedStatus liegt immer in statusOrder', () {
      for (final type in ['invoice', 'quote']) {
        for (final s in ['draft', 'sent', 'paid', 'accepted', 'rejected', 'x']) {
          final d = _doc(status: s, documentType: type);
          expect(d.statusOrder, contains(d.normalizedStatus),
              reason: 'Typ $type, Status $s');
        }
      }
    });
  });

  group('Bestellungen – der dritte Dokumenttyp', () {
    test('gültige Bestell-Stände bleiben unverändert', () {
      for (final s in InvoiceModel.orderStatuses) {
        expect(_doc(status: s, documentType: 'order').normalizedStatus, s);
      }
    });

    test('eine Bestellung mit „draft" liest als „offen"', () {
      // Der Rückfall geht auf den ersten Stand des Typs, nicht auf 'draft'.
      // Ohne das zeigten die Filter-Chips einer Bestellung ins Leere: 'draft'
      // ist bei ihr kein Stand, den es gibt.
      expect(_doc(status: 'draft', documentType: 'order').normalizedStatus,
          'open');
      expect(_doc(status: 'paid', documentType: 'order').normalizedStatus,
          'open');
      expect(_doc(status: '', documentType: 'order').normalizedStatus, 'open');
    });

    test('für Rechnung und Angebot bleibt der Rückfall wörtlich „draft"', () {
      // Die Zusicherung hinter dem Umbau: der erste Stand dieser beiden Typen
      // *ist* 'draft', es ändert sich also nichts an ihrem Verhalten.
      expect(InvoiceModel.invoiceStatuses.first, 'draft');
      expect(InvoiceModel.quoteStatuses.first, 'draft');
      expect(_doc(status: 'irgendwas').normalizedStatus, 'draft');
      expect(
          _doc(status: 'irgendwas', documentType: 'quote').normalizedStatus,
          'draft');
    });

    test('statusOrder und initialStatusFor passen zum Typ', () {
      expect(_doc(status: 'open', documentType: 'order').statusOrder,
          InvoiceModel.orderStatuses);
      expect(InvoiceModel.initialStatusFor('order'), 'open');
      expect(InvoiceModel.initialStatusFor('invoice'), 'draft');
      expect(InvoiceModel.initialStatusFor('quote'), 'draft');
      // Ein unbekannter Typ gilt als Rechnung – wie überall sonst auch.
      expect(InvoiceModel.initialStatusFor('krimskrams'), 'draft');
    });

    test('normalizedStatus liegt auch bei Bestellungen in statusOrder', () {
      for (final s in ['draft', 'open', 'ready', 'delivered', 'paid', 'x']) {
        final d = _doc(status: s, documentType: 'order');
        expect(d.statusOrder, contains(d.normalizedStatus), reason: 'Stand $s');
      }
    });

    test('isOrder, isQuote und isInvoice schließen sich aus', () {
      final best = _doc(status: 'open', documentType: 'order');
      expect([best.isOrder, best.isQuote, best.isInvoice],
          [true, false, false]);
      final ang = _doc(status: 'sent', documentType: 'quote');
      expect([ang.isOrder, ang.isQuote, ang.isInvoice], [false, true, false]);
      final re = _doc(status: 'paid');
      expect([re.isOrder, re.isQuote, re.isInvoice], [false, false, true]);
    });
  });

  group('Beschriftung der Stände – eine Quelle statt zwei', () {
    test('jeder Stand hat seine Beschriftung', () {
      expect(InvoiceModel.statusLabel('draft', 'invoice'), 'Entwurf');
      expect(InvoiceModel.statusLabel('paid', 'invoice'), 'Bezahlt');
      expect(InvoiceModel.statusLabel('accepted', 'quote'), 'Angenommen');
      expect(InvoiceModel.statusLabel('rejected', 'quote'), 'Abgelehnt');
      expect(InvoiceModel.statusLabel('open', 'order'), 'Offen');
      expect(InvoiceModel.statusLabel('ready', 'order'), 'Bereit');
      expect(InvoiceModel.statusLabel('delivered', 'order'), 'Geliefert');
    });

    test('„gestellt" heißt beim Angebot „versendet"', () {
      expect(InvoiceModel.statusLabel('sent', 'invoice'), 'Gestellt');
      expect(InvoiceModel.statusLabel('sent', 'quote'), 'Versendet');
      // Vorher stand diese Unterscheidung zweimal im Code, in der Liste und
      // auf dem Start-Bildschirm – und lief auseinander: dort hieß dasselbe
      // „Versandt". Genau das kann jetzt nicht mehr passieren.
    });

    test('ein unbekannter Stand heißt „Entwurf" und wirft nicht', () {
      expect(InvoiceModel.statusLabel('krimskrams', 'invoice'), 'Entwurf');
    });

    test('statusText nimmt den normalisierten Stand', () {
      // Eine Bestellung mit 'draft' in der Spalte heißt „Offen", nicht
      // „Entwurf" – sonst stünde auf der Karte ein Stand, den es bei ihr
      // nicht gibt.
      expect(_doc(status: 'draft', documentType: 'order').statusText, 'Offen');
      expect(_doc(status: 'accepted').statusText, 'Entwurf');
      expect(_doc(status: 'sent', documentType: 'quote').statusText,
          'Versendet');
    });
  });

  group('Die Wörter für ein Dokument', () {
    test('jeder Typ hat seinen Namen', () {
      expect(InvoiceModel.labelFor('invoice'), 'Rechnung');
      expect(InvoiceModel.labelFor('quote'), 'Angebot');
      expect(InvoiceModel.labelFor('order'), 'Bestellung');
      expect(InvoiceModel.labelFor('krimskrams'), 'Rechnung',
          reason: 'was wir nicht kennen, behandeln wir als Rechnung');
    });

    test('die Fugen stimmen – „Bestellnummer", nicht „Bestellungsnummer"', () {
      expect(InvoiceModel.numberLabelFor('order'), 'Bestellnummer');
      expect(InvoiceModel.dateLabelFor('order'), 'Bestelldatum');
      expect('${InvoiceModel.compoundStem('order')}daten', 'Bestelldaten');

      expect(InvoiceModel.numberLabelFor('quote'), 'Angebotsnummer');
      expect(InvoiceModel.dateLabelFor('quote'), 'Angebotsdatum');

      expect(InvoiceModel.numberLabelFor('invoice'), 'Rechnungsnummer');
      expect(InvoiceModel.dateLabelFor('invoice'), 'Rechnungsdatum');
    });

    test('der Artikel hängt am Wort, nicht am Typ', () {
      // „das Angebot", aber „die Rechnung" und „die Bestellung".
      expect(InvoiceModel.newLabelFor('quote'), 'Neues Angebot');
      expect(InvoiceModel.newLabelFor('invoice'), 'Neue Rechnung',
          reason: 'bis Build 21 stand „Neues Rechnung" über dem Editor');
      expect(InvoiceModel.newLabelFor('order'), 'Neue Bestellung');
      expect(InvoiceModel.isNeuter('quote'), isTrue);
      expect(InvoiceModel.isNeuter('order'), isFalse);
      expect(InvoiceModel.isNeuter('invoice'), isFalse);
    });

    test('am Dokument selbst heißt es genauso', () {
      final bestellung = _doc(status: 'open', documentType: 'order');
      expect(bestellung.documentLabel, 'Bestellung');
      expect(bestellung.numberLabel, 'Bestellnummer');
      expect(bestellung.dateLabel, 'Bestelldatum');
    });
  });

  group('Dashboard-Kacheln und Rechnungsliste zählen gleich', () {
    // Bildet die Zählung beider Screens nach: Das Dashboard summiert je
    // Status, die Liste filtert je Status-Chip. Beide müssen übereinstimmen.
    late List<InvoiceModel> docs;

    setUp(() {
      docs = [
        _doc(status: 'paid'),
        _doc(status: 'paid'),
        _doc(status: 'sent'),
        _doc(status: 'draft'),
        // Datensatz mit typfremdem Status – der eigentliche Auslöser
        _doc(status: 'accepted'),
        // Angebote dürfen bei den Rechnungen nicht mitzählen
        _doc(status: 'sent', documentType: 'quote'),
        _doc(status: 'accepted', documentType: 'quote'),
        // Und Bestellungen auch nicht. Sie liegen in derselben Tabelle; wer
        // sie über `!= 'quote'` statt über `== 'invoice'` aussortiert, zählt
        // sie mit – die Zahlen unten bleiben deshalb absichtlich dieselben.
        _doc(status: 'open', documentType: 'order', total: 53.5),
        _doc(status: 'delivered', documentType: 'order', total: 11.0),
      ];
    });

    test('Summe der Status-Kacheln entspricht der Kachel „Rechnungen"', () {
      final invoices =
          docs.where((d) => d.documentType == 'invoice').toList();

      var paid = 0, sent = 0, draft = 0;
      for (final inv in invoices) {
        switch (inv.normalizedStatus) {
          case 'paid':
            paid++;
          case 'sent':
            sent++;
          default:
            draft++;
        }
      }

      expect(invoices.length, 5);
      expect(paid + sent + draft, invoices.length);
      expect(paid, 2);
      expect(sent, 1);
      expect(draft, 2); // 'draft' + der typfremde 'accepted'
    });

    test('Kachelwert entspricht der gefilterten Liste', () {
      final invoices =
          docs.where((d) => d.documentType == 'invoice').toList();

      // Dashboard-Weg: ein Durchlauf, Zähler je Status (wie in _load()).
      final ausKachel = {for (final s in InvoiceModel.invoiceStatuses) s: 0};
      for (final inv in invoices) {
        switch (inv.normalizedStatus) {
          case 'paid':
            ausKachel['paid'] = ausKachel['paid']! + 1;
          case 'sent':
            ausKachel['sent'] = ausKachel['sent']! + 1;
          default:
            ausKachel['draft'] = ausKachel['draft']! + 1;
        }
      }

      // Listen-Weg: je Status-Chip einmal filtern (wie im Rechnungs-Screen).
      for (final status in InvoiceModel.invoiceStatuses) {
        final ausListe =
            invoices.where((i) => i.normalizedStatus == status).length;
        expect(ausKachel[status], ausListe, reason: 'Status $status');
      }
    });

    test('Filter „alle" zeigt genauso viele wie die Kachel „Rechnungen"', () {
      final invoices =
          docs.where((d) => d.documentType == 'invoice').toList();
      final proStatus = InvoiceModel.invoiceStatuses
          .map((s) => invoices.where((i) => i.normalizedStatus == s).length)
          .fold<int>(0, (a, b) => a + b);
      expect(proStatus, invoices.length);
    });
  });
}
