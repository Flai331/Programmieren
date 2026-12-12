class InvoiceModel {
  final String id;
  final String invoiceNumber;
  final String companyId;
  final String customerId;
  final DateTime date;
  final int paymentTerms; // in days
  final String? additionalInfo;
  final double taxRate;
  final double subtotal;
  final double vat;
  final double total;
  final bool synced;
  final DateTime createdAt;
  final DateTime? updatedAt;

  // ── Neue Felder (wie HTML-Referenz) ─────────────────────────
  /// Firmenname/Slogan über der Absender-Adresse (max. 2 Zeilen)
  final String? headerText;
  /// Schriftgröße für headerText (10–30), default 24
  final int headerTextSize;
  /// true = Preise sind Brutto (inkl. MwSt.), false = Netto
  final bool isGrossPrice;
  /// 'draft' | 'sent' | 'paid' (Rechnung), 'draft' | 'sent' | 'accepted' |
  /// 'rejected' (Angebot) bzw. 'open' | 'ready' | 'delivered' (Bestellung).
  final String status;
  /// 'invoice' = Rechnung | 'quote' = Angebot | 'order' = Bestellung
  final String documentType;

  /// Wann die Ware beim Kunden sein soll. Gesetzt wird er an der Bestellung –
  /// eine Rechnung hat ein Zahlungsziel, kein Lieferziel, und auf dem
  /// Rechnungsbeleg steht er nicht.
  ///
  /// Eine aus einer Bestellung erzeugte Rechnung behält den Termin trotzdem:
  /// er ist eine Tatsache über diesen Vorgang, und ihn beim Umwandeln
  /// wegzuwerfen hieße, sie zu vergessen.
  final DateTime? deliveryDate;

  /// Das Dokument, aus dem dieses entstanden ist: die Bestellung oder das
  /// Angebot hinter einer Rechnung.
  ///
  /// Daran hängt das „Abgerechnet" einer Bestellung. Es ist kein gespeicherter
  /// Stand, sondern eine Frage an den Bestand: zeigt eine Rechnung hierher?
  /// Ein gespeicherter Stand könnte der Wirklichkeit widersprechen – löschte
  /// man die Rechnung wieder, bliebe die Bestellung „abgerechnet".
  final String? sourceId;

  /// Die abweichende Absenderanschrift – siehe [SenderModel].
  ///
  /// `null` heißt: der Beleg kommt von der Betriebsanschrift aus den
  /// Einstellungen. Das ist der Normalfall, und darum ist `null` kein
  /// Mangel, sondern die Regel.
  ///
  /// Wird der Absender aus der Liste gelöscht, fällt die Spur am Dokument
  /// weg und der Beleg steht wieder mit der Betriebsanschrift da – nicht
  /// mit einer leeren.
  final String? senderId;

  /// Bar bezahlt – gesetzt nur an einer Rechnung, die auch bezahlt ist.
  ///
  /// Der Haken sagt **wie** bezahlt wurde, nicht **ob**. Darum gibt es ihn
  /// nicht neben dem Stand, sondern unter ihm: `DocumentService.withCashPaid`
  /// setzt mit dem Haken auch den Stand auf „Bezahlt", und
  /// `DatabaseService.updateInvoiceStatus` nimmt ihn weg, sobald der Stand
  /// ein anderer wird. Sonst stünde auf dem Beleg „Bar bezahlt" und in der
  /// Liste „Entwurf".
  ///
  /// Auf dem Beleg nimmt er die Zahlungsfrist und die Bankverbindung weg: wer
  /// bar bezahlt hat, soll nicht noch überweisen.
  final bool cashPaid;

  InvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.companyId,
    required this.customerId,
    required this.date,
    required this.paymentTerms,
    this.additionalInfo,
    required this.taxRate,
    required this.subtotal,
    required this.vat,
    required this.total,
    this.synced = false,
    required this.createdAt,
    this.updatedAt,
    this.headerText,
    this.headerTextSize = 24,
    this.isGrossPrice = true,
    this.status = 'draft',
    this.documentType = 'invoice',
    this.deliveryDate,
    this.sourceId,
    this.senderId,
    this.cashPaid = false,
  });

  bool get isQuote => documentType == 'quote';
  bool get isOrder => documentType == 'order';

  /// Weder Angebot noch Bestellung. Danach wird gefragt, wo es um Geld geht:
  /// Bankverbindung auf dem Beleg, Abgang aus dem Lager, Umsatz.
  bool get isInvoice => documentType == 'invoice';

  /// Wie das Dokument heißt, wenn man es benennt: in der Kopfzeile des
  /// Editors, in der Rückfrage vor dem Umwandeln, in der Fußzeile des Belegs.
  static String labelFor(String documentType) => switch (documentType) {
        'quote' => 'Angebot',
        'order' => 'Bestellung',
        _ => 'Rechnung',
      };

  /// Der Wortstamm für Zusammensetzungen: „Rechnungs" + „nummer",
  /// „Bestell" + „datum".
  ///
  /// Die Fugen sind im Deutschen nicht herzuleiten – „Bestellungsnummer"
  /// sagt niemand –, darum stehen sie hier einmal und werden nicht an jeder
  /// Fundstelle neu zusammengesetzt.
  static String compoundStem(String documentType) => switch (documentType) {
        'quote' => 'Angebots',
        'order' => 'Bestell',
        _ => 'Rechnungs',
      };

  static String numberLabelFor(String documentType) =>
      '${compoundStem(documentType)}nummer';

  static String dateLabelFor(String documentType) =>
      '${compoundStem(documentType)}datum';

  /// Ob das Wort neutrum ist: „das Angebot", aber „die Rechnung" und
  /// „die Bestellung". Steht hier, weil das Geschlecht am Wort hängt und
  /// nicht am Dokumenttyp – jede Beschriftung, die einen Artikel braucht,
  /// fragt danach, statt `isQuote` dafür zu missbrauchen.
  static bool isNeuter(String documentType) => documentType == 'quote';

  /// „Neue Rechnung", „Neues Angebot", „Neue Bestellung".
  static String newLabelFor(String documentType) =>
      '${isNeuter(documentType) ? 'Neues' : 'Neue'} ${labelFor(documentType)}';

  String get documentLabel => labelFor(documentType);
  String get numberLabel => numberLabelFor(documentType);
  String get dateLabel => dateLabelFor(documentType);

  /// Gültige Status je Dokumenttyp – einzige Quelle für Dashboard & Liste.
  static const List<String> invoiceStatuses = ['draft', 'sent', 'paid'];
  static const List<String> quoteStatuses = [
    'draft',
    'sent',
    'accepted',
    'rejected'
  ];

  /// Eine Bestellung läuft: offen → bereit (abgefüllt und verpackt) →
  /// geliefert.
  ///
  /// „Abgerechnet" steht absichtlich nicht dabei: es wird abgeleitet, siehe
  /// [sourceId].
  static const List<String> orderStatuses = ['open', 'ready', 'delivered'];

  static List<String> statusesFor(String documentType) =>
      switch (documentType) {
        'quote' => quoteStatuses,
        'order' => orderStatuses,
        _ => invoiceStatuses,
      };

  /// Der Stand, mit dem ein neues Dokument anfängt.
  ///
  /// Nicht überall `'draft'`: eine Bestellung ist kein Entwurf, sie ist offen.
  static String initialStatusFor(String documentType) =>
      statusesFor(documentType).first;

  List<String> get statusOrder => statusesFor(documentType);

  /// Status auf die für den Dokumenttyp gültigen Werte abgebildet.
  ///
  /// Ohne diese Normalisierung zählt ein Datensatz mit typfremdem Status
  /// (z.B. eine aus einem Angebot entstandene Rechnung mit `accepted`)
  /// im Dashboard und in der Rechnungsliste unterschiedlich.
  ///
  /// Zurückgefallen wird auf den ersten Stand des Typs statt auf `'draft'`:
  /// bei Rechnung und Angebot ist das wörtlich dasselbe, bei einer Bestellung
  /// wäre `'draft'` ein Stand, den sie nicht kennt – die Filter-Chips zeigten
  /// dann ins Leere.
  String get normalizedStatus =>
      statusOrder.contains(status) ? status : statusOrder.first;

  /// Offen heißt: noch nicht bezahlt.
  ///
  /// Hier und nicht in den Bildschirmen: Der Start-Bildschirm und das
  /// Widget auf dem Startbildschirm zählen dieselbe Zahl, und zwei
  /// Fassungen derselben Regel laufen auseinander.
  bool get isOpen => normalizedStatus != 'paid';

  /// Die Beschriftung eines Standes.
  ///
  /// Hier und nicht in den Bildschirmen: Liste und Start-Bildschirm
  /// beschrifteten dieselben Stände in zwei eigenen `switch`-Blöcken – und
  /// liefen dabei schon auseinander, ein versendetes Angebot hieß in der
  /// Liste „Versendet" und auf dem Start-Bildschirm „Versandt".
  static String statusLabel(String status, String documentType) =>
      switch (status) {
        'paid' => 'Bezahlt',
        'accepted' => 'Angenommen',
        'rejected' => 'Abgelehnt',
        'sent' => documentType == 'quote' ? 'Versendet' : 'Gestellt',
        'open' => 'Offen',
        'ready' => 'Bereit',
        'delivered' => 'Geliefert',
        _ => 'Entwurf',
      };

  /// Die Beschriftung des eigenen Standes – normalisiert, damit nicht ein
  /// typfremder Status durchschlägt.
  String get statusText => statusLabel(normalizedStatus, documentType);

  DateTime get dueDate => date.add(Duration(days: paymentTerms));

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoice_number': invoiceNumber,
      'company_id': companyId,
      'customer_id': customerId,
      'date': date.toIso8601String(),
      'payment_terms': paymentTerms,
      'additional_info': additionalInfo,
      'tax_rate': taxRate,
      'subtotal': subtotal,
      'vat': vat,
      'total': total,
      'synced': synced ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'header_text': headerText,
      'header_text_size': headerTextSize,
      'is_gross_price': isGrossPrice ? 1 : 0,
      'status': status,
      'document_type': documentType,
      'delivery_date': deliveryDate?.toIso8601String(),
      'source_id': sourceId,
      'sender_id': senderId,
      'cash_paid': cashPaid ? 1 : 0,
    };
  }

  factory InvoiceModel.fromMap(Map<String, dynamic> map) {
    return InvoiceModel(
      id: map['id'] as String,
      invoiceNumber: map['invoice_number'] as String,
      companyId: map['company_id'] as String,
      customerId: map['customer_id'] as String,
      date: DateTime.parse(map['date'] as String),
      paymentTerms: map['payment_terms'] as int,
      additionalInfo: map['additional_info'] as String?,
      taxRate: (map['tax_rate'] as num).toDouble(),
      subtotal: (map['subtotal'] as num).toDouble(),
      vat: (map['vat'] as num).toDouble(),
      total: (map['total'] as num).toDouble(),
      synced: (map['synced'] as int) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : null,
      headerText: map['header_text'] as String?,
      headerTextSize: (map['header_text_size'] as int?) ?? 24,
      isGrossPrice: ((map['is_gross_price'] as int?) ?? 1) == 1,
      status: (map['status'] as String?) ?? 'draft',
      documentType: (map['document_type'] as String?) ?? 'invoice',
      deliveryDate: map['delivery_date'] != null
          ? DateTime.parse(map['delivery_date'] as String)
          : null,
      sourceId: map['source_id'] as String?,
      senderId: map['sender_id'] as String?,
      cashPaid: ((map['cash_paid'] as int?) ?? 0) == 1,
    );
  }

  InvoiceModel copyWith({
    String? id,
    String? invoiceNumber,
    String? companyId,
    String? customerId,
    DateTime? date,
    int? paymentTerms,
    String? additionalInfo,
    double? taxRate,
    double? subtotal,
    double? vat,
    double? total,
    bool? synced,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? headerText,
    int? headerTextSize,
    bool? isGrossPrice,
    String? status,
    String? documentType,
    DateTime? deliveryDate,
    String? sourceId,
    String? senderId,
    bool clearSenderId = false,
    bool? cashPaid,
  }) {
    return InvoiceModel(
      id: id ?? this.id,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      companyId: companyId ?? this.companyId,
      customerId: customerId ?? this.customerId,
      date: date ?? this.date,
      paymentTerms: paymentTerms ?? this.paymentTerms,
      additionalInfo: additionalInfo ?? this.additionalInfo,
      taxRate: taxRate ?? this.taxRate,
      subtotal: subtotal ?? this.subtotal,
      vat: vat ?? this.vat,
      total: total ?? this.total,
      synced: synced ?? this.synced,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      headerText: headerText ?? this.headerText,
      headerTextSize: headerTextSize ?? this.headerTextSize,
      isGrossPrice: isGrossPrice ?? this.isGrossPrice,
      status: status ?? this.status,
      documentType: documentType ?? this.documentType,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      sourceId: sourceId ?? this.sourceId,
      senderId: clearSenderId ? null : (senderId ?? this.senderId),
      cashPaid: cashPaid ?? this.cashPaid,
    );
  }

  @override
  String toString() =>
      'InvoiceModel(id: $id, number: $invoiceNumber, total: $total)';
}
