/// Eine abweichende Absenderanschrift für Rechnungen, Angebote und Briefe.
///
/// Gedacht für den Fall, dass ein Beleg nicht von der Betriebsanschrift aus
/// geht – ein zweiter Standort, ein Verein, ein Marktstand. Die Firma aus den
/// Einstellungen bleibt dabei, wer sie ist: Bankverbindung, Steuernummer und
/// Netzadresse stehen weiter von dort auf dem Beleg. Hier steht nur, **von
/// welcher Anschrift** der Brief kommt.
///
/// Darum hat ein Absender auch kein Konto und keine Steuernummer: Geld geht
/// auf das Konto des Betriebs, auch wenn der Umschlag von anderswo kommt.
/// Zwei Konten wären zwei Betriebe, und das ist ein anderer Umbau.
class SenderModel {
  final String id;

  /// Was in der Kopfzeile und in der Rücksendezeile steht.
  final String name;
  final String street;
  final String zipcode;
  final String city;

  final DateTime createdAt;
  final DateTime? updatedAt;

  SenderModel({
    required this.id,
    required this.name,
    required this.street,
    required this.zipcode,
    required this.city,
    required this.createdAt,
    this.updatedAt,
  });

  /// Die Anschrift in einer Zeile, wie sie in der Liste und in der
  /// Rücksendezone des Belegs erscheint.
  String get oneLine => '$name · $street · $zipcode $city';

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'street': street,
        'zipcode': zipcode,
        'city': city,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory SenderModel.fromMap(Map<String, dynamic> m) => SenderModel(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? '',
        street: (m['street'] as String?) ?? '',
        zipcode: (m['zipcode'] as String?) ?? '',
        city: (m['city'] as String?) ?? '',
        createdAt: m['created_at'] != null
            ? DateTime.parse(m['created_at'] as String)
            : DateTime.now(),
        updatedAt: m['updated_at'] != null
            ? DateTime.parse(m['updated_at'] as String)
            : null,
      );

  SenderModel copyWith({
    String? name,
    String? street,
    String? zipcode,
    String? city,
    DateTime? updatedAt,
  }) =>
      SenderModel(
        id: id,
        name: name ?? this.name,
        street: street ?? this.street,
        zipcode: zipcode ?? this.zipcode,
        city: city ?? this.city,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
