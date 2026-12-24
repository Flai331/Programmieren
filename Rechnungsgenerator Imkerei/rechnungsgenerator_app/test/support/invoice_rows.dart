/// Ein Dokument als rohe Tabellenzeile – Rechnung, Angebot oder Bestellung.
///
/// Roh statt über `InvoiceModel.toMap()`: so prüft der Test, was auf dem
/// Gerät wirklich in der Tabelle steht, und hält nicht die Abbildung gegen
/// sich selbst. Die Spaltennamen stehen darum ausgeschrieben da.
Map<String, Object?> dokumentZeile({
  required String id,
  required String nummer,
  required String typ,
  required String stand,
  required double summe,
  String kunde = 'kunde-1',

  /// Das Dokument, aus dem dieses entstanden ist – trägt „Abgerechnet".
  String? quelle,

  /// ISO-Datum. Steht an jedem Dokumenttyp, der einen Liefertermin trägt –
  /// an den alten Bestell-Belegen, an einem Angebot, und an der Rechnung,
  /// die aus einem von beiden entstand.
  String? liefertermin,

  /// Die abweichende Absenderanschrift, oder null für die Betriebsanschrift.
  String? absender,

  /// Der Barhaken: 1 heißt bar bezahlt.
  int barBezahlt = 0,

  /// Das Belegdatum als ISO-Datum. Fest in der Vergangenheit, damit eine
  /// gestellte Rechnung in jedem Jahr überfällig bleibt.
  String datum = '2026-11-20T00:00:00.000',

  /// Das Zahlungsziel in Tagen – daraus rechnet sich die Fälligkeit.
  int zahlungsziel = 14,
}) =>
    {
      'id': id,
      'invoice_number': nummer,
      'company_id': 'firma-1',
      'customer_id': kunde,
      'date': datum,
      'payment_terms': zahlungsziel,
      'tax_rate': 7.0,
      'subtotal': summe,
      'vat': 0.0,
      'total': summe,
      'synced': 0,
      'status': stand,
      'document_type': typ,
      'created_at': '2026-11-20T09:00:00.000',
      'delivery_date': liefertermin,
      'source_id': quelle,
      'sender_id': absender,
      'cash_paid': barBezahlt,
    };
