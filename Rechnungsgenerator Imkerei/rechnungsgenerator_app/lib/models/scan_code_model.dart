import 'place_name.dart';

/// Imkerei: Ein gelernter Code — diese Nummer gehört zu diesem Ding.
///
/// **Hier steht nur, was sich nicht ableiten lässt.** Ein Volk trägt seine
/// Kennung schon selbst (`hives.qr_id`), ein Eimer seinen Code
/// (`honey_buckets.code`) — ein selbst gedruckter Aufkleber braucht deshalb
/// keine Zeile hier. Gelernt wird dreierlei:
///
/// * **fremde Codes** — der Aufkleber, der schon auf dem Eimer klebte, die
///   Zifferkette vom Händler;
/// * **Chip-Nummern** — die Seriennummer eines NFC-Chips. Sie steht fest im
///   Chip und ist auch dann lesbar, wenn er sich nicht beschreiben lässt;
/// * **Orte** — Lagerplatz, Stand, Wärmeschrank (siehe [ScanKinds.place]).
///
/// [value] ist eindeutig: Ein Code zeigt auf genau ein Ding. Wird derselbe
/// Code ein zweites Mal gelernt, **ersetzt** das die alte Zuordnung — ein
/// umgeklebter Aufkleber ist der Normalfall, kein Fehler.
class ScanCodeModel {
  // Was an einem Ort getan wird, stand bis Build 62 hier als `role`. Das
  // war der falsche Ort: Kleben zwei Schilder am Wärmeschrank, dürfen sie
  // nicht zwei verschiedene Dinge behaupten. Jetzt steht der Ablauf am Ort
  // selbst (`places.flow`, siehe [PlaceFlows]).
  final String id;

  /// Der gelesene Code oder die Chip-Nummer, wie sie vom Gerät kam.
  final String value;

  /// Woher die Lesung kam: [ScanSources.qr] oder [ScanSources.nfc]. Nur zum
  /// Anzeigen — gefunden wird ein Code über [value], egal wie er gelesen
  /// wurde. Ein Chip und ein Aufkleber mit demselben Wert sind dasselbe.
  final String source;

  /// Worauf der Code zeigt: [ScanKinds].
  final String kind;

  /// Das Ziel. Bei Volk und Eimer die Kennung (`hive.id`, `bucket.id`), beim
  /// Ort **der Name** — er ist der Verweis auf `places.name`, und bei einem
  /// Bienenstand der Name an den Völkern.
  final String target;

  /// Das Fach, auf das ein Ort-Schild zeigt — oder null für den ganzen Ort.
  ///
  /// Damit lässt sich ein leeres Regalfach beschildern: „Keller Regal · 3"
  /// führt an genau dieses Fach, auch wenn gerade nichts darin steht.
  final int? targetNumber;

  final DateTime createdAt;

  const ScanCodeModel({
    required this.id,
    required this.value,
    required this.source,
    required this.kind,
    required this.target,
    this.targetNumber,
    required this.createdAt,
  });

  /// Wohin das Schild führt: „Keller Regal · 3" oder nur „Keller Regal".
  String get targetLabel => kind == ScanKinds.place
      ? PlaceName.numbered(target, targetNumber)
      : target;

  Map<String, dynamic> toMap() => {
        'id': id,
        'value': value,
        'source': source,
        'kind': kind,
        'target': target,
        'target_number': targetNumber,
        'created_at': createdAt.toIso8601String(),
      };

  factory ScanCodeModel.fromMap(Map<String, dynamic> m) => ScanCodeModel(
        id: m['id'] as String,
        value: m['value'] as String,
        source: m['source'] as String,
        kind: m['kind'] as String,
        target: m['target'] as String,
        targetNumber: (m['target_number'] as num?)?.toInt(),
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

/// Worauf ein Code zeigen kann.
class ScanKinds {
  ScanKinds._();

  static const String hive = 'volk';
  static const String bucket = 'eimer';

  /// Lagerort, Stand und Wärmeschrank — **eine** Art.
  ///
  /// Der Lagerort ist seit Build 63 eine Zeile ([PlaceModel]), der
  /// Bienenstand noch ein Name an den Völkern. Für das Schild macht das
  /// keinen Unterschied: Es zeigt auf einen Namen, und was dort getan
  /// wird, steht am Ziel.
  static const String place = 'ort';

  static const List<String> all = [hive, bucket, place];

  /// Wie die Art auf dem Bildschirm heißt.
  static String label(String kind) => switch (kind) {
        hive => 'Volk',
        bucket => 'Eimer',
        place => 'Ort',
        _ => kind,
      };
}

/// Woher eine Lesung kam.
class ScanSources {
  ScanSources._();

  static const String qr = 'qr';
  static const String nfc = 'nfc';

  static String label(String source) => switch (source) {
        qr => 'QR-Code',
        nfc => 'NFC-Chip',
        _ => source,
      };
}
