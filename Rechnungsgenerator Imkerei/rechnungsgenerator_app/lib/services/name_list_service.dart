import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import '../utils/feedback_service.dart';
import '../utils/name_suggestions.dart';
import 'database_service.dart';

/// Eine Spalte, in der die Namen eines Feldes stehen.
class NameColumn {
  final String table;
  final String column;

  /// Wie die Zeilen heißen, die hier hängen: „Völker", „Eimer", „Schilder".
  /// Steht in dem Satz, der sagt, was ein Umbenennen trifft.
  final String what;

  /// Trägt die Zeile den Namen selbst (ein Volk **steht** am Hausstand),
  /// oder zeigt sie nur darauf (ein gedrucktes Schild)? Gelöscht werden
  /// darf ein Name erst, wenn ihn niemand mehr trägt.
  final bool carries;

  /// Ist die Zeile Geschichte? Dann zieht sie beim Umbenennen mit, zählt
  /// aber nicht.
  ///
  /// Die Zeile „am 3.5. in den Keller gebracht" muss mit, wenn der Keller
  /// umbenannt wird – sonst erzählt der Verlauf von einem Ort, den es
  /// nicht gibt. Sie darf aber das Löschen nicht sperren: dort steht heute
  /// nichts mehr.
  ///
  /// Eine Geschichtsspalte **trägt** den Namen ([carries]), weil er in der
  /// Zeile selbst steht. Darum fasst das Löschen sie ohnehin nicht an –
  /// gelöscht werden nur Spalten, die bloß auf den Namen zeigen.
  final bool history;

  /// Einschränkung, z.B. nur die Schilder für Orte.
  final String? where;
  final List<Object?> whereArgs;

  const NameColumn(
    this.table,
    this.column, {
    required this.what,
    this.carries = true,
    this.history = false,
    this.where,
    this.whereArgs = const [],
  });
}

/// Ein Freitextfeld, dessen Inhalt ein Name ist, der sich wiederholt.
///
/// Der Standort eines Volkes, der Imker, von dem der Honig kam, das
/// Präparat in der Behandlung: alles frei zu tippen und alles immer
/// wieder dasselbe. Ein Feld weiß hier, **in welchen Spalten** seine
/// Namen stehen – daraus ist die Auswahlliste gelesen, und darauf wirken
/// Umbenennen und Löschen.
class NameField {
  /// Kennung für Tests und Protokoll.
  final String key;

  /// Überschrift im Auswahl-Dialog, z.B. „Ort".
  final String title;

  /// Beispiel unter dem Eingabefeld, z.B. „z.B. Hausstand".
  final String hint;

  /// Die Spalten, aus denen die Namen kommen.
  final List<NameColumn> columns;

  /// Was ohne eigene Daten angeboten wird – die drei Arten am Volk, die
  /// drei Mappen in der Ablage. Die stehen im Code und sind darum nicht
  /// löschbar.
  final List<String> suggestions;

  const NameField({
    required this.key,
    required this.title,
    required this.hint,
    required this.columns,
    this.suggestions = const [],
  });

  bool isSuggestion(String name) => suggestions
      .any((v) => v.toLowerCase() == name.trim().toLowerCase());

  /// Dasselbe Feld mit weiteren Vorgaben.
  ///
  /// Die eigene Imkerei steht an keinem Eimer, soll beim Imker aber in der
  /// Liste stehen: beim selbst geschleuderten Honig ist sie der Imker.
  /// Leeres und Doppeltes fällt weg – eine leere Zeile ist kein Name.
  NameField withSuggestions(Iterable<String?> namen) {
    final weitere = <String>[];
    for (final name in namen) {
      final sauber = (name ?? '').trim();
      if (sauber.isEmpty) continue;
      if (isSuggestion(sauber)) continue;
      if (weitere.any((v) => v.toLowerCase() == sauber.toLowerCase())) continue;
      weitere.add(sauber);
    }
    if (weitere.isEmpty) return this;
    return NameField(
      key: key,
      title: title,
      hint: hint,
      columns: columns,
      suggestions: [...weitere, ...suggestions],
    );
  }
}

/// Alle Felder mit Auswahl, und wo ihre Namen stehen.
///
/// Nach dem Vorbild von [PersonalizationService.usageSources]: Nur was
/// hier steht, lässt sich zählen – und nur was zählbar ist, darf die
/// Oberfläche zum Umbenennen und Löschen anbieten.
class NameFields {
  NameFields._();

  /// Das gedruckte Schild. Es zeigt auf einen Namen, trägt ihn aber
  /// nicht: ein Ort ohne Schild ist ein Ort, ein Schild ohne Ort ist
  /// Papier. Steht in beiden Ortslisten, denn ein Schild weiß nicht,
  /// worauf es zeigt – und soll beim Löschen trotzdem mitgehen.
  static const NameColumn _schild = NameColumn('scan_codes', 'target',
      what: 'Schilder',
      carries: false,
      where: 'kind = ?',
      whereArgs: [ScanKinds.place]);

  /// Wo ein Volk steht: der Stand.
  ///
  /// Getrennt vom Lagerort, seit der Imker beides nebeneinander pflegt:
  /// In der Auswahl am Volk hat der Keller nichts zu suchen, und am Eimer
  /// nicht der Hausstand.
  ///
  /// Die **Liste** der Stände ist seit Build 82 die Tabelle `apiaries`,
  /// nicht mehr das zusammengelesene Freitextfeld an den Völkern. Dieses
  /// Feld sagt nur noch, wen ein Umbenennen trifft und wer das Löschen
  /// sperrt; darum steht es — wie [storagePlace] — **nicht** in [all]:
  /// Stände werden auf ihrem eigenen Bildschirm gepflegt und nicht unter
  /// „Auswahllisten anpassen".
  static const NameField hiveLocation = NameField(
    key: 'standort',
    title: 'Standort',
    hint: 'z.B. Hausstand, Zuhause',
    columns: [
      NameColumn('hives', 'location', what: 'Völker'),
      // Seit Build 79 hängt der Blühkalender am Stand. Beide Zeilen
      // **tragen** den Namen: Wird der Stand umbenannt, muss die Blütezeit
      // mitziehen, und solange dort etwas steht, darf er nicht weg — sonst
      // zeigt der Kalender Trachten an einem Stand, den es nicht gibt.
      NameColumn('bloom_spans', 'location', what: 'Blütezeiten'),
      NameColumn('bloom_sightings', 'location', what: 'Beobachtungen'),
      _schild,
    ],
  );

  /// Der Aufstellungsort am Stand: Wirtschaftsstand, Reihe 2.
  ///
  /// Er trägt das Kürzel, das im Namen jedes Volkes steht – darum zieht
  /// die Zeile in `place_shorts` beim Umbenennen mit und geht beim
  /// Löschen weg.
  static const NameField hiveSpot = NameField(
    key: 'aufstellungsort',
    title: 'Aufstellungsort',
    hint: 'z.B. Wirtschaftsstand, Reihe 2',
    columns: [
      NameColumn('hives', 'position', what: 'Völker'),
      NameColumn('place_shorts', 'name', what: 'Kürzel', carries: false),
    ],
  );

  /// Wohin der Name eines Ortes durchzieht — „Keller Regal".
  ///
  /// Die **Liste** der Orte ist seit Build 63 die Tabelle `places`, nicht
  /// mehr das zusammengelesene Freitextfeld am Eimer. Dieses Feld sagt nur
  /// noch, wen ein Umbenennen trifft und wer das Löschen sperrt; darum
  /// steht es **nicht** in [all]: Orte werden auf ihrem eigenen
  /// Bildschirm gepflegt und nicht unter „Auswahllisten anpassen".
  ///
  /// Die Platznummer am Eimer steht hier nicht: sie ist eine Zahl in einem
  /// Ort und kein Name, der sich wiederholt.
  static const NameField storagePlace = NameField(
    key: 'lagerort',
    title: 'Ort',
    hint: 'z.B. Keller Regal',
    columns: [
      NameColumn('honey_buckets', 'location', what: 'Eimer'),
      NameColumn('honey_bucket_events', 'location',
          what: 'Verlaufszeilen', history: true),
      // Seit Build 64 liegt auch Material an Orten. Die Zeile in
      // `stock_item_places` **trägt** den Namen: Dort wird der Posten
      // geführt, und solange das so ist, darf der Ort nicht weg.
      NameColumn('stock_item_places', 'place', what: 'Lagerposten'),
      // Die Buchung ist Geschichte wie die Verlaufszeile am Eimer: Sie
      // zieht beim Umbenennen mit, sperrt das Löschen aber nicht — dass im
      // Mai 60 Gläser aus dem Keller gingen, bleibt wahr.
      NameColumn('stock_movements', 'place',
          what: 'Lagerbuchungen', history: true),
      _schild,
    ],
  );

  static const NameField hiveKind = NameField(
    key: 'volk_art',
    title: 'Art des Volkes',
    hint: 'z.B. Wirtschaftsvolk',
    columns: [NameColumn('hives', 'kind', what: 'Völker')],
    suggestions: HiveKinds.suggestions,
  );

  static const NameField queenOrigin = NameField(
    key: 'koenigin_herkunft',
    title: 'Herkunft der Königin',
    hint: 'z.B. Eigenzucht',
    columns: [NameColumn('hives', 'queen_origin', what: 'Völker')],
  );

  static const NameField beekeeper = NameField(
    key: 'imker',
    title: 'Imker',
    hint: 'z.B. Imkerei Sommer',
    columns: [NameColumn('honey_buckets', 'beekeeper', what: 'Eimer')],
  );

  static const NameField varietyName = NameField(
    key: 'sortenname',
    title: 'Sortenname',
    hint: 'z.B. Phacelia',
    columns: [NameColumn('honey_buckets', 'variety_name', what: 'Eimer')],
  );

  static const NameField originName = NameField(
    key: 'herkunftsname',
    title: 'Was ist das für Honig?',
    hint: 'z.B. Methonig',
    columns: [NameColumn('honey_buckets', 'origin_name', what: 'Eimer')],
  );

  static const NameField treatment = NameField(
    key: 'praeparat',
    title: 'Präparat',
    hint: 'z.B. Ameisensäure 60%',
    columns: [NameColumn('hive_actions', 'treatment', what: 'Maßnahmen')],
  );

  static const NameField folder = NameField(
    key: 'mappe',
    title: 'Mappe',
    hint: 'z.B. Druckvorlagen',
    columns: [NameColumn('stored_files', 'folder', what: 'Dateien')],
    suggestions: FileFolders.suggestions,
  );

  static const NameField cashNote = NameField(
    key: 'einnahme_notiz',
    title: 'Was war das?',
    hint: 'z.B. Markt Samstag',
    columns: [NameColumn('cash_entries', 'note', what: 'Einnahmen')],
  );

  /// Wer geliefert hat. Das ist der ganze „Lieferanten-Stamm": bei einer
  /// Handvoll Händlern braucht es keine zweite Tabelle, die gepflegt
  /// werden will.
  static const NameField supplier = NameField(
    key: 'lieferant',
    title: 'Lieferant',
    hint: 'z.B. Glashandel Nord',
    columns: [NameColumn('purchases', 'supplier', what: 'Einkäufe')],
  );

  /// Die Trachtpflanze im Blühkalender — „Raps", „Linde".
  ///
  /// Keine mitgelieferten Vorschläge: Welche Tracht an einem Stand steht,
  /// weiß der Imker und nicht die App. Ein Vorschlag „Raps" an einem Stand
  /// ohne Rapsfeld wäre geraten.
  static const NameField plant = NameField(
    key: 'pflanze',
    title: 'Trachtpflanze',
    hint: 'z.B. Raps, Linde',
    columns: [
      NameColumn('bloom_spans', 'plant', what: 'Blütezeiten'),
      NameColumn('bloom_sightings', 'plant', what: 'Beobachtungen'),
    ],
  );

  static const NameField letterPlace = NameField(
    key: 'brief_ort',
    title: 'Ort im Briefkopf',
    hint: 'z.B. Soltau',
    columns: [NameColumn('letters', 'location', what: 'Briefe')],
  );

  /// Alles, worauf ein gedrucktes Schild zeigen kann: Stände, Lagerorte
  /// und die Plätze darauf.
  ///
  /// Der Scanner fragt nicht „Stand oder Keller?" – ein Schild an „Reihe 2"
  /// ist so gut wie eines am „Keller". Zusammengesetzt aus den vier
  /// Listen, nicht daneben geschrieben; das Schild selbst steht nur
  /// einmal darin.
  static final NameField placeOrSpot = NameField(
    key: 'ort_oder_platz',
    title: 'Ort',
    hint: 'z.B. Hausstand, Keller, Regal 1',
    columns: [
      ...hiveLocation.columns,
      ...hiveSpot.columns,
      ...storagePlace.columns.where((s) => s.table != 'scan_codes'),
    ],
  );

  static const List<NameField> all = [
    hiveSpot,
    hiveKind,
    queenOrigin,
    beekeeper,
    varietyName,
    originName,
    treatment,
    folder,
    cashNote,
    letterPlace,
    supplier,
    plant,
  ];
}

/// Wo ein Name noch steht.
class NameUsage {
  /// Je Art der Zeile die Anzahl: `{'Völker': 4, 'Eimer': 2}`. Leere
  /// Einträge kommen nicht vor.
  final Map<String, int> carried;

  /// Dasselbe für die Zeilen, die nur darauf zeigen – die Schilder.
  final Map<String, int> pointing;

  const NameUsage({required this.carried, required this.pointing});

  static const NameUsage none = NameUsage(carried: {}, pointing: {});

  /// Trägt den Namen niemand mehr? Dann darf er weg.
  bool get isFree => carried.isEmpty;

  int get total =>
      carried.values.fold(0, (a, b) => a + b) +
      pointing.values.fold(0, (a, b) => a + b);

  /// „4 Völkern, 2 Eimern und 1 Schild" – für den Satz im Dialog.
  String get phrase {
    final teile = [
      for (final e in {...carried, ...pointing}.entries)
        '${e.value} ${_beugung(e.key, e.value)}',
    ];
    if (teile.isEmpty) return 'nichts';
    if (teile.length == 1) return teile.single;
    return '${teile.sublist(0, teile.length - 1).join(', ')} und '
        '${teile.last}';
  }

  /// „1 Volk" statt „1 Völker". Nur die Fälle, die vorkommen.
  static String _beugung(String was, int anzahl) {
    if (anzahl != 1) return was;
    return switch (was) {
      'Völker' => 'Volk',
      'Eimer' => 'Eimer',
      'Schilder' => 'Schild',
      'Maßnahmen' => 'Maßnahme',
      'Dateien' => 'Datei',
      'Einnahmen' => 'Einnahme',
      'Briefe' => 'Brief',
      'Einkäufe' => 'Einkauf',
      'Kürzel' => 'Kürzel',
      'Orte' => 'Ort',
      'Verlaufszeilen' => 'Verlaufszeile',
      _ => was,
    };
  }
}

/// Die Namen eines Freitextfeldes: lesen, umbenennen, löschen.
///
/// Keine eigene Tabelle. Die Namen **sind** die Spalten, in denen sie
/// stehen – gelesen wird aus den Daten selbst. Ein Verzeichnis daneben
/// wäre eine zweite
/// Wahrheit: beim Umbenennen müsste man beide treffen, und beim
/// Vergessen stünde in der Liste ein Ort, an dem nichts steht.
class NameListService {
  final DatabaseService _db;

  NameListService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Die bekannten Namen, der häufigste zuerst, die Vorgaben dahinter.
  Future<List<String>> names(NameField feld) async {
    final db = await _db.database;
    final rohe = <String>[];
    for (final spalte in feld.columns) {
      rohe.addAll(await _values(db, spalte));
    }
    final gezaehlt = NameSuggestions.ranked(rohe);
    final klein = {for (final n in gezaehlt) n.toLowerCase()};
    return [
      ...gezaehlt,
      for (final vorgabe in feld.suggestions)
        if (!klein.contains(vorgabe.toLowerCase())) vorgabe,
    ];
  }

  /// Wo dieser Name noch steht.
  Future<NameUsage> usage(NameField feld, String name) async {
    final gesucht = name.trim().toLowerCase();
    if (gesucht.isEmpty) return NameUsage.none;

    final db = await _db.database;
    final traegt = <String, int>{};
    final zeigt = <String, int>{};
    for (final spalte in feld.columns) {
      // Geschichte zählt nicht: Wo heute nichts mehr steht, darf der Name
      // weg, auch wenn der Verlauf ihn nennt.
      if (spalte.history) continue;
      final anzahl = await _count(db, spalte, gesucht);
      if (anzahl == 0) continue;
      final ziel = spalte.carries ? traegt : zeigt;
      ziel[spalte.what] = (ziel[spalte.what] ?? 0) + anzahl;
    }
    return NameUsage(carried: traegt, pointing: zeigt);
  }

  /// Einen Namen überall umschreiben. Gibt zurück, wie viele Zeilen es
  /// betraf.
  ///
  /// Groß- und Kleinschreibung entscheidet nicht: Wer „keller" tippt und
  /// wer „Keller" tippt, meint dasselbe Regal. Heißt der neue Name wie
  /// ein vorhandener, führt das die beiden zusammen – das ist die
  /// Reparatur für einen Tippfehler.
  Future<int> rename(NameField feld, String alt, String neu) async {
    final vorher = alt.trim();
    final nachher = neu.trim();
    if (vorher.isEmpty || nachher.isEmpty) return 0;
    if (vorher == nachher) return 0;

    final db = await _db.database;
    final gesucht = vorher.toLowerCase();
    var zeilen = 0;
    for (final spalte in feld.columns) {
      if (!await DatabaseService.tableExists(db, spalte.table)) continue;
      zeilen += await db.rawUpdate(
        'UPDATE ${spalte.table} SET ${spalte.column} = ? '
        'WHERE ${_bedingung(spalte)}',
        [nachher, gesucht, ...spalte.whereArgs],
      );
    }
    FeedbackService.log(
        '📝 ${feld.key}: „$vorher" → „$nachher" in $zeilen Zeilen');
    return zeilen;
  }

  /// Einen Namen löschen, den niemand mehr trägt.
  ///
  /// Weg können nur die Zeilen, die bloß auf ihn zeigen – ein gedrucktes
  /// Schild. Trägt ihn noch ein Volk oder ein Eimer, bleibt alles stehen
  /// und der Aufruf gibt `false` zurück: Ein Volk verliert seinen
  /// Standort nicht dadurch, dass jemand eine Liste aufräumt.
  Future<bool> delete(NameField feld, String name) async {
    final gesucht = name.trim().toLowerCase();
    if (gesucht.isEmpty) return false;
    if (feld.isSuggestion(name)) return false;

    final stand = await usage(feld, name);
    if (!stand.isFree) return false;

    final db = await _db.database;
    for (final spalte in feld.columns) {
      if (spalte.carries) continue;
      if (!await DatabaseService.tableExists(db, spalte.table)) continue;
      await db.delete(spalte.table,
          where: _bedingung(spalte), whereArgs: [gesucht, ...spalte.whereArgs]);
    }
    FeedbackService.log('🗑️ ${feld.key}: „${name.trim()}" gelöscht');
    return true;
  }

  /// `LOWER(TRIM(spalte)) = ?`, dazu die Einschränkung des Feldes.
  static String _bedingung(NameColumn spalte) {
    final kern = 'LOWER(TRIM(${spalte.column})) = ?';
    return spalte.where == null ? kern : '$kern AND ${spalte.where}';
  }

  /// Alle gesetzten Werte einer Spalte – nicht `DISTINCT`: die Häufigkeit
  /// entscheidet die Reihenfolge, und die geht beim Zusammenfassen
  /// verloren.
  Future<List<String>> _values(Database db, NameColumn spalte) async {
    if (!await DatabaseService.tableExists(db, spalte.table)) return const [];
    final bedingung = [
      '${spalte.column} IS NOT NULL',
      "TRIM(${spalte.column}) <> ''",
      if (spalte.where != null) spalte.where!,
    ].join(' AND ');
    final zeilen = await db.rawQuery(
      'SELECT ${spalte.column} AS wert FROM ${spalte.table} WHERE $bedingung',
      spalte.whereArgs,
    );
    return [
      for (final zeile in zeilen)
        if (zeile['wert'] case final String wert) wert.trim(),
    ];
  }

  Future<int> _count(Database db, NameColumn spalte, String gesucht) async {
    if (!await DatabaseService.tableExists(db, spalte.table)) return 0;
    final zeilen = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM ${spalte.table} '
      'WHERE ${_bedingung(spalte)}',
      [gesucht, ...spalte.whereArgs],
    );
    return (zeilen.first['n'] as int?) ?? 0;
  }
}
