import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'database_service.dart';
import 'honey_service.dart';
import 'place_service.dart';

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
  final PlaceService _places;

  ScanService([DatabaseService? db, HoneyService? honey])
      : _db = db ?? DatabaseService(),
        _honey = honey ?? HoneyService(db),
        _places = PlaceService(db);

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
        // Ein Bienenstand **ist** sein Name: Es gibt keine Zeile, deren
        // Fehlen man prüfen könnte. Steht der Name da, ist der Stand da.
        // Ein Lagerort hat eine Zeile — die bringt den Ablauf mit, und
        // fehlt sie, bleibt es das Ort-Blatt.
        final name = zeile.target.trim();
        if (name.isEmpty) return ScanHit.unknown(wert);
        final ort = await _places.byName(name);
        return ScanHit.place(wert, name,
            number: zeile.targetNumber, flow: ort?.flow);
      default:
        return ScanHit.unknown(wert);
    }
  }

  /// Einen Code lernen.
  ///
  /// Ein zweites Lernen desselben Codes **ersetzt** die Zuordnung: Ein
  /// umgeklebter Aufkleber ist der Normalfall, kein Fehler. Die Kennung der
  /// Zeile wird dabei neu vergeben — gesucht wird ohnehin über den Wert.
  /// [number] gilt nur am Ort: das Fach, auf das das Schild zeigt. Was an
  /// einem Ort getan wird, steht nicht am Schild, sondern am Ort
  /// (`places.flow`).
  Future<ScanCodeModel> learn({
    required String value,
    required String source,
    required String kind,
    required String target,
    int? number,
  }) async {
    final zeile = ScanCodeModel(
      id: const Uuid().v4(),
      value: value.trim(),
      source: source,
      kind: kind,
      target: target.trim(),
      targetNumber: kind == ScanKinds.place ? number : null,
      createdAt: DateTime.now(),
    );
    await _db.upsertScanCode(zeile);
    return zeile;
  }

  /// Die Verknüpfung lösen — am Ding, wo sie angezeigt wird.
  Future<void> forget(String value) => _db.deleteScanCode(value.trim());

  /// Das Ziel eines Ort-Codes ändern — dort, wo der Code angezeigt wird.
  ///
  /// Gebraucht für Schilder, die schon kleben: abziehen und neu kleben wäre
  /// für eine Frage zu viel. Nur am Ort. Kennung und Anlagedatum bleiben —
  /// es ist derselbe Aufkleber.
  ///
  /// Null zurück heißt: den Code gibt es nicht, er zeigt nicht auf einen
  /// Ort, oder der neue Name ist leer. Ein Schild auf einen leeren Namen
  /// zeigte auf nichts; dafür ist „Verknüpfung lösen" da.
  Future<ScanCodeModel?> setTarget(String value, String target,
      {int? number}) async {
    final ziel = target.trim();
    if (ziel.isEmpty) return null;
    final zeile = await _db.getScanCode(value.trim());
    if (zeile == null || zeile.kind != ScanKinds.place) return null;
    final neu = ScanCodeModel(
      id: zeile.id,
      value: zeile.value,
      source: zeile.source,
      kind: zeile.kind,
      target: ziel,
      targetNumber: number,
      createdAt: zeile.createdAt,
    );
    await _db.upsertScanCode(neu);
    return neu;
  }

  /// Welche Codes zeigen auf dieses Ding?
  Future<List<ScanCodeModel>> codesFor(String kind, String target) =>
      _db.getScanCodesForTarget(kind, target.trim());

  /// Alle Ort-Codes — die Aufkleber, die es gibt.
  Future<List<ScanCodeModel>> allPlaceCodes() =>
      _db.getScanCodesByKind(ScanKinds.place);

  /// Einen Aufkleber anlegen, ohne vorher einen zu scannen.
  ///
  /// Der Weg zum ersten Aufkleber: Bisher entstand ein Ort-Code nur beim
  /// Scannen eines fremden Codes oder beim Drucken auf dem Ort-Blatt — und
  /// auf das Blatt kam man nur über einen Scan. Wer noch keinen Aufkleber
  /// hat, kann keinen scannen.
  ///
  /// [value] ist die von Hand eingetippte Nummer eines Aufklebers, der
  /// schon auf der Kiste klebt. Ohne Angabe wird eine erzeugt — dieselbe
  /// Form wie in [placeValue], damit ein von Hand angelegter und ein
  /// gedruckter Aufkleber nicht zu unterscheiden sind.
  ///
  /// Gibt null zurück, wenn [value] schon auf etwas **anderes** zeigt. Still
  /// zu ersetzen hieße, einen Aufkleber vom Eimer zu nehmen, ohne dass es
  /// jemand merkt; der Bildschirm fragt dann nach. Zeigt der Wert schon auf
  /// genau diesen Ort, ist es derselbe Aufkleber und das Fach wird
  /// aufgefrischt.
  ///
  /// Gefragt wird über [resolve] und nicht in `scan_codes`: Volk und Eimer
  /// tragen ihre Kennung selbst und stehen dort gar nicht. Ein Ort-Code auf
  /// die Nummer eines Eimers wäre angelegt und beim Scannen nie gefunden —
  /// der Eimer kommt vorher. Ein Aufkleber, der ins Leere führt, ist
  /// schlimmer als eine fehlende Stelle, also entscheidet dieselbe
  /// Reihenfolge, die auch der Scan nimmt. Auch ein nachgebesserter
  /// Eimer-Treffer zählt: Er legt den Eimer vor, und damit führt der
  /// Aufkleber nicht an seinen Platz.
  Future<ScanCodeModel?> createPlaceCode({
    required String name,
    int? number,
    String? value,
  }) async {
    final ort = name.trim();
    if (ort.isEmpty) return null;

    final gewuenscht = (value ?? '').trim();
    if (gewuenscht.isNotEmpty) {
      final treffer = await resolve(gewuenscht, source: ScanSources.qr);
      final frei = treffer.isUnknown ||
          (treffer.kind == ScanKinds.place &&
              (treffer.place ?? '').trim() == ort);
      if (!frei) return null;
    }

    return learn(
      value: gewuenscht.isEmpty ? _neuerOrtwert() : gewuenscht,
      source: ScanSources.qr,
      kind: ScanKinds.place,
      target: ort,
      number: number,
    );
  }

  /// Ein frischer Wert für einen Ort-Aufkleber.
  ///
  /// Die Form steht an einer Stelle: Ein von Hand angelegter, ein beim
  /// Drucken erzeugter und ein auf einen Chip geschriebener Aufkleber sollen
  /// sich nicht daran unterscheiden lassen, woher sie kamen.
  String _neuerOrtwert() => 'ort-${const Uuid().v4().substring(0, 8)}';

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
    final wert = _neuerOrtwert();
    await learn(
      value: wert,
      source: ScanSources.qr,
      kind: ScanKinds.place,
      target: name,
    );
    return wert;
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

  /// Der Ortsname — der Verweis auf `places.name`, bei einem Bienenstand
  /// der Name an den Völkern.
  final String? place;

  /// Das Fach, auf das das Schild zeigt — oder null für den ganzen Ort.
  final int? number;

  /// Was an diesem Ort getan wird, siehe [PlaceFlows] — gelesen am Ort,
  /// nicht am Schild. Danach entscheidet der Bildschirm, ob er das
  /// Ort-Blatt zeigt oder den Ablauf öffnet, der dort ansteht.
  final String? flow;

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
    this.number,
    this.flow,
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

  ScanHit.place(String value, String name, {int? number, String? flow})
      : this._(
            value: value,
            kind: ScanKinds.place,
            place: name,
            number: number,
            flow: PlaceFlows.normalize(flow));

  /// „Keller Regal · 3" — wohin der Scan führt.
  String get placeLabel => PlaceName.numbered(place, number);

  bool get isUnknown => kind == null;
}
