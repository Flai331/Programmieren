/// Die Stufen, die eine unbezahlte Rechnung durchlaufen kann.
///
/// Drei und nicht mehr: Was nach der zweiten Mahnung kommt, ist keine
/// Mahnung mehr, sondern ein Brief vom Anwalt oder ein Mahnverfahren — und
/// das gehört nicht in diese App.
///
/// Die Zahl hinter jeder Stufe steht in der Datenbank. Darum ist sie
/// festgeschrieben und wird nicht aus der Reihenfolge abgeleitet: Eine neue
/// Stufe dazwischen würde sonst alles Verschickte umdeuten.
enum DunningStage {
  /// Freundlich, ohne Vorwurf: vielleicht ist die Rechnung untergegangen.
  reminder(1, 'Zahlungserinnerung'),

  /// Die erste Mahnung. Ab hier steht eine Frist drin.
  first(2, '1. Mahnung'),

  /// Die zweite. Danach ist in der App Schluss.
  second(3, '2. Mahnung');

  const DunningStage(this.level, this.label);

  /// Der Wert in der Spalte `stage`.
  final int level;

  /// Die Beschriftung in der Oberfläche.
  final String label;

  /// Die Stufe zu einem gespeicherten Wert.
  ///
  /// Gibt null für alles Unbekannte zurück, statt auf die erste Stufe zu
  /// fallen: Eine Zeile aus einer späteren Fassung der App als
  /// „Zahlungserinnerung" zu lesen hieße, eine zweite Mahnung zu verharmlosen.
  static DunningStage? ofLevel(int? level) {
    for (final stufe in DunningStage.values) {
      if (stufe.level == level) return stufe;
    }
    return null;
  }

  /// Die Stufe, die nach dieser kommt — null nach der zweiten Mahnung.
  DunningStage? get next => switch (this) {
        DunningStage.reminder => DunningStage.first,
        DunningStage.first => DunningStage.second,
        DunningStage.second => null,
      };
}

/// Auf welchem Weg eine Stufe hinausgegangen ist.
///
/// Nicht, was der Imker vorhatte, sondern was wirklich passiert ist: Fällt
/// die Mail auf das Teilen-Blatt zurück (keine Adresse beim Kunden, keine
/// Mail-App), steht hier [shared] und nicht [mail]. „Per Mail" an einer
/// Zeile, die über WhatsApp ging, wäre eine falsche Auskunft.
enum DunningRoute {
  /// Per Mail, mit der Rechnung im Anhang.
  mail('mail', 'per Mail'),

  /// Über das Teilen-Blatt — WhatsApp, Signal, was dort angeboten wird.
  shared('geteilt', 'geteilt'),

  /// Von Hand abgehakt: angerufen, auf dem Markt angesprochen.
  byHand('hand', 'von Hand');

  const DunningRoute(this.code, this.label);

  /// Der Wert in der Spalte `route`.
  final String code;
  final String label;

  static DunningRoute ofCode(String? code) {
    for (final weg in DunningRoute.values) {
      if (weg.code == code) return weg;
    }
    // Von Hand ist die harmloseste Annahme: Sie behauptet nicht, dass eine
    // Mail hinausgegangen ist.
    return DunningRoute.byHand;
  }
}

/// Eine verschickte Zahlungserinnerung oder Mahnung.
class PaymentReminderModel {
  final String id;

  /// Die Rechnung, um die es geht.
  final String invoiceId;

  final DunningStage stage;

  /// Wann sie hinausgegangen ist. Das ist nicht die Anlagezeit: eine von
  /// Hand nachgetragene Mahnung kann von vorletzter Woche sein.
  final DateTime sentAt;

  final DunningRoute route;

  /// Platz für das, was die App nicht weiß — „am Telefon zugesagt für
  /// Freitag".
  final String note;

  final DateTime createdAt;

  const PaymentReminderModel({
    required this.id,
    required this.invoiceId,
    required this.stage,
    required this.sentAt,
    required this.route,
    this.note = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'invoice_id': invoiceId,
        'stage': stage.level,
        'sent_at': sentAt.toIso8601String(),
        'route': route.code,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  /// Aus einer Zeile.
  ///
  /// Wirft bei unbekannter Stufe oder fehlendem Datum, statt still etwas
  /// anzunehmen: `DatabaseService.readList` macht daraus eine gemeldete
  /// unleserliche Zeile, und die sieht der Imker. Eine zweite Mahnung als
  /// „Zahlungserinnerung" zu lesen wäre schlimmer als eine Meldung.
  static PaymentReminderModel fromMap(Map<String, dynamic> map) {
    final stufe = DunningStage.ofLevel(map['stage'] as int?);
    if (stufe == null) {
      throw FormatException('Unbekannte Mahnstufe: ${map['stage']}');
    }
    final verschickt = DateTime.tryParse((map['sent_at'] as String?) ?? '');
    if (verschickt == null) {
      throw FormatException('Mahnung ohne Datum: ${map['sent_at']}');
    }
    return PaymentReminderModel(
      id: (map['id'] as String?) ?? '',
      invoiceId: (map['invoice_id'] as String?) ?? '',
      stage: stufe,
      sentAt: verschickt,
      route: DunningRoute.ofCode(map['route'] as String?),
      note: (map['note'] as String?) ?? '',
      createdAt:
          DateTime.tryParse((map['created_at'] as String?) ?? '') ?? verschickt,
    );
  }
}
