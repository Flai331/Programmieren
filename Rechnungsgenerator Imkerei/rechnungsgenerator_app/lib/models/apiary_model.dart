/// Imkerei: Ein Bienenstand — „Hausstand", „Waldstand", „Begattungsstand".
///
/// Bis Build 81 war der Stand ein Freitext an jedem Volk: Derselbe Stand
/// stand als „Hausstand", „hausstand" und „Hausstand " in der Auswahl, und
/// was über ihn galt — wo er liegt, wem das Land gehört, wie man hinkommt —
/// stand nirgends. Seit Build 82 ist der Stand eine Zeile, wie der Ort seit
/// Build 63.
///
/// Der **Name** bleibt der Verweis: Am Volk steht dieser Text in
/// `hives.location`, an der Blütezeit in `bloom_spans.location`, am Schild
/// in `scan_codes.target`. Umbenennen zieht über [NameFields.hiveLocation]
/// mit, Löschen ist gesperrt, solange noch etwas darauf steht. Eine
/// Kennung an den Völkern wäre eine zweite Wahrheit über denselben Namen.
///
/// Der **Aufstellungsort** steht nicht hier, sondern am Volk
/// (`hives.position`, mit seinem Kürzel in `place_shorts`): „Hausstand" ist
/// der Stand, „Reihe 2" der Platz darauf. Die Nummer eines Volkes zählt je
/// Aufstellungsort und beginnt dort wieder bei 1.
class ApiaryModel {
  final String id;

  /// Der Name, wie er überall erscheint — „Hausstand".
  final String name;

  /// Adresse oder Flurbezeichnung zum Hinfinden.
  final String? address;

  /// Breite und Länge. Beide oder keine: eine halbe Koordinate zeigt
  /// nirgendwohin, darum setzt [hasCoordinates] erst, wenn beide da sind.
  final double? latitude;
  final double? longitude;

  /// Wem das Land gehört.
  final String? landowner;

  /// Was mit dem Eigentümer abgesprochen ist — Pacht, Zufahrt, Telefon.
  ///
  /// Getrennt von [note]: Die Notiz gilt dem Stand (steiler Weg, Zaun
  /// abschließen), diese der Absprache. Zusammen in einem Feld wäre beides
  /// nur zu finden, indem man alles liest.
  final String? landownerNote;

  final String? note;

  /// Die Reihenfolge in der Liste. Der Hausstand, an dem man täglich
  /// vorbeigeht, soll oben stehen und nicht dort, wo das Alphabet ihn
  /// hinlegt.
  final int sortOrder;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const ApiaryModel({
    required this.id,
    required this.name,
    this.address,
    this.latitude,
    this.longitude,
    this.landowner,
    this.landownerNote,
    this.note,
    this.sortOrder = 0,
    required this.createdAt,
    this.updatedAt,
  });

  /// Ob sich der Stand in der Karte öffnen lässt.
  bool get hasCoordinates => latitude != null && longitude != null;

  /// Die Koordinaten, wie sie auf dem Schirm stehen — sechs Nachkommastellen
  /// sind rund ein Zehntelmeter, genauer braucht es für einen Stand nicht.
  String get coordinateText => hasCoordinates
      ? '${latitude!.toStringAsFixed(6)}, ${longitude!.toStringAsFixed(6)}'
      : '';

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'landowner': landowner,
        'landowner_note': landownerNote,
        'note': note,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory ApiaryModel.fromMap(Map<String, dynamic> m) => ApiaryModel(
        id: m['id'] as String,
        name: m['name'] as String,
        address: m['address'] as String?,
        latitude: (m['latitude'] as num?)?.toDouble(),
        longitude: (m['longitude'] as num?)?.toDouble(),
        landowner: m['landowner'] as String?,
        landownerNote: m['landowner_note'] as String?,
        note: m['note'] as String?,
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] == null
            ? null
            : DateTime.parse(m['updated_at'] as String),
      );

  ApiaryModel copyWith({
    String? name,
    String? address,
    double? latitude,
    double? longitude,
    bool coordinatesCleared = false,
    String? landowner,
    String? landownerNote,
    String? note,
    int? sortOrder,
    DateTime? updatedAt,
  }) =>
      ApiaryModel(
        id: id,
        name: name ?? this.name,
        address: address ?? this.address,
        latitude: coordinatesCleared ? null : (latitude ?? this.latitude),
        longitude: coordinatesCleared ? null : (longitude ?? this.longitude),
        landowner: landowner ?? this.landowner,
        landownerNote: landownerNote ?? this.landownerNote,
        note: note ?? this.note,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Eine Koordinate aus dem, was der Imker eintippt.
///
/// Er tippt, was auf dem Handy steht, und das steht in mehreren Formen da:
/// `52.1234, 9.5678` aus der Karte, `52.1234 9.5678` ohne Komma,
/// `52,1234 / 9,5678` mit deutschem Dezimalkomma. Alle drei sollen
/// ankommen — und was keine Koordinate ist, soll **nicht** zu einer
/// gemacht werden: Ein Stand an der falschen Stelle ist schlimmer als ein
/// Stand ohne Koordinate.
class Coordinates {
  final double latitude;
  final double longitude;

  const Coordinates(this.latitude, this.longitude);

  /// Zwei Zahlen aus einem Text, oder null.
  ///
  /// Das deutsche Dezimalkomma ist nur dann eines, wenn im Text kein
  /// Trennkomma steht: `52,1234 9,5678` hat zwei Dezimalkommas,
  /// `52.1234, 9.5678` ein Trennkomma. Beides zugleich (`52,1 , 9,5`) ist
  /// nicht zu unterscheiden und wird darum abgelehnt.
  static Coordinates? parse(String? text) {
    final roh = (text ?? '').trim();
    if (roh.isEmpty) return null;

    final teile = _teile(roh);
    if (teile == null) return null;

    final breite = double.tryParse(teile.$1);
    final laenge = double.tryParse(teile.$2);
    if (breite == null || laenge == null) return null;
    if (breite.isNaN || laenge.isNaN) return null;
    if (breite < -90 || breite > 90) return null;
    if (laenge < -180 || laenge > 180) return null;
    return Coordinates(breite, laenge);
  }

  /// Der Text in zwei Zahlen zerlegt, beide mit Punkt als Dezimaltrenner.
  static (String, String)? _teile(String roh) {
    // Erst der Weg ohne Komma: `52.1234 9.5678` oder `52.1234 / 9.5678`.
    if (!roh.contains(',')) {
      final stuecke = _trennen(roh);
      return stuecke == null ? null : (stuecke.$1, stuecke.$2);
    }

    // Genau zwei Dezimalkommas und kein weiteres Trennzeichen davor:
    // `52,1234 9,5678`.
    final kommas = ','.allMatches(roh).length;
    if (kommas == 2) {
      final stuecke = _trennen(roh.replaceAll(',', '.'));
      return stuecke == null ? null : (stuecke.$1, stuecke.$2);
    }

    // Ein Komma: das ist das Trennzeichen — `52.1234, 9.5678`.
    if (kommas == 1) {
      final stuecke = roh.split(',');
      final links = stuecke[0].trim();
      final rechts = stuecke[1].trim();
      if (links.isEmpty || rechts.isEmpty) return null;
      // Beide Hälften müssen je **eine** Zahl sein. `52.1 9.5, 3` nicht.
      if (_trennen(links) != null || _trennen(rechts) != null) return null;
      return (links, rechts);
    }

    return null;
  }

  /// Zwei Zahlen, getrennt durch Leerzeichen oder Schrägstrich. Nur wenn
  /// genau zwei herauskommen — drei Zahlen sind keine Koordinate.
  static (String, String)? _trennen(String text) {
    final stuecke = text
        .split(RegExp(r'[\s/]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (stuecke.length != 2) return null;
    return (stuecke[0], stuecke[1]);
  }
}
