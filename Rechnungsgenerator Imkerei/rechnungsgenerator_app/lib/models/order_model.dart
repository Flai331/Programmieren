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
///
/// **Vier Wege aus einer Bestellung**, und nur zwei davon beenden sie:
/// eine Rechnung daraus ([OrderService.toInvoice]) und der Haken „erledigt"
/// ([doneAt]). Die anderen zwei beenden sie gerade *nicht*: [deliveredAt]
/// heißt „Ware raus, Rechnung fehlt noch", [cashPendingAt] heißt „Ware raus
/// und ausgebucht, das Bargeld fehlt noch".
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

  /// Wann die Ware beim Kunden war.
  ///
  /// **Nicht dasselbe wie [doneAt].** Der Haken heißt „vom Tisch, kein Beleg
  /// nötig"; dieses Datum heißt „raus, Rechnung kommt noch". Darum ist eine
  /// ausgelieferte Bestellung ausdrücklich **nicht** erledigt – sie bleibt
  /// offen und nagt weiter, bis eine Rechnung auf sie zeigt oder jemand sie
  /// abhakt (siehe [OrderService.isSettled] und
  /// [OrderService.needsInvoice]).
  ///
  /// Ein Zeitpunkt und kein Schalter, damit „seit wann fehlt die Rechnung?"
  /// beantwortbar bleibt – dieselbe Überlegung wie bei [doneAt].
  final DateTime? deliveredAt;

  /// Seit wann auf das Bargeld gewartet wird.
  ///
  /// Der Fall dazwischen: Die Ware ist raus, eine Rechnung soll es nicht
  /// geben, aber bezahlt ist auch nichts. Bis hierher gab es nur „Rechnung
  /// fehlt" (und die soll es nicht geben) oder „erledigt" (und das ist es
  /// nicht) – wer bar liefert und aufs Geld wartet, musste sich eines von
  /// beidem aussuchen, und beides war falsch.
  ///
  /// **Die Gläser sind dabei schon gebucht.** Das ist der Unterschied zu
  /// [deliveredAt], das nichts bucht: Die Ware ist beim Kunden, also ist sie
  /// nicht mehr im Lager, und „frei zum Verkauf" muss das wissen.
  ///
  /// Ein Zeitpunkt und kein Schalter, wie [doneAt] und [deliveredAt]: „seit
  /// wann warte ich auf das Geld?" ist die Frage, die man stellt.
  ///
  /// Kommt das Geld, wird [doneAt] gesetzt und dieses Datum bleibt stehen –
  /// dann steht da, wie lange es gedauert hat.
  final DateTime? cashPendingAt;

  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const OrderModel({
    required this.id,
    required this.customerId,
    this.wantedBy,
    this.plannedDate,
    this.doneAt,
    this.deliveredAt,
    this.cashPendingAt,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  /// Von Hand abgehakt? Sagt nichts über eine Rechnung – siehe
  /// [OrderService.isSettled], das beides zusammennimmt.
  bool get isDone => doneAt != null;

  /// Ist die Ware raus? Sagt nichts darüber, ob sie abgerechnet ist – das
  /// ist genau der Punkt dieses Datums.
  bool get isDelivered => deliveredAt != null;

  /// Wartet dieser Merkzettel auf Bargeld?
  ///
  /// Nur solange noch nichts da ist: Ist [doneAt] gesetzt, ist das Geld
  /// gekommen, und [cashPendingAt] sagt dann nur noch, seit wann es
  /// ausstand. Sonst stünde „wartet auf Geld" an einem Vorgang, der bezahlt
  /// ist.
  bool get isCashPending => cashPendingAt != null && doneAt == null;

  /// Der Termin, nach dem sich die Liste richtet.
  ///
  /// Der Wunsch des Kunden geht vor: er ist die Zusage, die zu halten ist.
  /// Steht keiner da, bleibt der eigene Plan – und ohne beides ist der
  /// Merkzettel terminlos und wandert ans Ende.
  DateTime? get dueDate => wantedBy ?? plannedDate;

  /// Das Datum, nach dem die Liste sortiert ([OrderService.sorted]).
  ///
  /// Ist die Ware raus, zählt der Liefertag: seitdem fehlt die Rechnung, und
  /// die am längsten fehlende gehört nach oben. Der Wunschtermin hat sich
  /// dann erledigt – er wäre sonst ein Datum, das nichts mehr verlangt.
  ///
  /// Wartet der Merkzettel auf Bargeld, zählt der Tag, an dem das Warten
  /// anfing: Danach richtet sich, wem man zuerst nachgeht. Er kann nach dem
  /// Liefertag liegen – geliefert heute, bar vereinbart nächste Woche.
  DateTime? get sortDate => cashPendingAt ?? deliveredAt ?? dueDate;

  Map<String, dynamic> toMap() => {
    'id': id,
    'customer_id': customerId,
    'wanted_by': wantedBy?.toIso8601String(),
    'planned_date': plannedDate?.toIso8601String(),
    'done_at': doneAt?.toIso8601String(),
    'delivered_at': deliveredAt?.toIso8601String(),
    'cash_pending_at': cashPendingAt?.toIso8601String(),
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
    deliveredAt: _datum(m['delivered_at']),
    cashPendingAt: _datum(m['cash_pending_at']),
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
    DateTime? deliveredAt,
    bool clearDeliveredAt = false,
    DateTime? cashPendingAt,
    bool clearCashPendingAt = false,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => OrderModel(
    id: id ?? this.id,
    customerId: customerId ?? this.customerId,
    wantedBy: clearWantedBy ? null : (wantedBy ?? this.wantedBy),
    plannedDate: clearPlannedDate ? null : (plannedDate ?? this.plannedDate),
    doneAt: clearDoneAt ? null : (doneAt ?? this.doneAt),
    deliveredAt: clearDeliveredAt ? null : (deliveredAt ?? this.deliveredAt),
    cashPendingAt: clearCashPendingAt
        ? null
        : (cashPendingAt ?? this.cashPendingAt),
    note: clearNote ? null : (note ?? this.note),
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// Ab wann eine fehlende Rechnung drängt.
///
/// Die Ware ist beim Kunden, die Rechnung noch nicht geschrieben – das ist
/// ein Zustand mit Verfallsdatum. Nach dieser Frist färbt sich der Hinweis
/// rot, wie bei einem überfälligen Termin.
///
/// Einstellbar wie die Wärmeschrank-Stunden ([HoneyWarmer]): die Zahl liegt
/// unter [AppNumbers.invoiceGraceDays] in den App-Einstellungen, wird beim
/// Laden hier hineingeschoben und von hier gelesen – nicht bei jeder Abfrage
/// aus der Datenbank geholt.
class OrderInvoiceDeadline {
  /// Fünf Tage. Lang genug, dass ein Wochenende dazwischen passt, kurz
  /// genug, dass die Lieferung noch erinnerlich ist.
  static const int defaultDays = 5;

  static int _days = defaultDays;

  /// Die eingestellte Frist in Tagen. Von Haus aus [defaultDays].
  static int get days => _days;

  /// Die Einstellung übernehmen. Unbrauchbares fällt auf die Vorgabe
  /// zurück – eine Frist von null Tagen wäre keine, und eine von zehn
  /// Jahren auch nicht.
  static void apply(double? days) {
    if (days == null || days.isNaN) {
      _days = defaultDays;
      return;
    }
    final gerundet = days.round();
    _days = (gerundet < 1 || gerundet > 365) ? defaultDays : gerundet;
  }

  static void useDefaults() => _days = defaultDays;
}
