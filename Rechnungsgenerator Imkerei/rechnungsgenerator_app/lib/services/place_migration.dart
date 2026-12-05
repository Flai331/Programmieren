import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/honey_bucket_model.dart' show HoneyEventKinds;
import '../models/place_model.dart';
import '../models/place_name.dart';
import '../models/scan_code_model.dart' show ScanKinds;
import '../utils/feedback_service.dart';
import 'app_settings_keys.dart';
import 'database_service.dart' show DatabaseService;

/// Die Wanderung auf v27: aus Freitexten werden Orte.
///
/// Bis Build 62 stand der Lagerplatz als zwei Freitexte am Eimer — Ort
/// „Keller", Platz „Regal 1" — und der Ablauf am Aufkleber
/// (`scan_codes.role`). Beides wird eingesammelt:
///
/// * Die Zahl am Ende des Platzes wird die **Platznummer**, der Rest geht
///   in den Ortsnamen: aus „Keller" + „Regal 1" wird „Keller Regal" mit
///   der Nummer 1. Steht die Zahl nicht am Ende, wandert der ganze Text in
///   den Namen (siehe [PlaceSplit]) — geraten wird nichts.
/// * Schreibweisen werden zusammengelegt: „Keller", „keller" und „Keller "
///   waren immer derselbe Ort, nur nicht für ein `WHERE location = ?`.
///   Es gewinnt die häufigste Schreibweise, und **alle** Verweise werden
///   darauf umgeschrieben.
/// * Der Ablauf eines Schildes wird der Ablauf seines Ortes.
///
/// Weggeworfen wird nichts: Was sich nicht eindeutig lesen ließ, steht
/// hinterher im Bericht unter [AppTexts.placeMigration] und wartet auf dem
/// Ortsbildschirm darauf, nachgesehen zu werden.
///
/// **Bienenstände bleiben unberührt.** `hives.location`, `hives.position`
/// und `place_shorts` rührt diese Wanderung nicht an — die Stände kommen in
/// einem eigenen Build. Ein Schild, dessen Ziel kein Lagerort ist, behält
/// darum sein Ziel, wie es war.
class PlaceMigration {
  PlaceMigration._();

  static Future<void> run(
    Database db, {
    required String bucketsSql,
    required String scanCodesSql,
  }) async {
    final orte = <String, _Entwurf>{};
    final bericht = <String>[];

    final eimer = await _eimerLesen(db);
    final schilder = await _schilderLesen(db);

    // Erst sammeln, dann schreiben: Welche Schreibweise gilt, weiß man
    // erst, wenn alle gezählt sind.
    for (final e in eimer) {
      if (e.teil.isEmpty) continue;
      _merke(orte, e.teil.name, stores: true);
    }
    for (final s in schilder) {
      if (s.ziel.isEmpty || s.flow == null) continue;
      final da = _finde(orte, s.ziel);
      if (da != null && da.flow != null && da.flow != s.flow) {
        bericht.add('Schild „${s.value}" auf „${s.ziel}" wollte '
            '„${PlaceFlows.label(s.flow)}", der Ort macht '
            '„${PlaceFlows.label(da.flow)}". Nachsehen, welcher stimmt.');
        continue;
      }
      _merke(orte, s.ziel, stores: PlaceFlows.canStore(s.flow), flow: s.flow);
    }

    await _eimerSchreiben(db, eimer, orte, bericht);
    await _verlaufSchreiben(db, orte, bericht);
    await _schilderSchreiben(db, schilder, orte, bericht);
    await _orteSchreiben(db, orte);
    await _spaltenWeg(db,
        bucketsSql: bucketsSql, scanCodesSql: scanCodesSql);
    await _berichtSchreiben(db, orte.length, bericht);
  }

  // ── Lesen ──────────────────────────────────────────────────────

  /// Die Eimer — oder nichts, wenn es nichts zu holen gibt.
  ///
  /// Zweimal abgeriegelt: Die Tabelle kann fehlen (in diesem Projekt sind
  /// Tabellen schon unvollständig angekommen, siehe `repairDesignSettings`),
  /// und die Spalte `position` ist nach einem ersten Lauf weg. Ohne diese
  /// Prüfung bricht ein zweiter Lauf mit `no such column: position` ab und
  /// nimmt die ganze Wanderung mit.
  static Future<List<_Eimer>> _eimerLesen(Database db) async {
    if (!await _hat(db, 'honey_buckets', 'position')) return const [];
    final reihen = await db.query('honey_buckets',
        columns: ['id', 'location', 'position']);
    return [
      for (final r in reihen)
        _Eimer(
          r['id'] as String,
          r['location'] as String?,
          (r['location'] as String? ?? '').trim(),
          (r['position'] as String? ?? '').trim(),
          PlaceSplit.of(r['location'] as String?, r['position'] as String?),
        ),
    ];
  }

  static Future<List<_Schild>> _schilderLesen(Database db) async {
    if (!await _hat(db, 'scan_codes', 'role')) return const [];
    final reihen = await db.query('scan_codes',
        columns: ['value', 'target', 'role'],
        where: 'kind = ?',
        whereArgs: [ScanKinds.place],
        orderBy: 'created_at');
    return [
      for (final r in reihen)
        _Schild(
          r['value'] as String,
          (r['target'] as String? ?? '').trim(),
          PlaceFlows.normalize(r['role'] as String?),
        ),
    ];
  }

  // ── Schreiben ──────────────────────────────────────────────────

  static Future<void> _eimerSchreiben(Database db, List<_Eimer> eimer,
      Map<String, _Entwurf> orte, List<String> bericht) async {
    if (eimer.isEmpty) return;
    // Je alte Kombination eine Zeile im Bericht, nicht je Eimer: Wer
    // zwanzig Eimer im Keller hat, soll nicht zwanzig gleiche Zeilen lesen.
    final gezaehlt = <String, int>{};
    for (final e in eimer) {
      final name = e.teil.isEmpty ? null : _finde(orte, e.teil.name)?.name;
      // Ohne alten Platz und mit buchstabengleichem Ortsnamen gibt es
      // nichts abzuleiten — dann wird die Zeile auch nicht angefasst. Sonst
      // schriebe ein zweiter Lauf eine Nummer mit null über, die er aus dem
      // leeren `position` gar nicht herleiten konnte. Verglichen wird mit
      // dem **rohen** Wert: „Keller " soll auf „Keller" gezogen werden.
      if (e.altPlatz.isEmpty && name == e.rohOrt) continue;
      await db.update(
        'honey_buckets',
        {'location': name, 'place_number': e.teil.number},
        where: 'id = ?',
        whereArgs: [e.id],
      );
      if (name == null) continue;
      final zeile = '„${e.altOrt}"'
          '${e.altPlatz.isEmpty ? '' : ' + „${e.altPlatz}"'} → „$name"'
          '${e.teil.number == null ? ', keine Nummer' : ' · ${e.teil.number}'}';
      gezaehlt[zeile] = (gezaehlt[zeile] ?? 0) + 1;
    }
    for (final e in gezaehlt.entries) {
      bericht.add('${e.key} (${e.value} Eimer)');
    }
  }

  /// Die Verlaufszeilen: Aus „Keller · Regal 1" werden Ort und Nummer.
  ///
  /// Der Text wurde mit [PlaceName.trenner] gebildet, also lässt er sich
  /// daran auch wieder trennen. Ein Ort, der nur im Verlauf vorkommt,
  /// bekommt **keine** Zeile in der Liste: Geschehenes ist kein Lagerort.
  static Future<void> _verlaufSchreiben(
      Database db, Map<String, _Entwurf> orte, List<String> bericht) async {
    if (!await DatabaseService.tableExists(db, 'honey_bucket_events')) return;
    final reihen = await db.query(
      'honey_bucket_events',
      columns: ['id', 'location'],
      where: "kind = ? AND location IS NOT NULL AND TRIM(location) <> ''",
      whereArgs: [HoneyEventKinds.location],
    );
    var geaendert = 0;
    for (final r in reihen) {
      final text = (r['location'] as String? ?? '').trim();
      final stuecke = text.split(PlaceName.trenner);
      final teil = PlaceSplit.of(
          stuecke.first, stuecke.skip(1).join(PlaceName.trenner));
      if (teil.isEmpty) continue;
      final name = _finde(orte, teil.name)?.name ?? teil.name;
      if (name == text && teil.number == null) continue;
      await db.update(
        'honey_bucket_events',
        {'location': name, 'place_number': teil.number},
        where: 'id = ?',
        whereArgs: [r['id']],
      );
      geaendert++;
    }
    if (geaendert > 0) {
      bericht.add('$geaendert ${geaendert == 1 ? 'Verlaufszeile' : 'Verlaufszeilen'} '
          'auf Ort und Nummer getrennt.');
    }
  }

  static Future<void> _schilderSchreiben(Database db, List<_Schild> schilder,
      Map<String, _Entwurf> orte, List<String> bericht) async {
    for (final s in schilder) {
      if (s.ziel.isEmpty) continue;
      final ort = _finde(orte, s.ziel);
      // Kein Ort in der Liste: das Schild zeigt auf einen Bienenstand oder
      // auf etwas, das der Imker noch anlegt. Es bleibt, wie es ist.
      if (ort == null) continue;
      if (ort.name != s.ziel) {
        await db.update('scan_codes', {'target': ort.name},
            where: 'value = ?', whereArgs: [s.value]);
      }
      if (s.flow != null && ort.flow == s.flow) {
        bericht.add('Schild „${s.value}": Der Ablauf '
            '„${PlaceFlows.label(s.flow)}" steht jetzt am Ort „${ort.name}".');
      }
    }
  }

  static Future<void> _orteSchreiben(
      Database db, Map<String, _Entwurf> orte) async {
    final jetzt = DateTime.now().toIso8601String();
    var reihe = 0;
    for (final entwurf in orte.values) {
      await db.insert(
        'places',
        {
          'id': const Uuid().v4(),
          'name': entwurf.name,
          // Ein Ort ohne beides gäbe es nicht: Was weder etwas trägt noch
          // etwas tut, wäre eine Zeile, die nirgends erscheint.
          'stores': (entwurf.stores || entwurf.flow == null) ? 1 : 0,
          'flow': entwurf.flow,
          'sort_order': reihe++,
          'created_at': jetzt,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  // ── Die alten Spalten weg ──────────────────────────────────────

  /// `honey_buckets.position` und `scan_codes.role` fallen weg.
  ///
  /// Nicht mit `DROP COLUMN`: Das kennt erst SQLite 3.35, und auf älteren
  /// Androids liegt eine ältere. Darum der alte Weg — Tabelle umbenennen,
  /// neu anlegen, hinüberkopieren, alte wegwerfen.
  static Future<void> _spaltenWeg(
    Database db, {
    required String bucketsSql,
    required String scanCodesSql,
  }) async {
    await _neuBauen(db, 'honey_buckets', bucketsSql, 'position', const [
      'id', 'code', 'number', 'variety', 'variety_name', 'origin',
      'origin_name', 'beekeeper', 'harvest_date', 'bucket_size_kg',
      'filled_kg', 'water_content', 'state', 'crystallization', 'location',
      'place_number', 'price_total', 'label_photo', 'note', 'created_at',
      'updated_at',
    ]);
    await _neuBauen(db, 'scan_codes', scanCodesSql, 'role', const [
      'id', 'value', 'source', 'kind', 'target', 'target_number',
      'created_at',
    ]);
  }

  static Future<void> _neuBauen(Database db, String tabelle, String ddl,
      String alteSpalte, List<String> ziel) async {
    final info = await db.rawQuery('PRAGMA table_info($tabelle)');
    final vorhanden = {for (final s in info) s['name'] as String};
    if (!vorhanden.contains(alteSpalte)) return;

    // Nur Spalten nehmen, die es auf diesem Gerät wirklich gibt: In diesem
    // Projekt sind Tabellen schon unvollständig angekommen (siehe
    // `repairDesignSettings`), und ein `SELECT` auf eine fehlende Spalte
    // würde die ganze Migration abbrechen.
    final nehmen = ziel.where(vorhanden.contains).join(', ');
    final hilf = '${tabelle}_v26';
    await db.execute('DROP TABLE IF EXISTS $hilf');
    await db.execute('ALTER TABLE $tabelle RENAME TO $hilf');
    await db.execute(ddl);
    await db.execute('INSERT INTO $tabelle ($nehmen) SELECT $nehmen FROM $hilf');
    await db.execute('DROP TABLE $hilf');
    FeedbackService.log('🗄️ $tabelle neu gebaut, $alteSpalte ist weg');
  }

  // ── Der Bericht ────────────────────────────────────────────────

  static Future<void> _berichtSchreiben(
      Database db, int anzahl, List<String> zeilen) async {
    if (anzahl == 0 && zeilen.isEmpty) return;
    if (!await DatabaseService.tableExists(db, 'app_settings')) return;
    final kopf = anzahl == 1
        ? 'Aus den Plätzen am Eimer und an den Schildern ist 1 Ort geworden.'
        : 'Aus den Plätzen am Eimer und an den Schildern sind $anzahl Orte '
            'geworden.';
    await db.insert(
      'app_settings',
      {
        'name': AppTexts.placeMigration,
        'value': [kopf, '', ...zeilen].join('\n'),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.log('🗄️ Orte: $anzahl angelegt, ${zeilen.length} Hinweise');
  }

  // ── Sammeln ────────────────────────────────────────────────────

  static void _merke(Map<String, _Entwurf> orte, String name,
      {bool stores = false, String? flow}) {
    final schluessel = name.trim().toLowerCase();
    if (schluessel.isEmpty) return;
    final da = orte.putIfAbsent(schluessel, _Entwurf.new);
    da.nenne(name.trim());
    if (stores) da.stores = true;
    da.flow ??= flow;
  }

  static _Entwurf? _finde(Map<String, _Entwurf> orte, String name) =>
      orte[name.trim().toLowerCase()];

  /// Gibt es diese Tabelle **und** diese Spalte?
  ///
  /// Eine eigene Abfrage, ob die Tabelle da ist, braucht es nicht:
  /// `PRAGMA table_info` auf eine Tabelle, die es nicht gibt, wirft nicht,
  /// sondern gibt keine Zeile zurück — und damit keine Spalte.
  static Future<bool> _hat(
      Database db, String tabelle, String spalte) async {
    final info = await db.rawQuery('PRAGMA table_info($tabelle)');
    return info.any((s) => s['name'] == spalte);
  }
}

/// Ein Ort im Entstehen: die Schreibweisen, die vorkamen, und was er kann.
class _Entwurf {
  final Map<String, int> _schreibweisen = {};
  bool stores = false;
  String? flow;

  void nenne(String name) =>
      _schreibweisen[name] = (_schreibweisen[name] ?? 0) + 1;

  /// Die häufigste Schreibweise; bei Gleichstand die erste, die vorkam —
  /// `Map` behält die Reihenfolge, in der eingefügt wurde.
  String get name {
    var beste = '';
    var meiste = -1;
    for (final e in _schreibweisen.entries) {
      if (e.value > meiste) {
        beste = e.key;
        meiste = e.value;
      }
    }
    return beste;
  }
}

class _Eimer {
  final String id;

  /// Der Ortstext, wie er in der Spalte steht — mit Leerzeichen und allem.
  final String? rohOrt;

  final String altOrt;
  final String altPlatz;
  final PlaceSplit teil;
  const _Eimer(
      this.id, this.rohOrt, this.altOrt, this.altPlatz, this.teil);
}

class _Schild {
  final String value;
  final String ziel;
  final String? flow;
  const _Schild(this.value, this.ziel, this.flow);
}
