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
/// * **Orte** — Lagerplatz, Stand, Wärmeschrank. Die gibt es in der
///   Datenbank als Zeile nicht (siehe [ScanKinds.place]).
///
/// [value] ist eindeutig: Ein Code zeigt auf genau ein Ding. Wird derselbe
/// Code ein zweites Mal gelernt, **ersetzt** das die alte Zuordnung — ein
/// umgeklebter Aufkleber ist der Normalfall, kein Fehler.
class ScanCodeModel {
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
  /// Ort **der Name selbst** — einen Ort gibt es nur als Text.
  final String target;

  /// Was an diesem Platz getan wird, siehe [ScanRoles] — oder null.
  ///
  /// Nur Ort-Codes tragen eine Rolle, und auch die meisten nicht: ein
  /// Lagerplatz ist einfach ein Lagerplatz. Der Aufkleber am Wärmeschrank
  /// dagegen soll nicht die Ortsliste öffnen, sondern fragen, welche Eimer
  /// hineingestellt werden. **Das steht am Code, nicht am Ort:** derselbe
  /// Raum kann der Platz des Melitherms und der Abfüllplatz sein, und was
  /// gemeint ist, weiß der Aufkleber, den man scannt.
  final String? role;

  final DateTime createdAt;

  const ScanCodeModel({
    required this.id,
    required this.value,
    required this.source,
    required this.kind,
    required this.target,
    this.role,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'value': value,
        'source': source,
        'kind': kind,
        'target': target,
        'role': role,
        'created_at': createdAt.toIso8601String(),
      };

  factory ScanCodeModel.fromMap(Map<String, dynamic> m) => ScanCodeModel(
        id: m['id'] as String,
        value: m['value'] as String,
        source: m['source'] as String,
        kind: m['kind'] as String,
        target: m['target'] as String,
        role: m['role'] as String?,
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
  /// Für die drei gibt es keine Tabelle: Sie sind Texte an anderen Dingen
  /// (`honey_buckets.location`, `hives.location`, `hives.position`). Drei
  /// Tabellen dafür wären drei Pflegeaufgaben; stattdessen sagt der Name,
  /// was der Ort ist — „Keller Regal B3", „Wärmeschrank 1",
  /// „Stand Waldrand".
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

/// Was an einem Platz getan wird — die Rolle eines Ort-Codes.
///
/// Ein Code mit Rolle führt nicht in die Ortsliste, sondern in den Ablauf,
/// der dort ansteht. Eine Rolle ist nichts, was sich aus dem Namen ableiten
/// ließe: ein Ort namens „Keller" kann der Platz des Melitherms sein, und
/// „Wärmeschrank 2" gar keiner. Darum wird sie beim Lernen des Codes gesagt.
class ScanRoles {
  ScanRoles._();

  /// Eimer hineinstellen, Uhren sehen, Eimer austragen.
  static const String warmer = 'waermeschrank';

  /// Eimer anhängen, das Intervall laufen sehen, den Lauf abschließen.
  ///
  /// Eine eigene Rolle und nicht der Wärmeschrank: Dort zählt eine Dauer in
  /// Stunden und am Ende kommt der Eimer heraus; hier zählt ein Intervall in
  /// Minuten und am Ende ist der Honig wieder flüssig. Dass beides auf
  /// derselben Uhr ([BucketTimerModel]) steht, ändert daran nichts.
  static const String melitherm = 'melitherm';

  /// Abfüllen: einen Eimer wählen und in Gläser buchen.
  ///
  /// Eine eigene Rolle, weil am Abfüllplatz kein Gerät steht, auf das etwas
  /// wartet: Hier wird gebucht, was gerade in die Gläser läuft. Der Eimer
  /// muss dafür nicht an diesem Platz stehen – gewählt wird aus allem, was
  /// noch Inhalt hat, und was hier steht, steht oben.
  static const String bottling = 'abfuellen';

  /// Regal: Eimer hinstellen und wegnehmen, Material entnehmen.
  ///
  /// Eine eigene Rolle, weil hier nichts läuft und nichts wartet: Am Regal
  /// wird nur bewegt. Der gewöhnliche Ort-Code **zeigt**, was dort steht;
  /// dieser hier **ändert** es, ohne dass man erst den Eimer suchen muss.
  static const String shelf = 'regal';

  /// Weitere kommen, wenn ihr Ablauf steht – ein Aufkleber, der auf nichts
  /// führt, ist ein falsches Versprechen.
  static const List<String> all = [warmer, melitherm, bottling, shelf];

  /// Wie die Rolle auf dem Bildschirm heißt. Ohne Rolle: der gewöhnliche
  /// Ort-Code, und der sagt das auch so.
  static String label(String? role) => switch (role) {
        warmer => 'Wärmeschrank',
        melitherm => 'Melitherm',
        bottling => 'Abfüllplatz',
        shelf => 'Regal',
        _ => 'gewöhnlicher Ort',
      };

  /// Ein Satz über das, was der Aufkleber tut — für die Rollenwahl.
  ///
  /// Er steht hier und nicht im Dialog, weil die Rollen an zwei Stellen zur
  /// Wahl stehen (beim ersten Scan und nachträglich in der Karte „Aufkleber
  /// und Chips"); zweimal hingeschrieben würde er zweimal altern.
  static String hint(String? role) => switch (role) {
        warmer => 'fragt, welche Eimer hineinkommen und wie lange',
        melitherm => 'hängt einen Eimer an und lässt das Intervall laufen',
        bottling => 'wählt einen Eimer und bucht ihn in Gläser',
        shelf => 'stellt Eimer hin oder nimmt sie weg, bucht Material heraus',
        _ => 'zeigt, was dort steht',
      };

  /// Leeres und Unbekanntes ist keine Rolle.
  ///
  /// Ein Code aus einer älteren Fassung hat keine Spalte gehabt, und ein
  /// Wert, den diese Fassung nicht kennt, soll den Scan nicht ins Leere
  /// führen — dann bleibt es der gewöhnliche Ort-Code.
  static String? normalize(String? role) {
    final wert = (role ?? '').trim();
    return all.contains(wert) ? wert : null;
  }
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
