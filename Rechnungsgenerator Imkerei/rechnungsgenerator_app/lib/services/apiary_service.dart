import 'package:uuid/uuid.dart';

import '../models/apiary_model.dart';
import '../models/hive_model.dart';
import '../models/hive_order.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';
import 'name_list_service.dart';

/// Die Bienenstände: lesen, anlegen, umbenennen, löschen, ordnen.
///
/// Der Standname ist der Verweis — am Volk, an der Blütezeit, am Schild.
/// Darum liegt das Umbenennen **nicht** hier, sondern in [NameListService]:
/// Dort steht, in welchen Spalten die Namen stehen, und zwei Listen davon
/// wären zwei Wahrheiten. Dieser Dienst ergänzt nur die Zeile in `apiaries`
/// und die Regeln, die es vorher nicht gab.
///
/// Nach dem Vorbild von [PlaceService] — derselbe Weg für dasselbe Problem.
class ApiaryService {
  final DatabaseService _db;
  final NameListService _namen;

  ApiaryService([DatabaseService? db])
      : _db = db ?? DatabaseService(),
        _namen = NameListService(db);

  // ── Lesen ──────────────────────────────────────────────────────

  /// Alle Stände in ihrer Reihenfolge.
  Future<List<ApiaryModel>> all() async {
    final db = await _db.database;
    final reihen = await db.query('apiaries', orderBy: 'sort_order, name');
    return reihen.map(ApiaryModel.fromMap).toList();
  }

  /// Der Stand zu einem Namen — groß und klein geschrieben ist derselbe.
  Future<ApiaryModel?> byName(String? name) async {
    final gesucht = (name ?? '').trim().toLowerCase();
    if (gesucht.isEmpty) return null;
    final db = await _db.database;
    final reihen = await db.query('apiaries',
        where: 'LOWER(TRIM(name)) = ?', whereArgs: [gesucht], limit: 1);
    return reihen.isEmpty ? null : ApiaryModel.fromMap(reihen.first);
  }

  /// Wo der Name noch steht — für den Satz vor dem Löschen.
  Future<NameUsage> usage(ApiaryModel stand) =>
      _namen.usage(NameFields.hiveLocation, stand.name);

  /// Die Völker an diesem Stand, nach Aufstellungsort gruppiert.
  ///
  /// Nur die, die noch dort stehen: Ein abgegebenes Volk hat den Platz
  /// freigemacht, und wer die 3 vergeben will, soll ihn frei sehen.
  ///
  /// Die Reihenfolge kommt aus [HiveOrder] – derselben Stelle wie in der
  /// Völkerliste und beim Durchgehen am Stand. Zwei eigene Sortierungen
  /// wären zwei Wahrheiten darüber, welches Volk das nächste ist.
  Future<List<ApiarySpot>> spots(String? name) async {
    final gesucht = (name ?? '').trim().toLowerCase();
    if (gesucht.isEmpty) return const [];
    final db = await _db.database;
    final reihen = await db.query(
      'hives',
      where: "LOWER(TRIM(COALESCE(location, ''))) = ?",
      whereArgs: [gesucht],
    );

    final aktive = <HiveModel>[];
    for (final reihe in reihen) {
      final volk = HiveModel.fromMap(reihe);
      if (volk.isActive) aktive.add(volk);
    }

    final nach = <String, List<HiveModel>>{};
    for (final volk in HiveOrder.byApiary(aktive)) {
      final platz = (volk.position ?? '').trim();
      nach.putIfAbsent(platz, () => <HiveModel>[]).add(volk);
    }

    return [
      for (final eintrag in nach.entries)
        ApiarySpot(eintrag.key, eintrag.value),
    ];
  }

  // ── Schreiben ──────────────────────────────────────────────────

  /// Einen Stand anlegen. Gibt null zurück, wenn es ging, sonst den Grund.
  Future<String?> create({
    required String name,
    String? address,
    Coordinates? coordinates,
    String? landowner,
    String? landownerNote,
    String? note,
  }) async {
    final sauber = name.trim();
    final problem = await _pruefe(sauber);
    if (problem != null) return problem;

    final db = await _db.database;
    final hoechste =
        await db.rawQuery('SELECT MAX(sort_order) AS m FROM apiaries');
    final reihe = ((hoechste.first['m'] as num?)?.toInt() ?? -1) + 1;
    await db.insert(
        'apiaries',
        ApiaryModel(
          id: const Uuid().v4(),
          name: sauber,
          address: _oderNull(address),
          latitude: coordinates?.latitude,
          longitude: coordinates?.longitude,
          landowner: _oderNull(landowner),
          landownerNote: _oderNull(landownerNote),
          note: _oderNull(note),
          sortOrder: reihe,
          createdAt: DateTime.now(),
        ).toMap());
    FeedbackService.log('🐝 Bienenstand angelegt: „$sauber"');
    return null;
  }

  /// Adresse, Koordinaten, Eigentümer und Notizen ändern. Der **Name** geht
  /// über [rename] — er steht an den Völkern und muss dort mitwandern.
  Future<String?> update(
    ApiaryModel stand, {
    String? address,
    Coordinates? coordinates,
    bool clearCoordinates = false,
    String? landowner,
    String? landownerNote,
    String? note,
  }) async {
    final db = await _db.database;
    await db.update(
      'apiaries',
      stand
          .copyWith(
            address: (address ?? '').trim(),
            latitude: coordinates?.latitude,
            longitude: coordinates?.longitude,
            coordinatesCleared: clearCoordinates,
            landowner: (landowner ?? '').trim(),
            landownerNote: (landownerNote ?? '').trim(),
            note: (note ?? '').trim(),
            updatedAt: DateTime.now(),
          )
          .toMap(),
      where: 'id = ?',
      whereArgs: [stand.id],
    );
    return null;
  }

  /// Umbenennen — und überall mitziehen.
  ///
  /// Heißt der neue Name wie ein vorhandener Stand, werden die beiden
  /// **zusammengelegt**: Die Völker ziehen um, die alte Zeile geht weg, die
  /// Angaben des Zielstandes bleiben. Das ist die Reparatur für einen
  /// Tippfehler — und der Bildschirm sagt es vorher.
  ///
  /// Die Nummern bleiben, wie sie sind: Sie zählen je Aufstellungsort, und
  /// der ändert sich beim Umbenennen des Standes nicht. Erst wenn zwei
  /// Stände mit demselben Aufstellungsort zusammenkommen, kann eine Nummer
  /// doppelt stehen — darum sagt [mergeWarning] das vorher.
  Future<String?> rename(ApiaryModel stand, String neu) async {
    final sauber = neu.trim();
    if (sauber.isEmpty) return 'Ein Stand braucht einen Namen.';
    if (sauber == stand.name) return null;

    final ziel = await byName(sauber);
    final db = await _db.database;

    // Erst die Verweise, dann die Zeile: Bricht das Umschreiben ab, steht
    // der Stand noch unter seinem alten Namen da und nichts ist verwaist.
    await _namen.rename(NameFields.hiveLocation, stand.name, sauber);

    if (ziel != null && ziel.id != stand.id) {
      await db.delete('apiaries', where: 'id = ?', whereArgs: [stand.id]);
      FeedbackService.log(
          '🐝 Bienenstände zusammengelegt: „${stand.name}" → „${ziel.name}"');
      return null;
    }
    await db.update('apiaries', {'name': sauber},
        where: 'id = ?', whereArgs: [stand.id]);
    FeedbackService.log('🐝 Bienenstand umbenannt: „${stand.name}" → „$sauber"');
    return null;
  }

  /// Der Satz vor dem Zusammenlegen, oder null, wenn nichts zusammenkommt.
  ///
  /// Dass zwei Stände zu einem werden, steht immer da — das ist nicht
  /// rückgängig zu machen. Der **Nummernhinweis** steht nur dann dabei, wenn
  /// beide Stände denselben Aufstellungsort haben: Die Nummer zählt je
  /// Aufstellungsort, nicht je Stand, und nur dort können nach dem
  /// Zusammenlegen zwei Völker dieselbe tragen. Ein Hinweis, der immer
  /// kommt, wird überlesen.
  Future<String?> mergeWarning(ApiaryModel stand, String neu) async {
    final sauber = neu.trim();
    if (sauber.isEmpty || sauber == stand.name) return null;
    final ziel = await byName(sauber);
    if (ziel == null || ziel.id == stand.id) return null;

    final hier = {for (final s in await spots(stand.name)) s.name};
    final dort = {for (final s in await spots(ziel.name)) s.name};
    final geteilt = hier.intersection(dort);
    if (geteilt.isEmpty) {
      return 'Den Stand „${ziel.name}" gibt es schon — die beiden werden '
          'zusammengelegt.';
    }
    final liste = (geteilt.toList()..sort())
        .map((p) => p.isEmpty ? 'ohne Aufstellungsort' : '„$p"')
        .join(', ');
    return 'Den Stand „${ziel.name}" gibt es schon — die beiden werden '
        'zusammengelegt. Beide haben $liste: Dort können danach zwei Völker '
        'dieselbe Nummer tragen. Sieh die Nummern nach.';
  }

  /// Einen Stand löschen, auf dem nichts mehr steht.
  ///
  /// Die Schilder, die darauf zeigten, gehen mit — ein Schild ohne Stand
  /// ist Papier.
  Future<String?> remove(ApiaryModel stand) async {
    final belegt = await usage(stand);
    if (!belegt.isFree) {
      return 'Hier steht noch etwas: ${belegt.phrase}. Erst umsetzen, dann '
          'löschen.';
    }
    await _namen.delete(NameFields.hiveLocation, stand.name);
    final db = await _db.database;
    await db.delete('apiaries', where: 'id = ?', whereArgs: [stand.id]);
    FeedbackService.log('🐝 Bienenstand gelöscht: „${stand.name}"');
    return null;
  }

  /// Die Reihenfolge neu setzen — die Liste, wie sie auf dem Schirm steht.
  Future<void> reorder(List<ApiaryModel> staende) async {
    final db = await _db.database;
    final stapel = db.batch();
    for (var i = 0; i < staende.length; i++) {
      stapel.update('apiaries', {'sort_order': i},
          where: 'id = ?', whereArgs: [staende[i].id]);
    }
    await stapel.commit(noResult: true);
  }

  // ── Die Regeln ─────────────────────────────────────────────────

  /// Was einem Stand im Weg steht, oder null.
  Future<String?> _pruefe(String name, {String? eigeneId}) async {
    if (name.isEmpty) return 'Ein Stand braucht einen Namen.';
    final doppelt = await byName(name);
    if (doppelt != null && doppelt.id != eigeneId) {
      return 'Den Stand „${doppelt.name}" gibt es schon.';
    }
    return null;
  }

  static String? _oderNull(String? text) {
    final sauber = (text ?? '').trim();
    return sauber.isEmpty ? null : sauber;
  }
}

/// Ein Aufstellungsort am Stand und die Völker darauf.
///
/// Die Lücken zwischen den Nummern werden **gerechnet** und nicht
/// gespeichert: Stehen 1, 2 und 4 da, ist die 3 frei. Wie viele Plätze der
/// Aufstellungsort insgesamt hat, weiß die App nicht — und soll es nicht
/// raten: Hinter der höchsten Nummer kann noch Platz sein oder auch nicht.
class ApiarySpot {
  /// Der Aufstellungsort. Leer heißt: Völker ohne Aufstellungsort.
  final String name;

  final List<HiveModel> hives;

  const ApiarySpot(this.name, this.hives);

  /// Die vergebenen Nummern, aufsteigend.
  List<int> get numbers {
    final zahlen = <int>{
      for (final volk in hives)
        if (volk.number != null) volk.number!,
    }.toList()
      ..sort();
    return zahlen;
  }

  /// Die freien Plätze **bis zur höchsten** vergebenen Nummer.
  ///
  /// Gezählt wird ab **1**: Die Plätze sind von links nach rechts
  /// durchnummeriert, der erste trägt also die 1. Stehen die Völker 5 und 6
  /// da, sind 1 bis 4 wirklich frei — da wurde abgegeben oder umgesetzt.
  ///
  /// **Hinter** der höchsten Nummer wird nichts behauptet: Ob nach Volk 10
  /// noch ein Platz kommt, weiß die App nicht, und eine erfundene 11 wäre
  /// ein falsches Versprechen.
  List<int> get gaps {
    final zahlen = numbers;
    if (zahlen.isEmpty) return const [];
    final vergeben = zahlen.toSet();
    final luecken = <int>[];
    for (var n = 1; n < zahlen.last; n++) {
      if (!vergeben.contains(n)) luecken.add(n);
    }
    return luecken;
  }

  /// Zwei Völker auf derselben Nummer — das darf es nicht geben, und wenn
  /// doch (zusammengelegte Stände), soll es dastehen.
  List<int> get duplicates {
    final gezaehlt = <int, int>{};
    for (final volk in hives) {
      final nummer = volk.number;
      if (nummer == null) continue;
      gezaehlt[nummer] = (gezaehlt[nummer] ?? 0) + 1;
    }
    final doppelt = [
      for (final e in gezaehlt.entries)
        if (e.value > 1) e.key,
    ]..sort();
    return doppelt;
  }
}
