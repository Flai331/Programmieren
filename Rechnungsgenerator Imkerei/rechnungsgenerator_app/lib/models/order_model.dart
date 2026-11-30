/// Imkerei: Eine Bestellung – ein Merkzettel, kein Beleg.
///
/// Wer will was bis wann. Mehr steht nicht drin: keine Nummer, kein
/// Steuersatz, kein Preis, kein PDF. Das sind alles Dinge der Rechnung, und
/// die entsteht erst beim Liefern ([OrderService.toInvoice]).
///
/// **Es ist absichtlich keine Zeile in `invoices`.** Dort liegen die Belege,
/// die der Imker ausstellt – die haben eine Nummer, Summen und einen
/// Steuersatz, und ein halb gefülltes Dokument sieht aus wie ein kaputter
/// Beleg. Die Bestellungen, die vor dieser Trennung als Dokument angelegt
/// wurden, bleiben dort stehen und bleiben lesbar; umgeschrieben wird
/// nichts, denn dabei gingen ihre Preise verloren.
///
/// **„Abgerechnet" ist kein Feld.** Es ist genau dann wahr, wenn eine
/// Rechnung auf diesen Merkzettel zeigt ([InvoiceModel.sourceId]) – dieselbe
/// Regel, die auch an den alten Bestell-Belegen gilt. Ein gespeicherter Stand
/// könnte der Wirklichkeit widersprechen: löschte man die Rechnung wieder,
/// bliebe die Bestellung „abgerechnet".
class OrderModel {
  final String id;

  /// Wer bestellt hat. Ein Kunde aus dem Adressbuch – die Rechnung braucht
  /// später seine Anschrift, und ein Freitextname hätte keine.
  final String customerId;

  /// Bis wann der Kunde die Ware **spätestens** haben will.
  ///
  /// Danach ist sie überfällig. Darf leer bleiben: „irgendwann, wenn du
  /// wieder abfüllst" ist eine gültige Bestellung.
  final DateTime? wantedBy;

  /// Der geplante Liefertermin – wann der Imker sie bringen will.
  ///
  /// Zwei Termine statt einem, weil sie Verschiedenes sagen: der eine ist
  /// die Zusage des Kunden, der andere der eigene Plan. Fallen sie
  /// auseinander, ist genau das die Auskunft, die man sehen will.
  final DateTime? plannedDate;

  /// Wann der Merkzettel von Hand abgehakt wurde – ohne Rechnung.
  ///
  /// Für den Direktverkauf an der Tür: Geld in die Hand, kein Beleg. Ohne
  /// diesen Haken zöge sich die Liste mit Vorgängen zu, die längst erledigt
  /// sind. Es ist ein Datum und kein Schalter, damit „seit wann" beantwortbar
  /// bleibt.
  final DateTime? doneAt;

  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const OrderModel({
    required this.id,
    required this.customerId,
    this.wantedBy,
    this.plannedDate,
    this.doneAt,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  /// Von Hand abgehakt? Sagt nichts über eine Rechnung – siehe
  /// [OrderService.isSettled], das beides zusammennimmt.
  bool get isDone => doneAt != null;

  /// Der Termin, nach dem sich die Liste richtet.
  ///
  /// Der Wunsch des Kunden geht vor: er ist die Zusage, die zu halten ist.
  /// Steht keiner da, bleibt der eigene Plan – und ohne beides ist der
  /// Merkzettel terminlos und wandert ans Ende.
  DateTime? get dueDate => wantedBy ?? plannedDate;

  Map<String, dynamic> toMap() => {
        'id': id,
        'customer_id': customerId,
        'wanted_by': wantedBy?.toIso8601String(),
        'planned_date': plannedDate?.toIso8601String(),
        'done_at': doneAt?.toIso8601String(),
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory OrderModel.fromMap(Map<String, dynamic> m) => OrderModel(
        id: m['id'] as String,
        customerId: (m['customer_id'] as String?) ?? '',
        wantedBy: _datum(m['wanted_by']),
        plannedDate: _datum(m['planned_date']),
        doneAt: _datum(m['done_at']),
        note: m['note'] as String?,
        createdAt: _datum(m['created_at']) ?? DateTime.now(),
        updatedAt: _datum(m['updated_at']),
      );

  static DateTime? _datum(Object? wert) {
    if (wert is! String || wert.isEmpty) return null;
    return DateTime.tryParse(wert);
  }

  /// Die Termine und die Notiz lassen sich **löschen**, nicht nur ändern:
  /// ein `null` in `wantedBy` wäre bei der üblichen `??`-Schreibweise nicht
  /// von „nicht angegeben" zu unterscheiden, und ein versehentlich gesetzter
  /// Termin bliebe für immer stehen. Darum die `clear…`-Schalter.
  OrderModel copyWith({
    String? id,
    String? customerId,
    DateTime? wantedBy,
    bool clearWantedBy = false,
    DateTime? plannedDate,
    bool clearPlannedDate = false,
    DateTime? doneAt,
    bool clearDoneAt = false,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      OrderModel(
        id: id ?? this.id,
        customerId: customerId ?? this.customerId,
        wantedBy: clearWantedBy ? null : (wantedBy ?? this.wantedBy),
        plannedDate:
            clearPlannedDate ? null : (plannedDate ?? this.plannedDate),
        doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
        note: clearNote ? null : (note ?? this.note),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
