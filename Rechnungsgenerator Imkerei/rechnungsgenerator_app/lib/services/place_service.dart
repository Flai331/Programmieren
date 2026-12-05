import 'package:uuid/uuid.dart';

import '../models/place_model.dart';
import '../utils/feedback_service.dart';
import 'app_settings_keys.dart';
import 'database_service.dart';
import 'name_list_service.dart';
import 'stock_place_service.dart';

/// Die Orte: lesen, anlegen, umbenennen, löschen, ordnen.
///
/// Der Ortsname ist der Verweis — am Eimer, am Schild, in der
/// Verlaufszeile. Darum liegt das Umbenennen **nicht** hier, sondern in
/// [NameListService]: Dort steht, in welchen Spalten die Namen stehen, und
/// zwei Listen davon wären zwei Wahrheiten. Dieser Dienst ergänzt nur die
/// Zeile in `places` und die Regeln, die es vorher nicht gab.
class PlaceService {
  final DatabaseService _db;
  final NameListService _namen;
  final StockPlaceService _lagerorte;

  PlaceService([DatabaseService? db])
      : _db = db ?? DatabaseService(),
        _namen = NameListService(db),
        _lagerorte = StockPlaceService(db);

  // ── Lesen ──────────────────────────────────────────────────────

  /// Alle Orte in ihrer Reihenfolge.
  Future<List<PlaceModel>> all() async {
    final db = await _db.database;
    final reihen = await db.query('places', orderBy: 'sort_order, name');
    return reihen.map(PlaceModel.fromMap).toList();
  }

  /// Nur die Orte, an denen etwas liegen kann — die Lagerort-Auswahl.
  ///
  /// Der Abfüllplatz fällt hier heraus, der Wärmeschrank bleibt: Ein Eimer
  /// darin liegt darin.
  Future<List<PlaceModel>> storing() async {
    final db = await _db.database;
    final reihen =
        await db.query('places', where: 'stores = 1', orderBy: 'sort_order, name');
    return reihen.map(PlaceModel.fromMap).toList();
  }

  /// Der Ort zu einem Namen — groß und klein geschrieben ist derselbe.
  Future<PlaceModel?> byName(String? name) async {
    final gesucht = (name ?? '').trim().toLowerCase();
    if (gesucht.isEmpty) return null;
    final db = await _db.database;
    final reihen = await db.query('places',
        where: 'LOWER(TRIM(name)) = ?', whereArgs: [gesucht], limit: 1);
    return reihen.isEmpty ? null : PlaceModel.fromMap(reihen.first);
  }

  /// Was an diesem Ort getan wird, oder null.
  ///
  /// Das fragt der Scanner: Ein Schild führt in den Ablauf des Ortes, auf
  /// den es zeigt — und wenn der Ort keinen hat, auf sein Blatt.
  Future<String?> flowOf(String? name) async => (await byName(name))?.flow;

  /// Wo der Name noch steht — für den Satz vor dem Löschen.
  Future<NameUsage> usage(PlaceModel ort) =>
      _namen.usage(NameFields.storagePlace, ort.name);

  /// Die Platznummern, die in diesem Ort schon vergeben sind.
  ///
  /// Zum **Anzeigen**, nicht zum Vorschlagen: Die Nummer tippt der Imker
  /// selbst. Eine vorgeschlagene Nummer wäre geraten, und ein Eimer, der
  /// nach dem Vorschlag im falschen Fach steht, ist schlimmer als keine
  /// Nummer.
  ///
  /// Gezählt werden Eimer **und** Material: In Fach 1 steht entweder ein
  /// Eimer oder ein Karton Gläser, und wer die 1 vergeben will, muss
  /// beides sehen. Darum eine Abfrage über beide Tabellen und nicht zwei
  /// Listen, die nebeneinander herlaufen.
  Future<List<int>> usedNumbers(String? name) async {
    final gesucht = (name ?? '').trim().toLowerCase();
    if (gesucht.isEmpty) return const [];
    final db = await _db.database;
    final reihen = await db.rawQuery(
      'SELECT DISTINCT place_number AS nummer FROM honey_buckets '
      // Einfache Anführungszeichen: In SQLite ist "" ein Spaltenname und
      // kein leerer Text — die Abfrage bricht mit „no such column" ab.
      "WHERE LOWER(TRIM(COALESCE(location, ''))) = ? "
      'AND place_number IS NOT NULL '
      'UNION '
      'SELECT DISTINCT place_number AS nummer FROM stock_item_places '
      "WHERE LOWER(TRIM(COALESCE(place, ''))) = ? "
      'AND place_number IS NOT NULL '
      'ORDER BY nummer',
      [gesucht, gesucht],
    );
    return [for (final r in reihen) (r['nummer'] as num).toInt()];
  }

  // ── Schreiben ──────────────────────────────────────────────────

  /// Einen Ort anlegen. Gibt null zurück, wenn es ging, sonst den Grund.
  Future<String?> create({
    required String name,
    bool stores = true,
    String? flow,
    String? note,
  }) async {
    final sauber = name.trim();
    final problem = await _pruefe(sauber, stores: stores, flow: flow);
    if (problem != null) return problem;

    final db = await _db.database;
    final hoechste = await db.rawQuery(
        'SELECT MAX(sort_order) AS m FROM places');
    final reihe = ((hoechste.first['m'] as num?)?.toInt() ?? -1) + 1;
    await db.insert(
        'places',
        PlaceModel(
          id: const Uuid().v4(),
          name: sauber,
          stores: stores,
          flow: PlaceFlows.normalize(flow),
          note: (note ?? '').trim().isEmpty ? null : note!.trim(),
          sortOrder: reihe,
          createdAt: DateTime.now(),
        ).toMap());
    FeedbackService.log('📍 Ort angelegt: „$sauber"');
    return null;
  }

  /// Die Haken, den Ablauf und die Notiz ändern. Der **Name** geht über
  /// [rename] — er steht an den Eimern und muss dort mitwandern.
  Future<String?> update(
    PlaceModel ort, {
    required bool stores,
    String? flow,
    String? note,
  }) async {
    final abgewaehlt = ort.stores && !stores;
    if (abgewaehlt) {
      final stand = await usage(ort);
      if (!stand.isFree) {
        return 'Hier liegt noch etwas: ${stand.phrase}. Erst wegstellen, '
            'dann den Haken wegnehmen.';
      }
    }
    final problem = await _pruefe(ort.name, stores: stores, flow: flow,
        eigeneId: ort.id);
    if (problem != null) return problem;

    final db = await _db.database;
    await db.update(
      'places',
      ort
          .copyWith(
            stores: stores,
            flow: PlaceFlows.normalize(flow),
            flowLoeschen: PlaceFlows.normalize(flow) == null,
            note: (note ?? '').trim(),
            updatedAt: DateTime.now(),
          )
          .toMap(),
      where: 'id = ?',
      whereArgs: [ort.id],
    );
    return null;
  }

  /// Umbenennen — und überall mitziehen.
  ///
  /// Heißt der neue Name wie ein vorhandener Ort, werden die beiden
  /// **zusammengelegt**: Die Eimer ziehen um, die alte Zeile geht weg, die
  /// Haken des Zielortes bleiben. Das ist die Reparatur für einen
  /// Tippfehler — und der Bildschirm sagt es vorher.
  Future<String?> rename(PlaceModel ort, String neu) async {
    final sauber = neu.trim();
    if (sauber.isEmpty) return 'Ein Ort braucht einen Namen.';
    if (sauber == ort.name) return null;

    final ziel = await byName(sauber);
    final db = await _db.database;

    // Erst die Verweise, dann die Zeile: Bricht das Umschreiben ab, steht
    // der Ort noch unter seinem alten Namen da und nichts ist verwaist.
    await _namen.rename(NameFields.storagePlace, ort.name, sauber);

    if (ziel != null && ziel.id != ort.id) {
      await db.delete('places', where: 'id = ?', whereArgs: [ort.id]);
      // Ein Posten, der an beiden Orten geführt wurde, steht jetzt zweimal
      // am selben: zusammenlegen, sonst stünde derselbe Bestand doppelt in
      // seiner Liste.
      await _lagerorte.fold(sauber);
      FeedbackService.log(
          '📍 Orte zusammengelegt: „${ort.name}" → „${ziel.name}"');
      return null;
    }
    await db.update('places', {'name': sauber},
        where: 'id = ?', whereArgs: [ort.id]);
    FeedbackService.log('📍 Ort umbenannt: „${ort.name}" → „$sauber"');
    return null;
  }

  /// Einen Ort löschen, auf dem nichts mehr steht.
  ///
  /// Die Schilder, die darauf zeigten, gehen mit — ein Schild ohne Ort ist
  /// Papier. Die Verlaufszeilen bleiben: Dass der Eimer im Mai im Keller
  /// stand, bleibt wahr, auch wenn es den Keller nicht mehr gibt.
  Future<String?> remove(PlaceModel ort) async {
    final stand = await usage(ort);
    if (!stand.isFree) {
      return 'Hier liegt noch etwas: ${stand.phrase}. Erst wegstellen, dann '
          'löschen.';
    }
    await _namen.delete(NameFields.storagePlace, ort.name);
    final db = await _db.database;
    await db.delete('places', where: 'id = ?', whereArgs: [ort.id]);
    FeedbackService.log('📍 Ort gelöscht: „${ort.name}"');
    return null;
  }

  /// Die Reihenfolge neu setzen — die Liste, wie sie auf dem Schirm steht.
  Future<void> reorder(List<PlaceModel> orte) async {
    final db = await _db.database;
    final stapel = db.batch();
    for (var i = 0; i < orte.length; i++) {
      stapel.update('places', {'sort_order': i},
          where: 'id = ?', whereArgs: [orte[i].id]);
    }
    await stapel.commit(noResult: true);
  }

  // ── Der Bericht über die Umstellung ────────────────────────────

  /// Was die Umstellung auf Orte gemacht hat — oder null, wenn es nichts
  /// mehr nachzusehen gibt.
  Future<String?> migrationReport() async {
    final db = await _db.database;
    final reihen = await db.query('app_settings',
        where: 'name = ?', whereArgs: [AppTexts.placeMigration], limit: 1);
    if (reihen.isEmpty) return null;
    final text = (reihen.first['value'] as String? ?? '').trim();
    return text.isEmpty ? null : text;
  }

  /// Abgehakt: der Bericht ist gelesen und geht weg.
  Future<void> clearMigrationReport() async {
    final db = await _db.database;
    await db.delete('app_settings',
        where: 'name = ?', whereArgs: [AppTexts.placeMigration]);
  }

  // ── Die Regeln ─────────────────────────────────────────────────

  /// Was einem Ort im Weg steht, oder null.
  Future<String?> _pruefe(String name,
      {required bool stores, String? flow, String? eigeneId}) async {
    if (name.isEmpty) return 'Ein Ort braucht einen Namen.';
    final ablauf = PlaceFlows.normalize(flow);
    if (!stores && ablauf == null) {
      return 'Ein Ort, an dem nichts liegt und nichts getan wird, wäre eine '
          'Zeile, die nirgends erscheint. Setz einen der beiden Haken.';
    }
    if (stores && !PlaceFlows.canStore(ablauf)) {
      return 'Am ${PlaceFlows.label(ablauf)} liegt nichts: Dort wird '
          'gearbeitet, und der Eimer steht woanders. Lege für das Lager '
          'einen eigenen Ort an.';
    }
    final doppelt = await byName(name);
    if (doppelt != null && doppelt.id != eigeneId) {
      return 'Den Ort „${doppelt.name}" gibt es schon.';
    }
    return null;
  }
}
