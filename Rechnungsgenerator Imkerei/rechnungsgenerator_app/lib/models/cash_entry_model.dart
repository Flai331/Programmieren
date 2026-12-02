/// Imkerei: Geld, das ohne Rechnung hereingekommen ist.
///
/// Seine Worte: „Würde immer mal wieder die Summe aus der Kasse und PayPal
/// eintragen." Genau so ist dieses Modell gebaut – als **Summe**, nicht als
/// Verkauf. Umsatz war in dieser App bis hierher ausschließlich die Summe
/// der Rechnungen; was am Hoftor und auf dem Markt in die Kasse ging, stand
/// nirgends.
///
/// **Kein Kunde und keine Zeilen.** Was in der Kasse liegt, ist das Ergebnis
/// eines Markttages oder eines Monats am Hoftor – wer da gekauft hat, weiß
/// hinterher niemand mehr, und eine Spalte dafür stünde für immer leer. Wer
/// einen Beleg braucht, schreibt eine Rechnung; das ist der andere Weg und
/// er bleibt, wie er ist.
///
/// Der Betrag ist **brutto**, wie er in der Kasse liegt, und größer als
/// null. Eine Rückzahlung wird berichtigt, indem der Eintrag geändert oder
/// gelöscht wird – eine negative Einnahme wäre eine Zahl, die in jeder
/// Summe anders gemeint ist.
class CashEntryModel {
  final String id;

  /// Wann das Geld kam. Nicht wann es eingetragen wurde – eingetragen wird
  /// „immer mal wieder", und die Auswertung rechnet nach Jahren.
  final DateTime date;

  /// Brutto, in Euro, größer als null.
  final double amount;

  /// Woher: siehe [CashSources].
  final String source;

  /// „Markt Samstag", „Hoftor Oktober" – das, was in einem Jahr die Frage
  /// beantwortet, was diese Summe war.
  final String? note;

  final DateTime createdAt;

  const CashEntryModel({
    required this.id,
    required this.date,
    required this.amount,
    required this.source,
    this.note,
    required this.createdAt,
  });

  /// Wie die Quelle auf dem Bildschirm heißt.
  String get sourceLabel => CashSources.labelOf(source);

  /// „Kasse · Markt Samstag" – oder nur die Quelle.
  String get label {
    final notiz = (note ?? '').trim();
    return notiz.isEmpty ? sourceLabel : '$sourceLabel · $notiz';
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'amount': amount,
        'source': source,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory CashEntryModel.fromMap(Map<String, dynamic> m) => CashEntryModel(
        id: m['id'] as String,
        date: DateTime.parse(m['date'] as String),
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        source: CashSources.normalize(m['source'] as String?),
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  CashEntryModel copyWith({
    String? id,
    DateTime? date,
    double? amount,
    String? source,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
  }) =>
      CashEntryModel(
        id: id ?? this.id,
        date: date ?? this.date,
        amount: amount ?? this.amount,
        source: source ?? this.source,
        note: clearNote ? null : (note ?? this.note),
        createdAt: createdAt ?? this.createdAt,
      );
}

/// Woher das Geld kam.
///
/// Festes Verzeichnis im Code, wie [StockReasons]: Die Schlüssel stehen in
/// der Datenbank und werden nie umbenannt – ein verschobener Schlüssel
/// zeigte jede alte Zeile auf die falsche Quelle. Neue kommen unten dazu.
class CashSources {
  CashSources._();

  /// Die Geldkassette: Hoftor, Markt, Verkostung.
  static const String cash = 'kasse';

  static const String paypal = 'paypal';

  /// Überweisung ohne Rechnung – der Stammkunde, der einfach schickt.
  static const String transfer = 'ueberweisung';

  static const String other = 'sonstiges';

  static const List<String> all = [cash, paypal, transfer, other];

  static const Map<String, String> _labels = {
    cash: 'Kasse',
    paypal: 'PayPal',
    transfer: 'Überweisung',
    other: 'Sonstiges',
  };

  static String labelOf(String source) => _labels[source] ?? source;

  /// Ein unbekannter oder fehlender Schlüssel liest sich als „Sonstiges".
  ///
  /// Lieber eine Einnahme mit vager Quelle als eine, die beim Laden
  /// umkippt: Der Betrag ist das, was zählt.
  static String normalize(String? source) {
    final key = (source ?? '').trim().toLowerCase();
    return all.contains(key) ? key : other;
  }
}
