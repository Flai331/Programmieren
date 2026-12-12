import 'package:beebrain/models/models.dart';

/// Ein Beleg mit Stand und Summe – mehr braucht das Widget auf dem
/// Startbildschirm nicht.
///
/// Als Modell und nicht als rohe Zeile: Hier wird gerechnet, nicht
/// gespeichert, und die Rechnung soll an demselben `InvoiceModel` hängen,
/// das auch der Start-Bildschirm vor sich hat.
InvoiceModel beleg({
  required String id,
  required String kunde,
  required DateTime datum,
  required String stand,
  double summe = 100,
  String typ = 'invoice',
}) =>
    InvoiceModel(
      id: id,
      invoiceNumber: 'RE-$id',
      companyId: 'firma',
      customerId: kunde,
      date: datum,
      paymentTerms: 14,
      taxRate: 7,
      subtotal: summe,
      vat: 0,
      total: summe,
      createdAt: datum,
      headerTextSize: 24,
      isGrossPrice: true,
      status: stand,
      documentType: typ,
    );

/// Eine Zeile auf so einem Beleg.
InvoiceItemModel posten({
  required String beleg,
  required String text,
  double menge = 1,
  String einheit = 'Stk',
}) =>
    InvoiceItemModel(
      id: 'p-$beleg-$text-$menge',
      invoiceId: beleg,
      description: text,
      quantity: menge,
      unit: einheit,
      price: 5,
      taxRate: 7,
      createdAt: DateTime(2026, 1, 1),
    );
