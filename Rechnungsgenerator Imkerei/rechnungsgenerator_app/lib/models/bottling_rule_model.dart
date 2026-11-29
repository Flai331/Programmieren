/// Imkerei: Eine Zeile der Abfüll-Vorgabe – was je Glas aus dem Lager geht.
///
/// Beim Abfüllen geht mehr weg als Honig: das leere Glas, das Etikett, der
/// Gewährverschluss, vielleicht ein Karton je zwölf Gläser. Was genau, weiß
/// nur der Imker – deshalb steht es hier und nicht als Regel im Code.
///
/// **Die Vorgabe hängt an der Glasgröße**, nicht am einzelnen Glas-Posten:
/// ein 500-g-Verschluss passt auf jede Sorte. Nur das Etikett ist
/// sortenabhängig; dafür gibt es [BottlingSlots.label], und die Sorte setzt
/// das Abfüllen aus dem Eimer ein. Eine neue Honigsorte braucht damit keine
/// neue Vorgabe – nur ihr Glas und ihr Etikett im Lager.
///
/// Eine Zeile nennt entweder einen **festen Posten** oder eine **Rolle**
/// (Leergut, Etikett, Verschluss), die das Abfüllen über Warengruppe, Größe
/// und Sorte auflöst. Die Rolle kann man hinschreiben, bevor es den Posten
/// gibt – dann sagt der Abfüll-Dialog, was fehlt, statt es zu verschweigen.
/// Der feste Posten ist der freie Fall: Kartons, Spannringe, was sonst noch
/// je Glas draufgeht.
///
/// **Das gefüllte Glas steht hier nicht.** Es ist das Ziel des Abfüllens und
/// nicht einstellbar: ein Glas je Glas. Diese Liste ist die Abgangsseite.
class BottlingRuleModel {
  final String id;

  /// Für welche Glasgröße die Zeile gilt, in Gramm – 250, 500, 1000.
  final int jarSizeG;

  /// Was diese Zeile bezeichnet, siehe [BottlingSlots].
  final String slot;

  /// Der feste Lagerposten – nur bei [BottlingSlots.item] gesetzt.
  ///
  /// Ohne Fremdschlüssel in der Tabelle, mit Absicht: ein gelöschter Posten
  /// soll die Zeile sichtbar kaputt machen („Posten gelöscht") und nicht
  /// stillschweigend aus der Vorgabe verschwinden.
  final String? itemId;

  /// Wieviel je abgefülltem Glas abgeht.
  ///
  /// In der Regel 1. Zwei, wenn Vorder- und Rückenschild einzeln geführt
  /// werden; ein Zwölftel, wenn ein Karton zwölf Gläser fasst – deshalb eine
  /// Kommazahl und keine ganze.
  final double quantityPerJar;

  final int sortOrder;

  final DateTime createdAt;

  const BottlingRuleModel({
    required this.id,
    required this.jarSizeG,
    required this.slot,
    this.itemId,
    this.quantityPerJar = 1,
    this.sortOrder = 0,
    required this.createdAt,
  });

  /// Steht hier ein fester Posten – oder eine Rolle, die das Abfüllen erst
  /// auflöst?
  bool get isItem => slot == BottlingSlots.item;

  /// Wieviel bei [jars] Gläsern abgeht.
  double quantityFor(int jars) => jars * quantityPerJar;

  /// Taugt die Zeile zum Buchen? Ein fester Posten ohne Posten tut es nicht –
  /// so eine Zeile entsteht, wenn der Posten gelöscht wurde.
  bool get isComplete {
    if (quantityPerJar <= 0) return false;
    return isItem ? (itemId ?? '').isNotEmpty : true;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'jar_size_g': jarSizeG,
        'slot': slot,
        'item_id': itemId,
        'quantity_per_jar': quantityPerJar,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
      };

  factory BottlingRuleModel.fromMap(Map<String, dynamic> m) =>
      BottlingRuleModel(
        id: m['id'] as String,
        jarSizeG: (m['jar_size_g'] as num?)?.toInt() ?? 0,
        slot: (m['slot'] as String?) ?? BottlingSlots.item,
        itemId: m['item_id'] as String?,
        // Eine fehlende Menge als 1 lesen und nicht als 0: eine Zeile ohne
        // Menge ist ein Versehen, und 0 würde sie stillschweigend wirkungslos
        // machen.
        quantityPerJar: (m['quantity_per_jar'] as num?)?.toDouble() ?? 1,
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: m['created_at'] == null
            ? DateTime.now()
            : DateTime.parse(m['created_at'] as String),
      );

  BottlingRuleModel copyWith({
    String? id,
    int? jarSizeG,
    String? slot,
    String? itemId,
    bool clearItemId = false,
    double? quantityPerJar,
    int? sortOrder,
    DateTime? createdAt,
  }) =>
      BottlingRuleModel(
        id: id ?? this.id,
        jarSizeG: jarSizeG ?? this.jarSizeG,
        slot: slot ?? this.slot,
        itemId: clearItemId ? null : (itemId ?? this.itemId),
        quantityPerJar: quantityPerJar ?? this.quantityPerJar,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt ?? this.createdAt,
      );

  @override
  String toString() => 'BottlingRuleModel($jarSizeG g, $slot'
      '${itemId == null ? '' : '/$itemId'}, ×$quantityPerJar)';
}

/// Was eine Zeile der Abfüll-Vorgabe bezeichnet.
///
/// Drei Rollen und der freie Fall. Der Grund für die Rollen: ein Etikett
/// lässt sich nicht festlegen, bevor man weiß, welche Sorte abgefüllt wird –
/// und Leergut wie Verschluss hängen an der Größe, die die Vorgabe schon
/// kennt. Sie zeigen außerdem auf Posten, die es noch nicht gibt, und daran
/// hängt der Hinweis „fehlt – anlegen" im Abfüll-Dialog.
class BottlingSlots {
  /// Ein fester Lagerposten aus `item_id` – Kartons, Spannringe, alles
  /// Übrige.
  static const String item = 'posten';

  /// Das leere Glas dieser Größe: Warengruppe Gläser, Füllgewicht.
  static const String emptyJar = 'leergut';

  /// Das Etikett der abgefüllten Sorte: Warengruppe Etiketten, Sorte des
  /// Eimers, Füllgewicht.
  static const String label = 'etikett';

  /// Der Gewährverschluss dieser Größe: Warengruppe Verschlüsse,
  /// Füllgewicht. Ohne Sorte – ein 500-g-Verschluss passt auf jeden Honig.
  static const String seal = 'verschluss';

  /// Reihenfolge, in der eine neue Vorgabe vorgeschlagen wird.
  static const List<String> all = [emptyJar, label, seal, item];

  static String labelOf(String slot) => switch (slot) {
        emptyJar => 'Leergut dieser Größe',
        label => 'Etikett dieser Sorte',
        seal => 'Gewährverschluss dieser Größe',
        _ => 'Lagerposten',
      };
}
