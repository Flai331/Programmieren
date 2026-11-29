/// Imkerei: Ein Einkauf – Ware ist da, hat das gekostet, hier ist der Beleg.
///
/// Was der Imker bei einem Händler kauft: Gläser, Deckel, Zucker,
/// Mittelwände. Der Gegenpart zur Rechnung, aber **kein** Dokument in
/// `invoices`: dort liegen die Belege, die der Imker ausstellt. Dieser hier
/// kommt von außen, hat keinen Empfänger, keine eigene Nummer und wird nicht
/// verschickt.
///
/// **Die Posten der Lieferung sind die Lagerbuchungen** (siehe
/// [StockMovementModel.purchaseId]). Es gibt also keine zweite Wahrheit über
/// Mengen – wie im ganzen Lager, wo der Bestand die Summe seiner Bewegungen
/// ist.
///
/// **[totalGross] ist die Leitzahl, nicht die Summe der Zeilen.** Auf der
/// Rechnung steht Versand, manchmal ein Rabatt. Würde der Betrag aus den
/// Zeilen gerechnet, verschwände der Versand – und der ist eine
/// Betriebsausgabe wie der Zucker. Ein Einkauf **ohne** Posten ist deshalb
/// erlaubt: Werkzeug, Porto, Kursgebühr. Dann fehlt nur die Lagerwirkung.
class PurchaseModel {
  final String id;

  /// Wer geliefert hat. Freitext mit Vorschlägen aus den bisherigen
  /// Einkäufen – bei einer Handvoll Händlern braucht es dafür keinen
  /// Lieferanten-Stamm.
  final String? supplier;

  /// Die Nummer auf **seiner** Rechnung. Freitext: jeder Händler nummeriert
  /// anders, und nachgerechnet wird daran nichts.
  final String? invoiceNumber;

  /// Wann die Ware da war – nicht, wann bestellt wurde. Die Bestellung beim
  /// Händler führt die App nicht.
  final DateTime date;

  /// Was zu zahlen ist, brutto – so wie es auf der Rechnung steht.
  final double totalGross;

  /// Umsatzsteuersatz in Prozent: 19, 7 oder 0. Null heißt „nicht
  /// angegeben" – dann weist die App keine Vorsteuer aus, statt eine zu
  /// erfinden.
  final double? vatRate;

  final bool paid;

  /// Dateiname des Belegfotos in der App-Ablage (siehe `PhotoStorage`).
  final String? receiptPhoto;

  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const PurchaseModel({
    required this.id,
    this.supplier,
    this.invoiceNumber,
    required this.date,
    required this.totalGross,
    this.vatRate,
    this.paid = false,
    this.receiptPhoto,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  /// Ist ein Steuersatz angegeben, aus dem sich eine Vorsteuer ergibt?
  ///
  /// Bei 0 % ist die Antwort nein, obwohl der Satz dasteht: ein Einkauf von
  /// einem Kleinunternehmer trägt keine Vorsteuer, und „0,00 €" auszuweisen
  /// wäre eine Auskunft, die niemand braucht.
  bool get hasVat => vatRate != null && vatRate! > 0;

  /// Der Nettobetrag, aus dem Brutto herausgerechnet.
  ///
  /// Dieselbe Rechnung wie auf dem Beleg des Imkers (`_calculateTotals` im
  /// Rechnungs-Editor): `brutto / (1 + satz/100)`. Der häufige Fehler wäre
  /// `brutto × satz` – bei 119 € und 19 % ergäbe das 22,61 € Vorsteuer statt
  /// 19,00 €.
  double get net => hasVat ? totalGross / (1 + vatRate! / 100) : totalGross;

  /// Die Vorsteuer: was das Finanzamt zurückgibt.
  double get vat => totalGross - net;

  /// Ein Posten in der Preisübernahme-Rückfrage braucht den Nettopreis –
  /// die Vorsteuer bekommt der Imker zurück, sie gehört nicht in den
  /// Lagerwert.
  double netOf(double brutto) => hasVat ? brutto / (1 + vatRate! / 100) : brutto;

  Map<String, dynamic> toMap() => {
        'id': id,
        'supplier': supplier,
        'invoice_number': invoiceNumber,
        'date': date.toIso8601String(),
        'total_gross': totalGross,
        'vat_rate': vatRate,
        'paid': paid ? 1 : 0,
        'receipt_photo': receiptPhoto,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory PurchaseModel.fromMap(Map<String, dynamic> m) => PurchaseModel(
        id: m['id'] as String,
        supplier: m['supplier'] as String?,
        invoiceNumber: m['invoice_number'] as String?,
        date: DateTime.parse(m['date'] as String),
        totalGross: (m['total_gross'] as num?)?.toDouble() ?? 0,
        vatRate: (m['vat_rate'] as num?)?.toDouble(),
        paid: _flag(m['paid']),
        receiptPhoto: m['receipt_photo'] as String?,
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] == null
            ? null
            : DateTime.parse(m['updated_at'] as String),
      );

  /// sqflite bindet kein Dart-`bool`: in der Tabelle steht 0 oder 1. Gelesen
  /// wird nachsichtig, damit eine von Hand gesetzte Spalte nichts umwirft.
  static bool _flag(Object? wert) {
    if (wert is bool) return wert;
    if (wert is num) return wert != 0;
    return false;
  }

  PurchaseModel copyWith({
    String? id,
    String? supplier,
    String? invoiceNumber,
    DateTime? date,
    double? totalGross,
    double? vatRate,
    bool? paid,
    String? receiptPhoto,
    String? note,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      PurchaseModel(
        id: id ?? this.id,
        supplier: supplier ?? this.supplier,
        invoiceNumber: invoiceNumber ?? this.invoiceNumber,
        date: date ?? this.date,
        totalGross: totalGross ?? this.totalGross,
        vatRate: vatRate ?? this.vatRate,
        paid: paid ?? this.paid,
        receiptPhoto: receiptPhoto ?? this.receiptPhoto,
        note: note ?? this.note,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
