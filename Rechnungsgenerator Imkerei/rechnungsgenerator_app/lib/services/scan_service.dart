import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'database_service.dart';
import 'honey_service.dart';

/// Was hinter einem gelesenen Code steckt — und wie er gelernt wird.
///
/// Der ganze Dienst steht und fällt mit der **Reihenfolge** in [resolve]:
/// Was sich ableiten lässt, wird nicht nachgeschlagen. Ein Volk trägt seine
/// Kennung selbst (`hives.qr_id`), ein Eimer seinen Code
/// (`honey_buckets.code`) — ein selbst gedruckter Aufkleber braucht deshalb
/// keine Zeile in `scan_codes`, und eine veraltete gelernte Zeile kann einen
/// echten Treffer nicht verdecken.
class ScanService {
  final DatabaseService _db;
  final HoneyService _honey;

  ScanService([DatabaseService? db, HoneyService? honey])
      : _db = db ?? DatabaseService(),
        _honey = honey ?? HoneyService(db);

  /// Einen gelesenen Code zuordnen.
  ///
  /// Der Weg, in dieser Reihenfolge:
  ///
  ///   1. **Volk** — über `getHiveByQrId`. Zeichengenau, keine Auslegung.
  ///   2. **Eimer, zeichengenau** — der Code steht so auf dem Eimer.
  ///   3. **gelernt** — `scan_codes`, für fremde Codes, Chip-Nummern und
  ///      Orte. Auch zeichengenau.
  ///   4. **Eimer, nachgebessert** — erst jetzt die großzügigen Stufen von
  ///      `BucketCode.match`: Verwechslungen ausgeglichen, Kürzel verwischt,
  ///      ein Zeichen Abstand. Der Treffer kommt mit
  ///      [ScanHit.needsConfirmation] zurück und wird vorgelegt, nicht
  ///      gelaufen.
  ///   5. **unbekannt** — dann fragt der Bildschirm nach.
  ///
  /// **Warum das Geratene hinter das Gelernte gehört:** Ein fremder
  /// Aufkleber mit der Zifferkette 42 darin würde von Stufe 3 des Abgleichs
  /// dem Eimer 42 zugeschlagen — obwohl dasselbe Etikett ausdrücklich auf
  /// etwas anderes gelernt wurde. Ein Rateschritt darf eine ausdrückliche
  /// Zuordnung nicht überstimmen.
  ///
  /// [source] wandert nur in eine neue Zeile beim Lernen; **gesucht** wird
  /// allein über den Wert. Ein Chip und ein Aufkleber mit demselben Inhalt
  /// führen zum selben Ding, und das ist Absicht.
  Future<ScanHit> resolve(String value, {required String source}) async {
    final wert = value.trim();
    if (wert.isEmpty) return const ScanHit.unknown('');

    final volk = await _db.getHiveByQrId(wert);
    if (volk != null) return ScanHit.hive(wert, volk);

    final eimer = await _honey.lookupCode(wert);
    if (eimer.bucket != null && !eimer.needsConfirmation) {
      return ScanHit.bucket(wert, eimer.bucket!);
    }

    final gelernt = await _db.getScanCode(wert);
    if (gelernt != null) return _ausGelernt(wert, gelernt);

    if (eimer.bucket != null) {
      return ScanHit.bucket(wert, eimer.bucket!, needsConfirmation: true);
    }

    return ScanHit.unknown(wert);
  }

  /// Eine gelernte Zeile zum Ding machen, auf das sie zeigt.
  ///
  /// **Geprüft wird, ob das Ziel noch da ist.** Ein gelöschter Eimer mit
  /// einem Aufkleber darauf ist kein Absturz und auch kein leerer
  /// Bildschirm, sondern „unbekannt" — und damit die Rückfrage, die den
  /// Aufkleber neu vergibt.
  Future<ScanHit> _ausGelernt(String wert, ScanCodeModel zeile) async {
    switch (zeile.kind) {
      case ScanKinds.hive:
        final volk = await _db.getHive(zeile.target);
        return volk == null ? ScanHit.unknown(wert) : ScanHit.hive(wert, volk);
      case ScanKinds.bucket:
        final eimer = await _db.getHoneyBucket(zeile.target);
        return eimer == null
            ? ScanHit.unknown(wert)
            : ScanHit.bucket(wert, eimer);
      case ScanKinds.place:
        // Ein Ort **ist** sein Name: Es gibt keine Zeile, deren Fehlen man
        // prüfen könnte. Steht der Name da, ist der Ort da.
        final name = zeile.target.trim();
        return name.isEmpty ? ScanHit.unknown(wert) : ScanHit.place(wert, name);
      default:
        return ScanHit.unknown(wert);
    }
  }

  /// Einen Code lernen.
  ///
  /// Ein zweites Lernen desselben Codes **ersetzt** die Zuordnung: Ein
  /// umgeklebter Aufkleber ist der Normalfall, kein Fehler. Die Kennung der
  /// Zeile wird dabei neu vergeben — gesucht wird ohnehin über den Wert.
  Future<ScanCodeModel> learn({
    required String value,
    required String source,
    required String kind,
    required String target,
  }) async {
    final zeile = ScanCodeModel(
      id: const Uuid().v4(),
      value: value.trim(),
      source: source,
      kind: kind,
      target: target.trim(),
      createdAt: DateTime.now(),
    );
    await _db.upsertScanCode(zeile);
    return zeile;
  }

  /// Die Verknüpfung lösen — am Ding, wo sie angezeigt wird.
  Future<void> forget(String value) => _db.deleteScanCode(value.trim());

  /// Welche Codes zeigen auf dieses Ding?
  Future<List<ScanCodeModel>> codesFor(String kind, String target) =>
      _db.getScanCodesForTarget(kind, target.trim());

  /// Der Wert, den ein Etikett für diesen Ort trägt — vorhanden oder neu.
  ///
  /// Volk und Eimer tragen ihre Kennung selbst; ein Ort hat keine, weil es
  /// ihn in der Datenbank nicht gibt. Also wird einmal einer erzeugt und
  /// über [learn] auf den Namen gelegt.
  ///
  /// Zeigt schon ein Code hierher, kommt **der** zurück. Bei jedem Druck
  /// einen neuen zu erzeugen hieße, dass der Zettel von letzter Woche und
  /// der von heute am selben Regal zwei verschiedene Dinge wären.
  Future<String> placeValue(String name) async {
    final vorhanden = await codesFor(ScanKinds.place, name);
    if (vorhanden.isNotEmpty) return vorhanden.first.value;
    final wert = 'ort-${const Uuid().v4().substring(0, 8)}';
    await learn(
      value: wert,
      source: ScanSources.qr,
      kind: ScanKinds.place,
      target: name,
    );
    return wert;
  }

  /// Die Orte, die in den Daten schon vorkommen.
  ///
  /// Gelesen, **nicht gespeichert**: Lagerplatz, Stand und Wärmeschrank sind
  /// Texte an Eimern und Völkern, und ein Verzeichnis daneben wäre eine
  /// zweite Wahrheit. Für die Rückfrage „Wozu gehört diese Nummer?" reicht
  /// das — wer einen neuen Ort braucht, tippt ihn.
  ///
  /// Rein und ohne Datenbank, damit die Regel ohne Gerät prüfbar ist.
  static List<String> placesFrom({
    required List<HoneyBucketModel> buckets,
    required List<HiveModel> hives,
  }) {
    final namen = <String>{};
    for (final eimer in buckets) {
      _sammle(namen, eimer.location);
    }
    for (final volk in hives) {
      _sammle(namen, volk.location);
      _sammle(namen, volk.position);
    }
    final liste = namen.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return liste;
  }

  /// Getrimmt und ohne Leere. Ein Platz „ " ist kein Ort, und ein Vorschlag
  /// aus Leerzeichen wäre im Auswahlblatt eine leere Zeile.
  static void _sammle(Set<String> hinein, String? wert) {
    final name = (wert ?? '').trim();
    if (name.isNotEmpty) hinein.add(name);
  }
}

/// Das Ergebnis eines Scans.
///
/// Genau eines der drei Felder [hive], [bucket], [place] ist gesetzt — oder
/// keines, dann ist [isUnknown] wahr und der Bildschirm fragt nach.
class ScanHit {
  /// Der gelesene Wert, getrimmt. Steht auch bei „unbekannt" da: Er ist das,
  /// was gelernt wird.
  final String value;

  /// [ScanKinds] — oder null, wenn der Code unbekannt ist.
  final String? kind;

  final HiveModel? hive;
  final HoneyBucketModel? bucket;

  /// Der Ortsname. Ein Ort hat keine Zeile, nur diesen Namen.
  final String? place;

  /// Wurde der Treffer nachgebessert? Dann wird er vorgelegt, nicht
  /// gelaufen — bei einem zeichengenauen Treffer wäre die Rückfrage eine
  /// Zumutung.
  final bool needsConfirmation;

  const ScanHit._({
    required this.value,
    this.kind,
    this.hive,
    this.bucket,
    this.place,
    this.needsConfirmation = false,
  });

  const ScanHit.unknown(String value) : this._(value: value);

  ScanHit.hive(String value, HiveModel volk)
      : this._(value: value, kind: ScanKinds.hive, hive: volk);

  ScanHit.bucket(String value, HoneyBucketModel eimer,
      {bool needsConfirmation = false})
      : this._(
            value: value,
            kind: ScanKinds.bucket,
            bucket: eimer,
            needsConfirmation: needsConfirmation);

  ScanHit.place(String value, String name)
      : this._(value: value, kind: ScanKinds.place, place: name);

  bool get isUnknown => kind == null;
}
