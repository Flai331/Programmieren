import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../utils/db_read_issues.dart';
import '../utils/feedback_service.dart';
import '../utils/file_storage.dart';
import '../utils/invoice_number_generator.dart';
import 'app_settings_keys.dart';
import 'place_migration.dart';

/// Lokale SQLite-Datenbank via sqflite (offline-only, Play-Store-ready).
class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  DatabaseService._internal();
  factory DatabaseService() => _instance;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    FeedbackService.log('🗄️ SQLite-Datenbank bereit');
    return _database!;
  }

  /// Nur für Tests: eine schon offene Datenbank unterschieben.
  ///
  /// Der Dienst ist ein Singleton und öffnet sonst die Datei auf dem Gerät.
  /// Damit laufen die Dienste in Tests gegen eine Datenbank im Speicher –
  /// `null` gibt den Platz wieder frei.
  @visibleForTesting
  set databaseForTests(Database? db) => _database = db;

  // ============ LESEN ============

  /// Eine Liste lesen, ohne dass eine kaputte Zeile alle mitnimmt.
  ///
  /// Vorher stand an jeder Lesestelle `try { … } catch (e) { return []; }`.
  /// Das hatte zwei Folgen, die beide schlimmer sind als ein Fehler:
  ///
  /// 1. **Eine einzige unleserliche Zeile verschluckte die ganze Liste.**
  ///    `fromMap` wirft, wenn einer Zeile ein Pflichtfeld fehlt — dann war
  ///    nicht ein Eimer weg, sondern das ganze Honiglager leer.
  /// 2. **Niemand erfuhr davon.** „Leer" und „nicht gelesen" sehen am Gerät
  ///    gleich aus, und der Vermerk im Protokoll ist erst in einem
  ///    Fehlerbericht zu sehen.
  ///
  /// Jetzt wird jede Zeile einzeln gebaut: Was sich lesen lässt, kommt
  /// durch, und was nicht, wird in [DbReadIssues] vermerkt — mit seiner
  /// Kennung, damit die Zeile zu finden ist. Fällt die Abfrage selbst aus,
  /// kommt wie bisher eine leere Liste zurück, aber nicht mehr still: Der
  /// Start-Bildschirm zeigt dann einen Streifen.
  ///
  /// [operation] ist der Name der rufenden Funktion — er steht im Vermerk
  /// und im Fehlerbericht, und ohne ihn wäre nicht zu sehen, welche Liste
  /// betroffen war.
  Future<List<T>> readList<T>({
    required String operation,
    required String table,
    required Future<List<Map<String, Object?>>> Function(Database db) query,
    required T Function(Map<String, Object?> row) build,
  }) async {
    try {
      final db = await database;
      final reihen = await query(db);
      final fertig = <T>[];
      for (final reihe in reihen) {
        try {
          fertig.add(build(reihe));
        } catch (e) {
          DbReadIssues.note(
            operation: operation,
            table: table,
            message: 'Zeile unleserlich: $e',
            // Ohne Kennung ist die Zeile nicht zu finden; `?` statt eines
            // erfundenen Werts, damit nicht nach einer falschen gesucht wird.
            rowId: '${reihe['id'] ?? '?'}',
          );
          FeedbackService.logError('$operation: Zeile unleserlich: $e',
              context: table);
        }
      }
      return fertig;
    } catch (e) {
      DbReadIssues.note(
          operation: operation, table: table, message: e.toString());
      FeedbackService.logError('$operation: $e', context: table);
      return [];
    }
  }

  /// Einen Lesefehler vermerken, wo [readList] nicht passt — etwa bei einer
  /// Abfrage, die eine Zuordnung oder eine Zahl liefert.
  ///
  /// Steht hier und nicht an jeder Fundstelle, damit der Vermerk und der
  /// Protokolleintrag zusammenbleiben: Die beiden einzeln hinzuschreiben
  /// heißt, dass irgendwann einer von beiden fehlt.
  void noteReadFailure(String operation, String table, Object fehler) {
    DbReadIssues.note(
        operation: operation, table: table, message: fehler.toString());
    FeedbackService.logError('$operation: $fehler', context: table);
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'beebrain.db');

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Schema-Version. Bei Erhöhung immer auch [_onUpgrade] ergänzen, sonst
  /// verlieren bestehende Installationen beim Update ihre Tabellen.
  static const int _dbVersion = 47;

  /// Die Fassung des Schemas, die diese App anlegt und auf die sie hochzieht.
  static int get schemaVersion => _dbVersion;

  /// Nur für Tests: das frische Schema anlegen, wie beim ersten Start.
  @visibleForTesting
  Future<void> createSchemaForTests(Database db) => _onCreate(db, _dbVersion);

  /// Nur für Tests: von einer alten Fassung heraufziehen, wie beim Update.
  @visibleForTesting
  Future<void> upgradeForTests(Database db, int from) =>
      _onUpgrade(db, from, _dbVersion);

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    FeedbackService.log('🗄️ SQLite-Migration $oldVersion → $newVersion');
    if (oldVersion < 2) {
      await _createHiveActionsTable(db);
    }
    if (oldVersion < 3) {
      // Bei einer Neuanlage ab v3 ist die Spalte schon im CREATE enthalten,
      // deshalb nur ergänzen, wenn sie fehlt.
      await addColumnIfMissing(db, 'hive_actions', 'season_task', 'TEXT');
    }
    if (oldVersion < 4) {
      await addColumnIfMissing(db, 'hives', 'position', 'TEXT');
    }
    if (oldVersion < 5) {
      await createStockTables(db);
    }
    if (oldVersion < 6) {
      await migrateHoneyStatesToTicks(db);
    }
    if (oldVersion < 7) {
      await createPersonalizationTables(db);
    }
    if (oldVersion < 8) {
      await repairDesignSettings(db);
      await consolidateCompanies(db);
      await moveInvoiceNumberPattern(db);
    }
    if (oldVersion < 9) {
      await addOrderColumns(db);
    }
    if (oldVersion < 10) {
      await createPurchases(db);
    }
    if (oldVersion < 11) {
      // Wer von hier kommt, bekommt die Tabelle gleich in der Fassung von
      // v17; der Schritt dorthin findet dann nichts umzuschreiben vor.
      await createBookingRules(db);
    }
    if (oldVersion < 12) {
      await createHoneyOrigin(db);
    }
    if (oldVersion < 13) {
      await createOrders(db);
    }
    if (oldVersion < 14) {
      await fixFilledJarUnits(db);
    }
    if (oldVersion < 15) {
      await mergeStirredIntoReady(db);
    }
    if (oldVersion < 16) {
      await createOrderDelivery(db);
    }
    if (oldVersion < 17) {
      await createBookingRulesFromBottling(db);
    }
    if (oldVersion < 18) {
      await createStockMovementHoneyLink(db);
    }
    if (oldVersion < 19) {
      await createScanCodes(db);
    }
    if (oldVersion < 20) {
      await createOrderSaleLink(db);
      await createCashEntries(db);
    }
    if (oldVersion < 21) {
      await createStoredFiles(db);
    }
    if (oldVersion < 22) {
      // Dieselbe Art Schritt wie v4 bei `hives.position`: eine Spalte
      // dazu, die bestehenden Völker behalten alles und haben vorerst
      // keine Art.
      await addColumnIfMissing(db, 'hives', 'kind', 'TEXT');
    }
    if (oldVersion < 23) {
      await createBucketPlaceAndPrice(db);
    }
    if (oldVersion < 24) {
      await createPlaceShorts(db);
      await renumberHivesPerStand(db);
    }
    if (oldVersion < 25) {
      await addScanCodeRole(db);
      await createBucketTimers(db);
    }
    if (oldVersion < 26) {
      await addMovementCustomer(db);
    }
    if (oldVersion < 27) {
      await createPlaces(db);
      await PlaceMigration.run(db,
          bucketsSql: honeyBucketsTableSql, scanCodesSql: scanCodesTableSql);
    }
    if (oldVersion < 28) {
      await createStockPlaces(db);
      await readShelfWithdrawalPlaces(db);
    }
    if (oldVersion < 29) {
      await addLineageColumns(db);
    }
    if (oldVersion < 30) {
      await addCashPendingColumn(db);
    }
    if (oldVersion < 31) {
      await addBucketPurchaseColumn(db);
    }
    if (oldVersion < 32) {
      await addSenderTable(db);
    }
    if (oldVersion < 33) {
      await addReminderTable(db);
    }
    if (oldVersion < 34) {
      await addRepairTable(db);
    }
    if (oldVersion < 35) {
      await addBundleChoreTables(db);
    }
    if (oldVersion < 36) {
      await addBloomTables(db);
    }
    if (oldVersion < 37) {
      await createApiaries(db);
      await fillApiariesFromHives(db);
    }
    if (oldVersion < 38) {
      await addNucleusColumns(db);
    }
    if (oldVersion < 39) {
      await addMoveColumns(db);
    }
    if (oldVersion < 40) {
      await addPackMarkTable(db);
      await addChoreItemTable(db);
    }
    if (oldVersion < 41) {
      await addRepairDueColumn(db);
    }
    if (oldVersion < 42) {
      await addCatalogGroupingColumn(db);
    }
    if (oldVersion < 43) {
      await seedHiveKindsFromHives(db);
    }
    if (oldVersion < 44) {
      await dropAddressTemplates(db);
    }
    if (oldVersion < 45) {
      await addDeviceTestMarkTable(db);
    }
    if (oldVersion < 46) {
      await tidyBarToSix(db);
    }
    if (oldVersion < 47) {
      await addDeviceTestMarkScreen(db);
    }
  }

  /// Die selbst gesetzte Zuordnung einer Prüfzeile.
  ///
  /// Die Tabelle gibt es erst seit Version 45, kann hier also noch fehlen:
  /// Wer von einem älteren Stand kommt, läuft erst durch den Schritt für
  /// 45 und hat sie dann — wer aber aus einer Sicherung zurückliest,
  /// nicht unbedingt.
  @visibleForTesting
  Future<void> addDeviceTestMarkScreen(Database db) async {
    if (!await tableExists(db, 'device_test_marks')) {
      await addDeviceTestMarkTable(db);
      return;
    }
    final spalten = await db.rawQuery(
        "PRAGMA table_info('device_test_marks')");
    if (spalten.any((s) => s['name'] == 'screen')) return;
    await db
        .execute('ALTER TABLE device_test_marks ADD COLUMN screen TEXT');
  }

  /// Die Leiste unten von neun Reitern auf sechs bringen.
  ///
  /// Die Werkseinstellung im Code ([CatalogDefaults]) wird mit
  /// `INSERT OR IGNORE` nachgesät: Wer die App schon hat, behält seine
  /// Zeilen und bekommt von der neuen Ordnung nichts mit. Darum dieser
  /// Schritt.
  ///
  /// Er greift **nur**, solange die Leiste noch genau so dasteht, wie sie
  /// ab Werk war — dieselben neun Namen in derselben Reihenfolge. Wer sie
  /// in „Wo was steht“ selbst angeordnet hat, behält seine Anordnung;
  /// ihm hier hineinzuregieren wäre schlimmer als neun Reiter.
  @visibleForTesting
  static Future<void> tidyBarToSix(Database db) async {
    // Fehlt die Tabelle, ist nichts umzustellen — wie bei den anderen
    // Schritten hinter [tableExists]. Ein Schritt, der am Start der App
    // auf eine fehlende Tabelle läuft, nimmt sie ganz mit.
    if (!await tableExists(db, 'catalog_entries')) return;
    // Gruppen- und Bildschirmkennungen stehen hier ausgeschrieben, nicht
    // als Konstante: Ein Wanderungsschritt beschreibt einen Zustand von
    // damals. Wird eine Kennung später umbenannt, darf er nicht mitwandern
    // — sonst fände er die Zeilen nicht mehr, die er meint.
    const leiste = 'leiste';
    const honigLager = 'honig_lager';
    const papier = 'papier';
    // So stand die Leiste ab Werk bis Build 132. Die Reihenfolge ist Teil
    // der Bedingung: eine andere heißt, dass jemand sie angefasst hat.
    const vorher = <String>[
      'start',
      'voelker',
      'rechnungen',
      'kunden',
      'artikel',
      'vorlagen',
      'briefe',
      'statistik',
      'mehr',
    ];
    final reihen = await db.query(
      'catalog_entries',
      columns: ['entry_key'],
      where: 'catalog = ? AND grouping = ?',
      whereArgs: [Catalogs.screen, leiste],
      orderBy: 'sort_order',
    );
    final steht = [for (final r in reihen) r['entry_key'] as String];
    if (steht.length != vorher.length) return;
    for (var i = 0; i < vorher.length; i++) {
      if (steht[i] != vorher[i]) return;
    }

    Future<void> setze(String schluessel, String gruppe, int platz) async {
      await db.update(
        'catalog_entries',
        {'grouping': gruppe, 'sort_order': platz},
        where: 'catalog = ? AND entry_key = ?',
        whereArgs: [Catalogs.screen, schluessel],
      );
    }

    /// Ans Ende seiner neuen Gruppe, damit eine eigene Sortierung dort
    /// unangetastet bleibt.
    Future<void> ansEnde(String schluessel, String gruppe) async {
      final letzte = await db.rawQuery(
        'SELECT MAX(sort_order) AS m FROM catalog_entries '
        'WHERE catalog = ? AND grouping = ?',
        [Catalogs.screen, gruppe],
      );
      final m = letzte.first['m'];
      await setze(schluessel, gruppe, (m is int ? m : -1) + 1);
    }

    await ansEnde('artikel', honigLager);
    await ansEnde('statistik', honigLager);
    await ansEnde('vorlagen', papier);
    await ansEnde('briefe', papier);

    // Die sechs, die bleiben, in der neuen Reihenfolge. Die alten Plätze
    // sind durch die Bedingung oben bekannt, darum stehen sie fest.
    await setze('honiglager', leiste, 2);
    await setze('rechnungen', leiste, 3);
    await setze('kunden', leiste, 4);
    await setze('mehr', leiste, 5);
  }

  /// Die Tabelle `address_templates` wegräumen.
  ///
  /// Sie wurde seit Build 1 angelegt und nie beschrieben: Es gab nie eine
  /// Oberfläche dazu, das Modell ist in Build 93 weggefallen. Eine Tabelle,
  /// die niemand füllt, steht in jeder Sicherung, in jeder Firmen-
  /// Zusammenlegung und in jedem Schema-Test mit — und erzählt dabei von
  /// einer Funktion, die es nicht gibt.
  @visibleForTesting
  static Future<void> dropAddressTemplates(Database db) async {
    await db.execute('DROP TABLE IF EXISTS address_templates');
  }

  /// Die Volksarten, die schon an Völkern stehen, ins Verzeichnis holen.
  ///
  /// Bis Build 94 war die Art freier Text. Wer „Begattungskästchen"
  /// getippt hat, soll sie jetzt umsortieren und ausblenden können — und
  /// dafür braucht sie eine Zeile. Die vier aus der Werkseinstellung legt
  /// die Aussaat an; hier kommt nur dazu, was darüber hinaus dasteht.
  /// Der Schlüssel ist der getippte Name: In `hives.kind` steht nichts
  /// anderes.
  @visibleForTesting
  static Future<void> seedHiveKindsFromHives(Database db) async {
    if (!await tableExists(db, 'hives')) return;
    final reihen = await db.rawQuery(
        'SELECT DISTINCT kind FROM hives WHERE kind IS NOT NULL '
        "AND TRIM(kind) <> ''");
    var reihe = HiveKinds.defaultAll.length;
    final batch = db.batch();
    for (final zeile in reihen) {
      final art = (zeile['kind'] as String).trim();
      if (HiveKinds.defaultAll.contains(art)) continue;
      batch.insert(
        'catalog_entries',
        CatalogEntry(
          catalog: Catalogs.hiveKind,
          key: art,
          label: art,
          sortOrder: reihe++,
        ).toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Wohin ein Verzeichnis-Eintrag gehört.
  ///
  /// Gebraucht wird das nur von den Bildschirmen: Sie liegen in Gruppen,
  /// und die Gruppe ist nichts, was sich aus dem Eintrag ablesen ließe –
  /// der Imker legt sie fest. Eine eigene Tabelle wäre dieselbe Sache ein
  /// zweites Mal: Reihenfolge, Umbenennen und Ausblenden können die
  /// Verzeichnisse schon.
  @visibleForTesting
  static Future<void> addCatalogGroupingColumn(Database db) =>
      addColumnIfMissing(db, 'catalog_entries', 'grouping', 'TEXT');

  /// Der Termin an einer Schadensmeldung.
  ///
  /// Eine Spalte und keine eigene Tabelle: Ein Schaden hat einen Termin
  /// oder keinen — mehrere Termine für dieselbe kaputte Beute wären kein
  /// Satz, der sich am Stand prüfen ließe.
  @visibleForTesting
  static Future<void> addRepairDueColumn(Database db) =>
      addColumnIfMissing(db, 'repairs', 'due_at', 'TEXT');

  /// Woher ein Volk kam, als es umgesetzt wurde.
  ///
  /// Nur die **Herkunft**: Wohin es ging, steht nicht hier, weil es sich
  /// ablesen lässt — das Ziel eines Umzugs ist die Herkunft des nächsten,
  /// und beim letzten ist es der Stand, an dem das Volk heute steht (siehe
  /// `MoveLog`). Eine Zielspalte wäre dieselbe Angabe ein zweites Mal und
  /// würde beim Ändern des Stands von Hand sofort falsch.
  ///
  /// Umzüge aus Build 84 haben die Spalten nicht: Dort steht die Herkunft
  /// im Notiztext. Sie daraus zurückzulesen hieße einen Satz zu zerlegen,
  /// der für Menschen geschrieben ist — im Wanderbuch stehen diese Zeilen
  /// darum mit dem, was dasteht, und ohne Stand.
  @visibleForTesting
  static Future<void> addMoveColumns(Database db) async {
    await addColumnIfMissing(db, 'hive_actions', 'from_location', 'TEXT');
    await addColumnIfMissing(db, 'hive_actions', 'from_position', 'TEXT');
    await addColumnIfMissing(db, 'hive_actions', 'from_number', 'INTEGER');
  }

  /// Die beiden Spalten, mit denen eine Ablegerbildung vollständig wird.
  ///
  /// Bestehende Ablegermaßnahmen bleiben, wie sie sind: Sie haben keine Art
  /// und zeigen auf kein Volk. Das nachzutragen hieße raten, welcher Ableger
  /// damals aus welcher Maßnahme wurde — die Abstammung steht an den Völkern
  /// (`hives.mother_id`), und die bleibt gültig.
  @visibleForTesting
  static Future<void> addNucleusColumns(Database db) async {
    await addColumnIfMissing(db, 'hive_actions', 'nucleus_kind', 'TEXT');
    await addColumnIfMissing(db, 'hive_actions', 'target_hive_id', 'TEXT');
  }

  /// DDL der Bienenstände. Seit Build 82 ist der Stand eine Zeile und nicht
  /// mehr der Freitext an jedem Volk.
  ///
  /// Der **Name** bleibt der Verweis (`hives.location`,
  /// `bloom_spans.location`, `scan_codes.target`) — eine Kennung an den
  /// Völkern wäre eine zweite Wahrheit über denselben Namen. Darum steht
  /// hier `UNIQUE` auf dem Namen, wie bei den Orten.
  ///
  /// Der Aufstellungsort steht nicht hier: Er ist der Text an den Völkern
  /// (`hives.position`) und trägt sein Kürzel in `place_shorts`.
  @visibleForTesting
  static const String apiariesTableSql = '''
      CREATE TABLE IF NOT EXISTS apiaries (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        address TEXT,
        latitude REAL,
        longitude REAL,
        landowner TEXT,
        landowner_note TEXT,
        note TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''';

  @visibleForTesting
  static Future<void> createApiaries(Database db) async {
    await db.execute(apiariesTableSql);
  }

  /// Schritt auf v37: aus den Ständen an den Völkern werden Zeilen.
  ///
  /// Gelesen wird aus allen Spalten, die den Standnamen tragen — Völker und
  /// Blühkalender. Geschrieben wird **nichts an den Völkern**: Der Name
  /// bleibt dort stehen und ist weiter der Verweis. Darum gibt es hier auch
  /// keinen Bericht wie bei den Orten: Es wird nichts umgeschrieben, nur
  /// aufgeschrieben, was schon da war.
  ///
  /// Welche Schreibweise gewinnt, entscheidet die Häufigkeit: Steht
  /// „Hausstand" an acht Völkern und „hausstand" an einem, heißt der Stand
  /// „Hausstand". Bei Gleichstand die zuerst gelesene — geraten wird nicht,
  /// und umbenennen kann der Imker auf seinem Bildschirm.
  @visibleForTesting
  static Future<void> fillApiariesFromHives(Database db) async {
    final gezaehlt = <String, Map<String, int>>{};

    Future<void> lesen(String tabelle, String spalte) async {
      final vorhanden = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
          [tabelle]);
      if (vorhanden.isEmpty) return;
      final reihen = await db.query(tabelle, columns: [spalte]);
      for (final reihe in reihen) {
        final roh = (reihe[spalte] as String? ?? '').trim();
        if (roh.isEmpty) continue;
        final schluessel = roh.toLowerCase();
        final formen = gezaehlt.putIfAbsent(schluessel, () => <String, int>{});
        formen[roh] = (formen[roh] ?? 0) + 1;
      }
    }

    await lesen('hives', 'location');
    await lesen('bloom_spans', 'location');
    await lesen('bloom_sightings', 'location');

    if (gezaehlt.isEmpty) return;

    // Schon angelegte Stände nicht doppeln: Ein zweiter Lauf derselben
    // Wanderung darf nichts kaputtmachen.
    final da = <String>{};
    for (final reihe in await db.query('apiaries', columns: ['name'])) {
      da.add((reihe['name'] as String? ?? '').trim().toLowerCase());
    }

    // Hinter die schon vorhandenen einsortieren, nicht über sie: Läuft die
    // Wanderung ein zweites Mal, soll die bestehende Reihenfolge stehen
    // bleiben.
    final hoechste =
        await db.rawQuery('SELECT MAX(sort_order) AS m FROM apiaries');
    final jetzt = DateTime.now();
    var reihe = ((hoechste.first['m'] as num?)?.toInt() ?? -1) + 1;
    var angelegt = 0;
    for (final eintrag in gezaehlt.entries) {
      if (da.contains(eintrag.key)) continue;
      var beste = '';
      var meiste = -1;
      for (final form in eintrag.value.entries) {
        if (form.value > meiste) {
          beste = form.key;
          meiste = form.value;
        }
      }
      if (beste.isEmpty) continue;
      await db.insert('apiaries', {
        'id': const Uuid().v4(),
        'name': beste,
        'sort_order': reihe++,
        'created_at': jetzt.toIso8601String(),
      });
      angelegt++;
    }
    if (angelegt > 0) {
      FeedbackService.log('🐝 $angelegt Bienenstände aus den Völkern gemacht');
    }
  }

  /// Der Blühkalender: eingetragene Zeiträume und einzelne Beobachtungen.
  ///
  /// Zwei Tabellen und nicht eine: Der Zeitraum gilt jedes Jahr und hat
  /// deshalb kein Jahr, die Beobachtung ist ein Ereignis an einem Tag.
  /// Stünde beides in einer Zeile, müsste bei jeder Beobachtung der
  /// Zeitraum mitgeschrieben werden — und dann wäre nicht mehr zu sehen,
  /// was er selbst eingetragen und was er draußen gesehen hat.
  ///
  /// Fremdschlüssel sind in dieser Datenbank aus: Wird eine Pflanze
  /// gelöscht, müssen ihre Beobachtungen von Hand mitgehen, siehe
  /// `deleteBloomPlant`.
  @visibleForTesting
  Future<void> addBloomTables(Database db) async {
    await db.execute(bloomSpansTableSql);
    await db.execute(bloomSightingsTableSql);
  }

  /// DDL der eingetragenen Blütezeiten. `from_day`/`to_day` stehen als
  /// `"4-28"` darin — Monat und Tag, kein Jahr (siehe `YearDay`).
  @visibleForTesting
  static const String bloomSpansTableSql = '''
      CREATE TABLE IF NOT EXISTS bloom_spans (
        id TEXT PRIMARY KEY,
        plant TEXT,
        location TEXT,
        from_day TEXT,
        to_day TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  /// DDL der Beobachtungen. `seen_on` ist ein volles Datum **mit** Jahr:
  /// Erst aus mehreren Jahren wird ein Zeitraum.
  @visibleForTesting
  static const String bloomSightingsTableSql = '''
      CREATE TABLE IF NOT EXISTS bloom_sightings (
        id TEXT PRIMARY KEY,
        plant TEXT,
        location TEXT,
        kind TEXT,
        seen_on TEXT,
        note TEXT,
        created_at TEXT
      )
    ''';

  /// Die eigenen Schritte an den Gängen und ihre Haken je Saison.
  ///
  /// Zwei Tabellen und nicht eine: Der Schritt bleibt über die Jahre, der
  /// Haken gilt nur für einen Durchgang. Stünde beides in einer Zeile, wäre
  /// „dieses Jahr gemacht" dasselbe wie „es gibt diesen Schritt" — und beim
  /// Abhaken im nächsten Frühjahr müsste der Schritt neu getippt werden.
  ///
  /// Fremdschlüssel sind in dieser Datenbank aus: Beim Löschen eines
  /// Schritts müssen seine Haken von Hand mitgehen, siehe
  /// `deleteBundleChore`.
  @visibleForTesting
  Future<void> addBundleChoreTables(Database db) async {
    await db.execute(bundleChoresTableSql);
    await db.execute(bundleChoreMarksTableSql);
  }

  /// DDL der eigenen Schritte. Als Konstante, damit Neuanlage, Migration und
  /// Test dasselbe Schema bekommen.
  @visibleForTesting
  static const String bundleChoresTableSql = '''
      CREATE TABLE IF NOT EXISTS bundle_chores (
        id TEXT PRIMARY KEY,
        bundle_id TEXT,
        title TEXT,
        hint TEXT,
        position INTEGER,
        created_at TEXT
      )
    ''';

  /// DDL der Haken. `chore_id` und `season_year` zusammen eindeutig: Zweimal
  /// abhaken in derselben Saison ist kein zweiter Haken.
  @visibleForTesting
  static const String bundleChoreMarksTableSql = '''
      CREATE TABLE IF NOT EXISTS bundle_chore_marks (
        id TEXT PRIMARY KEY,
        chore_id TEXT,
        season_year INTEGER,
        done_at TEXT,
        UNIQUE (chore_id, season_year)
      )
    ''';

  @visibleForTesting
  Future<void> addDeviceTestMarkTable(Database db) =>
      db.execute(deviceTestMarksTableSql);

  /// DDL der Haken am Gerätetest.
  ///
  /// Die Prüfnummer aus `docs/BeeBrain-Gerätetest.md` ist der
  /// Schlüssel — sie steht im Ausdruck und auf dem Bildschirm, und
  /// bleibt über Builds hinweg dieselbe. Zu jeder Zeile höchstens ein
  /// Haken: Zweimal abhaken ist kein zweiter Haken.
  ///
  /// `photos` ist eine JSON-Liste von Dateinamen aus [PhotoStorage] —
  /// dieselbe Form wie `photo_paths` bei den Maßnahmen.
  ///
  /// **Die Tabelle wird in beiden Apps angelegt, der Bildschirm dazu
  /// steht nur in der Test-App.** Ein Schema, das sich zwischen den
  /// beiden unterscheidet, bräche die Sicherung, sobald man eine Datei
  /// von der einen in die andere spielt.
  @visibleForTesting
  static const String deviceTestMarksTableSql = '''
      CREATE TABLE IF NOT EXISTS device_test_marks (
        line TEXT PRIMARY KEY,
        checked INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        photos TEXT,
        changed_at TEXT,
        screen TEXT
      )
    ''';

  @visibleForTesting
  Future<void> addPackMarkTable(Database db) => db.execute(packMarksTableSql);

  /// DDL der Packlisten-Haken. Gang bzw. Arbeit, Posten und Saison zusammen
  /// eindeutig: Zweimal abhaken ist kein zweiter Haken.
  @visibleForTesting
  static const String packMarksTableSql = '''
      CREATE TABLE IF NOT EXISTS pack_marks (
        id TEXT PRIMARY KEY,
        scope_id TEXT,
        item_key TEXT,
        season_year INTEGER,
        done_at TEXT,
        UNIQUE (scope_id, item_key, season_year)
      )
    ''';

  @visibleForTesting
  Future<void> addChoreItemTable(Database db) =>
      db.execute(choreItemsTableSql);

  /// DDL des Materials an den eigenen Schritten. `quantity` darf null sein —
  /// das ist Werkzeug, das einmal mitkommt.
  @visibleForTesting
  static const String choreItemsTableSql = '''
      CREATE TABLE IF NOT EXISTS bundle_chore_items (
        id TEXT PRIMARY KEY,
        chore_id TEXT,
        name TEXT,
        quantity REAL,
        unit TEXT,
        position INTEGER
      )
    ''';

  /// Das Material, das da ist, aber nicht benutzt werden kann.
  ///
  /// Eine eigene Tabelle und keine Spalte am Posten: Ein Posten kann
  /// mehrere Schäden gleichzeitig haben, jeder mit eigener Menge, eigenem
  /// Ort und eigenem Datum. Was einsatzbereit ist, wird daraus abgeleitet
  /// und nicht gespeichert – siehe `RepairTally`.
  @visibleForTesting
  Future<void> addRepairTable(Database db) async {
    await db.execute(repairsTableSql);
  }

  /// DDL der Reparaturtabelle. Als Konstante, damit Neuanlage, Migration
  /// und Test dasselbe Schema bekommen.
  @visibleForTesting
  static const String repairsTableSql = '''
      CREATE TABLE IF NOT EXISTS repairs (
        id TEXT PRIMARY KEY,
        item_id TEXT,
        quantity REAL,
        place TEXT,
        problem TEXT,
        reported_at TEXT,
        due_at TEXT,
        fixed_at TEXT,
        note TEXT,
        created_at TEXT
      )
    ''';

  /// Die verschickten Zahlungserinnerungen und Mahnungen.
  ///
  /// Eine eigene Tabelle und keine Spalte an der Rechnung: Eine Rechnung
  /// kann mehrere Stufen durchlaufen, und wann welche verschickt wurde, ist
  /// die Frage, die später zählt – „zuletzt gemahnt" allein sagt nicht, ob
  /// die Erinnerung oder schon die zweite Mahnung draußen war.
  ///
  /// Welche Stufe als nächste ansteht, wird daraus abgeleitet und nicht
  /// gespeichert.
  @visibleForTesting
  Future<void> addReminderTable(Database db) async {
    await db.execute(remindersTableSql);
  }

  /// DDL der Mahnungstabelle. Als Konstante, damit Neuanlage, Migration und
  /// Test dasselbe Schema bekommen.
  @visibleForTesting
  static const String remindersTableSql = '''
      CREATE TABLE IF NOT EXISTS payment_reminders (
        id TEXT PRIMARY KEY,
        invoice_id TEXT,
        stage INTEGER,
        sent_at TEXT,
        route TEXT,
        note TEXT,
        created_at TEXT
      )
    ''';

  /// Die Absenderliste und die Spuren dorthin.
  ///
  /// Bestehende Belege bekommen keinen Absender: sie kamen von der
  /// Betriebsanschrift, und das bleibt richtig – `sender_id` ist dort `null`
  /// und heißt genau das.
  @visibleForTesting
  Future<void> addSenderTable(Database db) async {
    await db.execute(sendersTableSql);
    await addColumnIfMissing(db, 'invoices', 'sender_id', 'TEXT');
    await addColumnIfMissing(db, 'letters', 'sender_id', 'TEXT');
    await addColumnIfMissing(
        db, 'invoices', 'cash_paid', 'INTEGER DEFAULT 0');
  }

  /// DDL der Absendertabelle. Als Konstante, damit Neuanlage, Migration und
  /// Test dasselbe Schema bekommen.
  @visibleForTesting
  static const String sendersTableSql = '''
      CREATE TABLE IF NOT EXISTS senders (
        id TEXT PRIMARY KEY,
        name TEXT,
        street TEXT,
        zipcode TEXT,
        city TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  /// Die Spur vom Eimer zur Lieferung.
  ///
  /// Eine Spalte, kein Umbau: Eimer, die vor diesem Schritt angelegt
  /// wurden, haben keinen Beleg in der App, und welche Lieferung dazu
  /// gehörte, weiß sie nicht – geraten wird nicht.
  @visibleForTesting
  Future<void> addBucketPurchaseColumn(Database db) async {
    await addColumnIfMissing(db, 'honey_buckets', 'purchase_id', 'TEXT');
  }

  /// Das Warten auf Bargeld.
  ///
  /// Eine Spalte, kein Umbau: Bestehende Merkzettel warten auf nichts, und
  /// das ist richtig – ob bei einem alten Vorgang noch Geld aussteht, weiß
  /// die App nicht.
  @visibleForTesting
  Future<void> addCashPendingColumn(Database db) async {
    await addColumnIfMissing(db, 'orders', 'cash_pending_at', 'TEXT');
  }

  /// Abstammung und Königinnen-Schritt.
  ///
  /// Drei Spalten, kein Umbau: Ein Ableger ist schon heute ein Volk wie
  /// jedes andere, es fehlte nur die Angabe, woher er kam. Alte Völker
  /// bleiben darum ohne Muttervolk stehen – das ist richtig so, denn woher
  /// sie kamen, weiß die App nicht und soll es nicht raten.
  @visibleForTesting
  Future<void> addLineageColumns(Database db) async {
    await addColumnIfMissing(db, 'hives', 'mother_id', 'TEXT');
    await addColumnIfMissing(db, 'hive_actions', 'queen_step', 'TEXT');
    await addColumnIfMissing(db, 'hive_actions', 'frames_taken', 'INTEGER');
  }

  /// DDL der Orte, an denen ein Lagerposten geführt wird.
  ///
  /// Der **Bestand** steht hier nicht: er ist die Summe der Buchungen an
  /// diesem Ort (`stock_movements.place`), wie der Gesamtbestand die Summe
  /// aller Buchungen ist. Hier steht nur, was sich nicht ableiten lässt —
  /// dass der Posten dort geführt wird, der Mindestbestand für diesen Ort
  /// und das Fach darin.
  ///
  /// Kein Fremdschlüssel auf `places`: Der Ortsname ist der Verweis, wie am
  /// Eimer. Und keiner auf `stock_items` mit `CASCADE` — `PRAGMA
  /// foreign_keys` ist in sqflite aus, geräumt wird in [deleteStockItem].
  ///
  /// **Kein `UNIQUE (item_id, place)`**, obwohl ein Posten je Ort nur
  /// einmal geführt wird: Werden zwei Orte zusammengelegt, schreibt
  /// [NameListService.rename] beide Zeilen auf denselben Namen um, und die
  /// Bedingung würde das Umbenennen mitten in der Arbeit abbrechen lassen.
  /// Die Regel steht darum im Dienst — siehe `StockPlaceService.save` und
  /// `StockPlaceService.fold`.
  @visibleForTesting
  static const String stockItemPlacesTableSql = '''
      CREATE TABLE IF NOT EXISTS stock_item_places (
        id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL,
        place TEXT NOT NULL,
        place_number INTEGER,
        min_quantity REAL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''';

  @visibleForTesting
  static const String stockItemPlacesIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_stock_item_places_item '
      'ON stock_item_places (item_id)';

  /// Die Spalten aus [createStockPlaces] — an einer Stelle, damit der Test
  /// sie nicht abschreiben muss.
  @visibleForTesting
  static const Map<String, String> stockPlaceMovementColumns = {
    'place': 'TEXT',
    'transfer_id': 'TEXT',
  };

  /// Schritt auf v28: Material bekommt einen Ort.
  ///
  /// `place` an der Buchung ist die eigentliche Neuerung — daraus ergibt
  /// sich der Bestand je Ort. `transfer_id` hält die zwei Hälften einer
  /// Umlagerung zusammen, damit nicht eine davon einzeln gelöscht werden
  /// kann und sich dabei stillschweigend der Gesamtbestand ändert.
  @visibleForTesting
  static Future<void> createStockPlaces(Database db) async {
    await db.execute(stockItemPlacesTableSql);
    await db.execute(stockItemPlacesIndexSql);
    // Auf einer Datenbank ohne Lagertabelle gibt es keine Spalte anzuhängen.
    if (!await tableExists(db, 'stock_movements')) return;
    for (final spalte in stockPlaceMovementColumns.entries) {
      await addColumnIfMissing(db, 'stock_movements', spalte.key, spalte.value);
    }
  }

  /// Der Anfang der Notiz, die [StockService.bookShelfWithdrawal] bis
  /// Build 63 geschrieben hat: „Entnahme am Regal Keller Regal".
  ///
  /// Der einzige Ort, an dem je festgehalten wurde, **wo** Material
  /// herausging. Ab Build 64 steht er in der Spalte, und die Notiz nennt
  /// ihn nicht mehr.
  @visibleForTesting
  static const String shelfWithdrawalNotePrefix = 'Entnahme am Regal ';

  /// Schritt auf v28: den Ort aus den alten Entnahme-Notizen übernehmen.
  ///
  /// Geraten wird dabei nichts. Übernommen wird nur, was die App selbst in
  /// einem festen Muster hingeschrieben hat, und nur, wenn dahinter ein
  /// Ort steht, den es in `places` wirklich gibt. Alles andere bleibt
  /// „ohne Ort" — das ist sichtbar und reparierbar, eine erfundene
  /// Zuordnung wäre beides nicht.
  ///
  /// Wo eine Buchung einen Ort bekommt, wird der Posten dort auch
  /// **geführt**: sonst stünde ein Bestand an einem Ort, den die Liste des
  /// Postens nicht kennt.
  @visibleForTesting
  static Future<void> readShelfWithdrawalPlaces(Database db) async {
    if (!await tableExists(db, 'stock_movements')) return;
    if (!await tableExists(db, 'places')) return;

    final orte = await db.query('places', columns: ['name']);
    if (orte.isEmpty) return;
    // Nach Kleinschreibung nachschlagen, geschrieben wird die Schreibweise
    // des Ortes: „keller regal" am Eimer und „Keller Regal" in der Liste
    // sind derselbe Ort.
    final bekannt = <String, String>{
      for (final r in orte)
        ((r['name'] as String?) ?? '').trim().toLowerCase():
            ((r['name'] as String?) ?? '').trim(),
    };

    final zeilen = await db.query('stock_movements',
        columns: ['id', 'item_id', 'note', 'date'],
        where: "note LIKE ? AND (place IS NULL OR TRIM(place) = '')",
        whereArgs: ['$shelfWithdrawalNotePrefix%']);

    var gesetzt = 0;
    final paare = <(String postenId, String ort)>[];
    for (final zeile in zeilen) {
      final notiz = (zeile['note'] as String?) ?? '';
      final name = notiz.substring(shelfWithdrawalNotePrefix.length).trim();
      final ort = bekannt[name.toLowerCase()];
      if (ort == null) continue;
      await db.update(
        'stock_movements',
        {'place': ort, 'note': shelfWithdrawalNotePrefix.trim()},
        where: 'id = ?',
        whereArgs: [zeile['id']],
      );
      gesetzt++;
      final paar = (zeile['item_id'] as String, ort);
      if (!paare.contains(paar)) paare.add(paar);
    }

    for (final (postenId, ort) in paare) {
      final da = await db.query('stock_item_places',
          where: 'item_id = ? AND LOWER(TRIM(place)) = ?',
          whereArgs: [postenId, ort.toLowerCase()],
          limit: 1);
      if (da.isNotEmpty) continue;
      final hoechste = await db.rawQuery(
          'SELECT MAX(sort_order) AS m FROM stock_item_places '
          'WHERE item_id = ?',
          [postenId]);
      await db.insert(
          'stock_item_places',
          StockItemPlaceModel(
            id: const Uuid().v4(),
            itemId: postenId,
            place: ort,
            sortOrder: ((hoechste.first['m'] as num?)?.toInt() ?? -1) + 1,
            createdAt: DateTime.now(),
          ).toMap());
    }

    if (gesetzt == 0) return;
    FeedbackService.log('🗄️ $gesetzt Entnahmen haben ihren Ort bekommen '
        '(${paare.length} Posten-Orte angelegt)');
  }

  /// DDL der Orte.
  ///
  /// `name` ist eindeutig und ist der Verweis: Am Eimer steht dieser Text
  /// in `location`, am Schild in `scan_codes.target`. Eine Kennung als
  /// Verweis wäre sauberer, aber auch eine zweite Wahrheit — die Orte
  /// stehen seit v23 als Namen an den Eimern, und was dort steht, bleibt
  /// lesbar, wenn diese Tabelle einmal fehlt.
  @visibleForTesting
  static const String placesTableSql = '''
      CREATE TABLE IF NOT EXISTS places (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        stores INTEGER NOT NULL DEFAULT 1,
        flow TEXT,
        note TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''';

  /// Schritt auf v27: die Tabelle der Orte und die Spalten, die sie
  /// braucht.
  ///
  /// Nur das Gerüst — die Wanderung der vorhandenen Plätze steht in
  /// [PlaceMigration]. Getrennt, weil eine Neuanlage nichts zu wandern
  /// hat: Beim ersten Start ist die Tabelle leer, und ein Bericht über
  /// null umgestellte Eimer wäre ein Hinweis über nichts.
  @visibleForTesting
  static Future<void> createPlaces(Database db) async {
    await db.execute(placesTableSql);
    // Die Platznummer am Eimer und in der Verlaufszeile; der alte Freitext
    // `honey_buckets.position` fällt in [PlaceMigration] weg.
    await addColumnIfMissing(db, 'honey_buckets', 'place_number', 'INTEGER');
    await addColumnIfMissing(
        db, 'honey_bucket_events', 'place_number', 'INTEGER');
    // Ein Schild darf auf ein bestimmtes Fach zeigen: „Keller Regal · 3"
    // lässt sich bekleben, auch wenn gerade nichts darin steht.
    await addColumnIfMissing(db, 'scan_codes', 'target_number', 'INTEGER');
  }

  /// Schritt auf v26: an wen ein Abgang ging.
  ///
  /// Eine Spalte, kein `UPDATE`: Was vorher gebucht wurde, hatte diese
  /// Angabe nie, und einen Kunden aus der Notiz zu raten hieße, aus „für
  /// Meier" einen Eintrag zu machen, den niemand so eingetragen hat.
  @visibleForTesting
  static Future<void> addMovementCustomer(Database db) async {
    await addColumnIfMissing(db, 'stock_movements', 'customer_id', 'TEXT');
  }

  /// Schritt auf v25: die Rolle am gelernten Code.
  ///
  /// Eine Spalte, kein `UPDATE`: die Codes, die es gibt, sind gewöhnliche
  /// Ort-, Volk- und Eimer-Codes, und genau das heißt leer (siehe
  /// [ScanRoles.normalize]).
  @visibleForTesting
  static Future<void> addScanCodeRole(Database db) async {
    await addColumnIfMissing(db, 'scan_codes', 'role', 'TEXT');
  }

  /// DDL der Uhren an den Eimern.
  ///
  /// Eine Zeile ist eine Maßnahme mit Zeit („nach 6 h drehen", `repeats` 1)
  /// oder ein Intervall („alle 30 min, 7 ×"). Die Fälligkeiten stehen
  /// **nicht** hier: sie ergeben sich aus Start, Abstand und Anzahl, siehe
  /// [BucketTimerModel.dueAtOf].
  ///
  /// Der Fremdschlüssel schreibt die Beziehung auf, räumt aber nichts weg:
  /// `PRAGMA foreign_keys` ist in sqflite von Haus aus aus, und dieses
  /// Projekt schaltet es nirgends ein. Geräumt wird darum von Hand, in
  /// [deleteHoneyBucket] – dort, wo auch der Verlauf gelöscht wird.
  @visibleForTesting
  static const String bucketTimersTableSql = '''
      CREATE TABLE IF NOT EXISTS bucket_timers (
        id TEXT PRIMARY KEY,
        bucket_id TEXT NOT NULL,
        label TEXT NOT NULL,
        started_at TEXT NOT NULL,
        interval_minutes INTEGER NOT NULL,
        repeats INTEGER NOT NULL,
        done_at TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (bucket_id) REFERENCES honey_buckets (id) ON DELETE CASCADE
      )
    ''';

  @visibleForTesting
  static Future<void> createBucketTimers(Database db) async {
    await db.execute(bucketTimersTableSql);
  }

  /// DDL der Kürzel. Eine Zeile je Aufstellungsort, nicht je Volk: „WS"
  /// gehört dem Wirtschaftsstand, und alle Völker darauf tragen es.
  ///
  /// Der Name ist der Schlüssel – es gibt keine Tabelle der
  /// Aufstellungsorte, die eine Nummer vergeben könnte, und es soll auch
  /// keine geben: ein Aufstellungsort ist der Text, der an den Völkern
  /// steht. Umbenennen und Löschen ziehen über [NameFields.hiveSpot] mit.
  @visibleForTesting
  static const String placeShortsTableSql = '''
      CREATE TABLE IF NOT EXISTS place_shorts (
        name TEXT PRIMARY KEY,
        short TEXT NOT NULL
      )
    ''';

  @visibleForTesting
  static Future<void> createPlaceShorts(Database db) async {
    await db.execute(placeShortsTableSql);
  }

  /// Schritt auf v24: die Nummern zählen je Stand.
  ///
  /// Bisher lief eine Nummer über alle Völker. Jetzt beginnt jeder Stand –
  /// Standort **und** Aufstellungsort zusammen – wieder bei 1, denn
  /// „Wirtschaftsstand" kann es an zwei Ständen geben. Die Reihenfolge
  /// innerhalb eines Standes bleibt die bisherige, damit das Volk, das
  /// gestern die 2 war, nicht plötzlich hinter der 3 steht.
  ///
  /// Gedruckte Etiketten mit der alten Nummer stimmen danach nicht mehr.
  /// Chips und QR-Schilder schon: die hängen an `qr_id`, nicht an der
  /// Nummer.
  @visibleForTesting
  static Future<void> renumberHivesPerStand(Database db) async {
    // Auf einer Datenbank ohne Völker-Tabelle gibt es nichts zu zählen –
    // ein Fehler hier stünde mitten im Start der App.
    final vorhanden = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        ['hives']);
    if (vorhanden.isEmpty) return;
    final reihen = await db.query('hives',
        columns: ['id', 'number', 'location', 'position'],
        orderBy: 'number IS NULL, number, created_at');
    final zaehler = <String, int>{};
    for (final reihe in reihen) {
      final ort = (reihe['location'] as String? ?? '').trim().toLowerCase();
      final platz = (reihe['position'] as String? ?? '').trim().toLowerCase();
      final stand = '$ort|$platz';
      final nummer = (zaehler[stand] ?? 0) + 1;
      zaehler[stand] = nummer;
      if (reihe['number'] == nummer) continue;
      await db.update('hives', {'number': nummer},
          where: 'id = ?', whereArgs: [reihe['id']]);
    }
    FeedbackService.log(
        '🗄️ Völker je Stand neu nummeriert (${zaehler.length} Stände)');
  }

  /// Schritt auf v23: der Platz am Ort und der Kaufpreis am Eimer.
  ///
  /// `position` neben `location`, genau wie am Volk: Der Lagerplatz ist
  /// „Keller" **und** „Regal 1", und beide kommen aus derselben Auswahl.
  /// Bestehende Eimer behalten ihren Ort und haben keinen Platz – geraten
  /// wird nicht, aus „Keller Regal B3" wird hier kein Paar gemacht.
  ///
  /// `price_total` ist der Preis der Lieferung, wie er auf dem Zettel des
  /// Kollegen steht. Der Preis je Kilo steht nicht daneben: er ist
  /// abgeleitet, siehe [HoneyBucketModel.pricePerKg].
  @visibleForTesting
  static Future<void> createBucketPlaceAndPrice(Database db) async {
    await addColumnIfMissing(db, 'honey_buckets', 'position', 'TEXT');
    await addColumnIfMissing(db, 'honey_buckets', 'price_total', 'REAL');
  }

  /// Gibt es die Tabelle schon?
  ///
  /// Geprüft wird, statt den Fehler abzufangen: ein `catch` um eine Abfrage
  /// verschluckt auch den Fehler, den man sehen will.
  static Future<bool> tableExists(Database db, String name) async {
    final treffer = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      [name],
    );
    return treffer.isNotEmpty;
  }

  /// Schritt auf v15: „fertig gerührt" und „abfüllfertig" sind ein Haken.
  ///
  /// Es waren zwei Haken für denselben Zustand – gerührt ist, was abfüllfertig
  /// ist. Der Schlüssel `geruehrt` verschwindet aus der Kette, bleibt aber
  /// lesbar: Der Verzeichniseintrag wird nur **ausgeblendet**, damit alte
  /// Verlaufszeilen ihre Beschriftung behalten.
  ///
  /// Die neue Beschriftung von `abfuellfertig` kommt nur an, wo noch die alte
  /// Werkseinstellung steht. Wer selbst etwas hingeschrieben hat, behält es –
  /// eine Migration, die eine Eingabe des Imkers überschreibt, wäre schlimmer
  /// als eine Beschriftung, die nicht nachgezogen wird.
  ///
  /// Jeder Schritt einzeln hinter [tableExists]: Nicht jede Datenbank, die
  /// hier ankommt, hat schon Eimer oder ein Verzeichnis.
  @visibleForTesting
  static Future<void> mergeStirredIntoReady(Database db) async {
    if (await tableExists(db, 'honey_buckets')) {
      final gezogen = await db.update(
        'honey_buckets',
        {'state': HoneyStates.readyToBottle},
        where: 'state = ?',
        whereArgs: [HoneyStates.stirred],
      );
      if (gezogen > 0) {
        FeedbackService.log('🗄️ $gezogen Eimer von „fertig gerührt“ auf '
            '„abfüllfertig“ zusammengelegt');
      }
    }
    if (!await tableExists(db, 'catalog_entries')) return;
    await db.update(
      'catalog_entries',
      {'archived': 1},
      where: 'catalog = ? AND entry_key = ?',
      whereArgs: [Catalogs.honeyState, HoneyStates.stirred],
    );
    await db.update(
      'catalog_entries',
      {'label': HoneyStates.defaultLabels[HoneyStates.readyToBottle]},
      where: 'catalog = ? AND entry_key = ? AND label = ?',
      whereArgs: [
        Catalogs.honeyState,
        HoneyStates.readyToBottle,
        // Die Werkseinstellung von vor dieser Änderung. Von Hand, weil sie
        // im Code nicht mehr steht – und genau das ist der Punkt: nur dieser
        // eine Text wird ersetzt.
        'abfüllfertig',
      ],
    );
  }

  /// Schritt auf v14: abgefüllte Gläser werden in Stück gezählt.
  ///
  /// Die Vorbelegung richtete sich bisher nur nach der Warengruppe, und
  /// Honig stand auf `kg`. Das stimmt für den Eimer und nicht für das Glas:
  /// an Posten mit einer Glasgröße stand damit eine Gewichts- oder
  /// Volumeneinheit, wo eine Stückzahl hingehört.
  ///
  /// Angefasst wird nur, was eindeutig ist: Warengruppe Honig **und** eine
  /// Glasgröße **und** eine Einheit, die noch keine Stückzahl meint. Wer
  /// „Gläser" geschrieben hat, behält es. Mengen, Preise und Bewegungen
  /// bleiben unberührt – die Zahl 24 bedeutete auch vorher 24 Gläser, nur
  /// stand die falsche Einheit daneben.
  @visibleForTesting
  static Future<void> fixFilledJarUnits(Database db) async {
    // Ein Schritt, der liest statt anzulegen, muss eine fehlende Tabelle
    // aushalten: Nicht jede Datenbank, die hier ankommt, hat ein Lager.
    if (!await tableExists(db, 'stock_items')) return;
    final betroffen = await db.query(
      'stock_items',
      columns: ['id', 'unit'],
      where: 'category = ? AND jar_size_g IS NOT NULL',
      whereArgs: [StockCategories.honey],
    );
    var geaendert = 0;
    for (final reihe in betroffen) {
      final alt = (reihe['unit'] as String?) ?? '';
      if (StockCategories.isPieceUnit(alt)) continue;
      await db.update(
        'stock_items',
        {'unit': StockCategories.piece},
        where: 'id = ?',
        whereArgs: [reihe['id']],
      );
      geaendert++;
    }
    if (geaendert > 0) {
      FeedbackService.log('🗄️ $geaendert abgefüllte Gläser auf '
          '„${StockCategories.piece}“ umgestellt');
    }
  }

  /// Schritt auf v13: die Bestellung als Merkzettel.
  ///
  /// Zwei eigene Tabellen, `orders` und `order_items`. **Die alten
  /// Bestell-Belege in `invoices` bleiben unberührt**: sie haben Preise und
  /// eine Nummer, und ein Umschreiben in den Merkzettel müsste beides
  /// wegwerfen. Sie bleiben in der Belegliste lesbar.
  @visibleForTesting
  static Future<void> createOrders(Database db) async {
    await db.execute(ordersTableSql);
    await db.execute(orderItemsTableSql);
    await db.execute(orderItemsIndexSql);
  }

  /// Schritt auf v16: „ausgeliefert" am Merkzettel.
  ///
  /// Eine Spalte an `orders`. Bestehende Bestellungen bleiben **leer** – ob
  /// sie je ausgeliefert wurden, weiß die App nicht, und geraten wird nicht.
  ///
  /// Wer von einer Fassung vor v13 kommt, legt die Tabelle einen Schritt
  /// vorher über [createOrders] schon mit der Spalte an; [addColumnIfMissing]
  /// ist dann ein Nichts. Die Tabellenprüfung steht davor, weil der
  /// Migrationstest gegen eingefrorene Minimal-Schemata fährt, in denen es
  /// `orders` noch nicht gibt – `PRAGMA table_info` schweigt dazu, aber
  /// `ALTER TABLE` nicht.
  @visibleForTesting
  static Future<void> createOrderDelivery(Database db) async {
    if (!await tableExists(db, 'orders')) return;
    await addColumnIfMissing(db, 'orders', 'delivered_at', 'TEXT');
  }

  /// Schritt auf v18: Eine Lagerbuchung weiß, aus welcher Abfüllung sie kam.
  ///
  /// Gebraucht fürs Rückgängigmachen: Ohne diese Spalte trugen die Zeilen
  /// einer Abfüllung nur die Notiz „abgefüllt SO-26-042" – daraus lässt sich
  /// nur raten, und bei zwei Abfüllungen desselben Eimers am selben Tag gar
  /// nichts mehr.
  ///
  /// Bestehende Zeilen bleiben **leer**. Welche Abfüllung sie geschrieben
  /// hat, weiß die App nicht, und geraten wird nicht – dafür sucht
  /// `HoneyService` sie bei Bedarf über Notiz und Datum und legt dem Imker
  /// vor, was sie gefunden hat.
  @visibleForTesting
  static Future<void> createStockMovementHoneyLink(Database db) async {
    if (!await tableExists(db, 'stock_movements')) return;
    await addColumnIfMissing(db, 'stock_movements', 'honey_event_id', 'TEXT');
  }

  /// Schritt auf v19: die gelernten Codes.
  ///
  /// Die Tabelle kommt leer auf das Gerät, und bestehende Daten bleiben
  /// unberührt: Volk und Eimer tragen ihre Kennung schon selbst, hier steht
  /// nur, was sich nicht ableiten lässt (siehe [ScanCodeModel]). Darum ist
  /// dieser Schritt auch gefahrlos wiederholbar — `IF NOT EXISTS` und sonst
  /// nichts.
  @visibleForTesting
  static Future<void> createScanCodes(Database db) async {
    await db.execute(scanCodesTableSql);
  }

  /// Schritt auf v20: der Merkzettel an der Lagerbuchung.
  ///
  /// Eine Bestellung, die ohne Rechnung abgehakt wird, bucht ihre Gläser aus
  /// dem Lager – und muss sie zurückbringen können, wenn der Haken wieder
  /// weggeht. Dafür braucht die Buchung den Schlüssel auf ihren Ursprung,
  /// genau wie `invoice_id`, `purchase_id` und `honey_event_id` ihn haben.
  /// Ohne ihn bliebe nur das Raten über die Notiz.
  ///
  /// Bestehende Buchungen bleiben leer: Sie kommen aus Rechnungen,
  /// Einkäufen, Abfüllungen oder von Hand, und keine davon gehört zu einem
  /// Merkzettel.
  @visibleForTesting
  static Future<void> createOrderSaleLink(Database db) async {
    if (!await tableExists(db, 'stock_movements')) return;
    await addColumnIfMissing(db, 'stock_movements', 'order_id', 'TEXT');
  }

  /// Schritt auf v20: die Einnahmen, die ohne Rechnung hereinkommen.
  ///
  /// Die Tabelle kommt leer auf das Gerät. Was vorher da war, war nichts:
  /// Umsatz war in dieser App bis hierher ausschließlich die Summe der
  /// Rechnungen, und das Geld aus der Kasse stand nirgends.
  @visibleForTesting
  static Future<void> createCashEntries(Database db) async {
    await db.execute(cashEntriesTableSql);
  }

  /// Schritt auf v21: die Ablage für hinterlegte Dateien.
  ///
  /// Nur eine Tabelle, nichts wird angefasst. Die Dateien selbst liegen
  /// nicht in der Datenbank, sondern im App-Verzeichnis — hier steht, wie
  /// sie heißen und wo sie hingehören.
  @visibleForTesting
  static Future<void> createStoredFiles(Database db) async {
    await db.execute(storedFilesTableSql);
  }

  /// DDL der hinterlegten Dateien.
  ///
  /// `name` ist der Anzeigename und umbenennbar, `file_name` die UUID auf
  /// der Platte. Nicht dasselbe, und mit Absicht: Zwei „Preisliste.pdf"
  /// würden sich auf der Platte sonst überschreiben.
  ///
  /// `folder` trägt den Text der Mappe und keinen Schlüssel — Mappen sind
  /// freier Text, damit „Preislisten" keine neue Fassung der App kostet.
  @visibleForTesting
  static const String storedFilesTableSql = '''
      CREATE TABLE IF NOT EXISTS stored_files (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        folder TEXT NOT NULL,
        file_name TEXT NOT NULL,
        mime TEXT,
        size_bytes INTEGER,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''';

  /// DDL der Einnahmen.
  ///
  /// Kein Kunde und keine Zeilen: Was in der Kasse liegt, ist eine Summe
  /// aus einem Markttag oder einem Monat am Hoftor – wer da gekauft hat,
  /// weiß niemand mehr, und eine Spalte dafür stünde für immer leer.
  @visibleForTesting
  static const String cashEntriesTableSql = '''
      CREATE TABLE IF NOT EXISTS cash_entries (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL,
        amount REAL NOT NULL,
        source TEXT NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''';

  /// DDL der gelernten Codes.
  ///
  /// `value` ist eindeutig: Ein Code zeigt auf genau ein Ding. Ein zweites
  /// Lernen desselben Codes ersetzt die Zeile — das erledigt
  /// [upsertScanCode] über `ConflictAlgorithm.replace`, nicht ein Zählen
  /// von Hand.
  @visibleForTesting
  static const String scanCodesTableSql = '''
      CREATE TABLE IF NOT EXISTS scan_codes (
        id TEXT PRIMARY KEY,
        value TEXT NOT NULL UNIQUE,
        source TEXT NOT NULL,
        kind TEXT NOT NULL,
        target TEXT NOT NULL,
        target_number INTEGER,
        created_at TEXT NOT NULL
      )
    ''';

  /// Schritt auf v12: die Herkunft am Eimer.
  ///
  /// Drei Spalten an `honey_buckets`. Bestehende Eimer bleiben **leer** und
  /// lesen sich als „geschleudert" – siehe [HoneyOrigins.normalize]. Kein
  /// `UPDATE` auf die Daten des Imkers: vor dieser Änderung hieß das Feld
  /// „Schleuderdatum", die Angabe stand also schon drin, nur nicht in einer
  /// eigenen Spalte.
  @visibleForTesting
  static Future<void> createHoneyOrigin(Database db) async {
    for (final spalte in honeyOriginColumns.entries) {
      await addColumnIfMissing(db, 'honey_buckets', spalte.key, spalte.value);
    }
  }

  /// Die Spalten aus [createHoneyOrigin] – hier, damit die Neuanlage und
  /// das Hochziehen dieselbe Liste benutzen.
  @visibleForTesting
  static const Map<String, String> honeyOriginColumns = {
    'origin': 'TEXT',
    'origin_name': 'TEXT',
    'beekeeper': 'TEXT',
  };

  /// Schritt auf v11: die Abfüll-Vorgabe.
  ///
  /// Was beim Abfüllen je Glas aus dem Lager geht, stand bisher im Code: das
  /// Leergut derselben Größe, still und sonst nichts. Etiketten und
  /// Gewährverschlüsse kamen nicht vor, obwohl sie mit draufgehen. Jetzt
  /// steht es in einer Tabelle, die der Imker selbst füllt – siehe
  /// [BookingRuleModel].
  @visibleForTesting
  static Future<void> createBookingRules(Database db) async {
    await db.execute(bookingRulesTableSql);
    await db.execute(bookingRulesIndexSql);
  }

  /// Schritt auf v17: Buchungsregeln statt Abfüll-Vorgaben.
  ///
  /// Die vier festen Rollen – Leergut, Etikett, Verschluss, freier Posten –
  /// verschwinden aus dem Code und werden gewöhnliche Zeilen. Was auf dem
  /// Gerät steht, wird übernommen: jede Vorgabe wird eine Regel derselben
  /// Größe, derselben Menge, derselben Reihenfolge.
  ///
  /// **Eine Zeile kommt dazu, die es vorher nicht gab:** das gefüllte Glas.
  /// Dass beim Abfüllen Gläser ins Lager kommen, stand fest im Programm und
  /// war darum nicht einstellbar. Jetzt steht es ohne Größe da – gilt also
  /// für jedes Abfüllen – und lässt sich ändern wie alles andere.
  ///
  /// **Und eine Einstellung ändert sich bewusst:** Das Etikett wird ohne
  /// Sorte übernommen. Vorher suchte die App das Etikett der abgefüllten
  /// Sorte; in den meisten Imkereien hängt ein Etikett aber an der Größe.
  /// Das kann nichts Falsches buchen – ohne Sortenfilter passen eher
  /// *mehr* Posten, und passen mehrere, fragt der Abfüll-Dialog, statt zu
  /// raten. Wer Sortenetiketten bedruckt, setzt den Haken wieder.
  @visibleForTesting
  static Future<void> createBookingRulesFromBottling(Database db) async {
    await createBookingRules(db);

    if (await tableExists(db, 'bottling_rules')) {
      final alt = await db.query(
        'bottling_rules',
        orderBy: 'jar_size_g, sort_order',
      );
      for (final zeile in alt) {
        final slot = (zeile['slot'] as String?) ?? 'posten';
        final (String art, String? gruppe) = switch (slot) {
          'leergut' => (BookingTargets.category, StockCategories.jars),
          'etikett' => (BookingTargets.category, StockCategories.labels),
          'verschluss' => (BookingTargets.category, StockCategories.seals),
          _ => (BookingTargets.item, null),
        };
        final gruppenZeile = art == BookingTargets.category;
        await db.insert('booking_rules', {
          'id': zeile['id'],
          'action': BookingActions.bottling,
          'scope_size_g': zeile['jar_size_g'],
          'target_kind': art,
          'item_id': gruppenZeile ? null : zeile['item_id'],
          'category': gruppe,
          'match_size': gruppenZeile ? 1 : 0,
          'match_variety': 0,
          'quantity': zeile['quantity_per_jar'] ?? 1,
          'is_inbound': 0,
          'is_target': 0,
          'reason': null,
          // Die Null bleibt dem gefüllten Glas: es steht künftig oben.
          'sort_order': ((zeile['sort_order'] as num?)?.toInt() ?? 0) + 1,
          'created_at': zeile['created_at'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await db.execute('DROP TABLE bottling_rules');
    }

    await _seedTargetRule(db);
  }

  /// Die Zeile für das gefüllte Glas anlegen – aber nur, wenn keine da ist.
  ///
  /// Der Riegel ist gegen die **Doppelung**: Ein abgebrochener
  /// Migrationsschritt wird wiederholt, und zwei Ziel-Zeilen hießen, dass
  /// jedes abgefüllte Glas zweimal im Lager landet. Ein Schutz davor, eine
  /// gelöschte Zeile wiederzubringen, ist das nicht – die Migration läuft
  /// je Gerät einmal, danach fragt niemand mehr nach.
  static Future<void> _seedTargetRule(Database db) async {
    final da = await db.query(
      'booking_rules',
      where: 'action = ? AND is_target = 1',
      whereArgs: [BookingActions.bottling],
      limit: 1,
    );
    if (da.isNotEmpty) return;
    await db.insert('booking_rules', BookingDefaults.target().toMap());
  }

  /// Schritt auf v10: der Einkauf.
  ///
  /// Zwei Dinge auf einmal, weil sie zusammen erst einen Einkauf ergeben:
  /// die Tabelle `purchases` für den Kopf der Lieferung und die zwei
  /// Spalten an `stock_movements`, mit denen eine Buchung zu einem Posten
  /// dieser Lieferung wird:
  ///
  /// * `purchase_id` – der Einkauf, aus dem der Zugang kam. Daran hängt
  ///   auch, dass die Buchung im Lager nicht einzeln gelöscht werden kann
  ///   (siehe `StockMovementModel.isLinked`).
  /// * `unit_cost` – Preis je Einheit, brutto, wie auf der Rechnung des
  ///   Händlers.
  ///
  /// Derselbe Weg gilt für die Neuanlage: wer `stock_movements` aus dem
  /// heutigen `CREATE TABLE` bekommt, hat die beiden Spalten schon, und
  /// `IF NOT EXISTS` und `addColumnIfMissing` machen den Schritt für beide
  /// Fälle gefahrlos wiederholbar. Nicht in `createStockTables`
  /// einhängen: der Schritt dort ist v5 und soll nicht nebenbei eine
  /// Tabelle von v10 anlegen.
  @visibleForTesting
  static Future<void> createPurchases(Database db) async {
    await db.execute(purchasesTableSql);
    for (final spalte in purchaseMovementColumns.entries) {
      await addColumnIfMissing(db, 'stock_movements', spalte.key, spalte.value);
    }
  }

  /// Die Spalten aus [createPurchases] — hier, damit der Test sie nicht
  /// abschreiben muss und beide nicht auseinanderlaufen können.
  @visibleForTesting
  static const Map<String, String> purchaseMovementColumns = {
    'purchase_id': 'TEXT',
    'unit_cost': 'REAL',
  };

  /// Schritt auf v9: die zwei Spalten, die eine Bestellung braucht.
  ///
  /// Eine Bestellung ist der dritte Dokumenttyp in `invoices` – neben
  /// Rechnung und Angebot. Dokument, Posten, Kunde, Summen und der
  /// Beleg gelten für alle drei; nur zwei Angaben fehlten:
  ///
  /// * `delivery_date` – wann die Ware beim Kunden sein soll. Bei Rechnung
  ///   und Angebot bleibt die Spalte leer: die haben ein Zahlungsziel.
  /// * `source_id` – aus welchem Dokument dieses entstanden ist. Daran
  ///   erkennt die Bestellung, dass sie abgerechnet ist, ohne dass dieser
  ///   Stand gespeichert werden muss. Gilt auch für Angebote, bei denen
  ///   bisher niemand mitschrieb, dass schon eine Rechnung daraus wurde.
  ///
  /// Eine frische Installation bekommt beide Spalten schon aus dem
  /// `CREATE TABLE`; hierher kommt, wer die Tabelle ohne sie auf dem Gerät
  /// hat. `addColumnIfMissing` macht den Schritt gefahrlos wiederholbar.
  @visibleForTesting
  static Future<void> addOrderColumns(Database db) async {
    for (final spalte in orderColumns.entries) {
      await addColumnIfMissing(db, 'invoices', spalte.key, spalte.value);
    }
  }

  /// Die Spalten aus [addOrderColumns] — hier, damit der Test sie nicht
  /// abschreiben muss und beide nicht auseinanderlaufen können.
  @visibleForTesting
  static const Map<String, String> orderColumns = {
    'delivery_date': 'TEXT',
    'source_id': 'TEXT',
  };

  /// Schritt auf v8, dritte Hälfte: das Rechnungsnummer-Format zieht von der
  /// Firma in die App-Einstellungen.
  ///
  /// An der Firma war es am falschen Ort: ohne angelegte Firmendaten war es
  /// nicht einzustellen, und der Firmen-Bildschirm setzte es bei jedem
  /// Speichern still zurück, weil er die Firma ohne das Format neu aufbaute.
  ///
  /// Übernommen wird nur ein Format, das auch taugt. Die alte Vorgabe
  /// `RE-{YEAR}-{SEQ:3}` tut das nicht – sie zu übernehmen hieße, einen
  /// Unfall zur Einstellung zu erheben.
  @visibleForTesting
  static Future<void> moveInvoiceNumberPattern(Database db) async {
    final schon = await db.query('app_settings',
        where: 'name = ?', whereArgs: [AppTexts.invoiceNumberPattern]);
    if (schon.isNotEmpty) return;

    final firmen = await db.query('companies', columns: ['invoice_number_pattern']);
    for (final firma in firmen) {
      final format = (firma['invoice_number_pattern'] as String?)?.trim() ?? '';
      if (format.isEmpty || !InvoiceNumberGenerator.isUsable(format)) continue;
      if (format == InvoiceNumberGenerator.defaultPattern) continue;
      await db.insert('app_settings',
          {'name': AppTexts.invoiceNumberPattern, 'value': format});
      FeedbackService.log('🗄️ Rechnungsnummer-Format übernommen: $format');
      return;
    }
  }

  /// Schritt auf v8, erste Hälfte: die sechs Spalten, die `design_settings`
  /// nie hatte.
  ///
  /// Das war kein vergessener Umbau, sondern eine unvollständige Tabelle: im
  /// `CREATE TABLE` fehlten `logo_width`, `logo_height` und die vier
  /// Spiegel-Schalter, obwohl `DesignSettingsModel.toMap()` sie schreibt.
  /// Also schlug `insertDesignSettings` auf **jedem** Gerät fehl, auch bei
  /// einer frischen Installation — mit der Folge, dass es nie
  /// Design-Einstellungen gab: kein Logo, kein Kopfbild, und der
  /// Firmen-Bildschirm brach beim Speichern ab.
  ///
  /// Eine frische Installation bekommt die Spalten jetzt schon aus dem
  /// `CREATE TABLE`; hierher kommt, wer die unvollständige Tabelle bereits
  /// auf dem Gerät hat — auch wer sie als frische v7 bekam. `addColumnIfMissing`
  /// macht den Schritt gefahrlos wiederholbar.
  @visibleForTesting
  static Future<void> repairDesignSettings(Database db) async {
    for (final spalte in designSettingsRepairColumns.entries) {
      await addColumnIfMissing(db, 'design_settings', spalte.key, spalte.value);
    }
  }

  /// Die Spalten aus [repairDesignSettings] — hier, damit der Test sie nicht
  /// abschreiben muss und beide nicht auseinanderlaufen können.
  @visibleForTesting
  static const Map<String, String> designSettingsRepairColumns = {
    'logo_width': 'REAL',
    'logo_height': 'REAL',
    'logo_flip_h': 'INTEGER',
    'logo_flip_v': 'INTEGER',
    'header_flip_h': 'INTEGER',
    'header_flip_v': 'INTEGER',
  };

  /// Die Tabellen, die auf eine Firma zeigen. Beim Zusammenlegen müssen alle
  /// mitgenommen werden, sonst zeigen Zeilen ins Leere.
  @visibleForTesting
  static const List<String> companyReferencingTables = [
    'invoices',
    'design_settings',
    'letters',
  ];

  /// Schritt auf v8, zweite Hälfte: mehrfach angelegte Firmen zusammenlegen.
  ///
  /// Solange [repairDesignSettings] fehlte, brach der Firmen-Bildschirm nach
  /// dem `INSERT` der Firma ab. Damit bekam er die gespeicherte Firma nie zu
  /// sehen und zog beim nächsten „Speichern" eine neue Kennung — eine
  /// weitere Firma je Versuch.
  ///
  /// Gelöscht wird hier nichts, was irgendwo gebraucht wird: erst zeigen alle
  /// Verweise auf die behaltene Firma, dann verschwinden die leeren Hüllen.
  /// Behalten wird die mit den meisten ausgefüllten Feldern — bei Gleichstand
  /// die älteste, denn an der hängt am ehesten schon etwas.
  @visibleForTesting
  static Future<void> consolidateCompanies(Database db) async {
    final firmen = await db.query('companies');
    if (firmen.length < 2) return;

    int gefuellt(Map<String, Object?> firma) => firma.values
        .where((w) => w != null && w.toString().trim().isNotEmpty)
        .length;

    final sortiert = [...firmen]..sort((a, b) {
        final nachInhalt = gefuellt(b).compareTo(gefuellt(a));
        if (nachInhalt != 0) return nachInhalt;
        return (a['created_at'] as String? ?? '')
            .compareTo(b['created_at'] as String? ?? '');
      });

    final behalten = sortiert.first['id'] as String;
    final weg = sortiert.skip(1).map((f) => f['id'] as String).toList();

    var umgehaengt = 0;
    for (final tabelle in companyReferencingTables) {
      for (final alt in weg) {
        umgehaengt += await db.update(
          tabelle,
          {'company_id': behalten},
          where: 'company_id = ?',
          whereArgs: [alt],
        );
      }
    }

    for (final alt in weg) {
      await db.delete('companies', where: 'id = ?', whereArgs: [alt]);
    }

    FeedbackService.log('🗄️ ${weg.length} doppelte Firma(en) zusammengelegt, '
        '$umgehaengt Zeile(n) umgehängt');
  }

  /// Schritt auf v6: Die Eimer-Zustände werden eine Hakenliste.
  ///
  /// „noch zu impfen" und „noch zu rühren" fallen weg – in einer Hakenliste
  /// sagt das leere Kästchen das schon. Grob kristallin und kandiert sind
  /// keine Schritte mehr, sondern eine Markierung neben der Liste: sie wandern
  /// in die neue Spalte, und der Eimer geht auf den ersten Haken zurück, genau
  /// wie nach dem Melitherm.
  ///
  /// Die Abbildung kommt aus [HoneyStates.legacy], damit Dart und SQLite nicht
  /// auseinanderlaufen können.
  ///
  /// Der Verlauf in `honey_bucket_events` bleibt unangetastet: dort steht, was
  /// damals geschah, und das umzuschreiben wäre Geschichtsfälschung. Beim
  /// Anzeigen bringt [HoneyStates.normalize] die alten Werte auf die heutigen
  /// Beschriftungen.
  @visibleForTesting
  static Future<void> migrateHoneyStatesToTicks(Database db) async {
    await addColumnIfMissing(db, 'honey_buckets', 'crystallization', 'TEXT');

    // Zuerst die Markierung aus dem alten Zustand retten, sonst ist die
    // Information nach dem Umschreiben verloren.
    final markiert = await db.rawUpdate(
      'UPDATE honey_buckets SET crystallization = state WHERE state IN (?, ?)',
      [HoneyCrystallization.coarse, HoneyCrystallization.solid],
    );

    var umgeschrieben = 0;
    for (final paar in HoneyStates.legacy.entries) {
      umgeschrieben += await db.rawUpdate(
        'UPDATE honey_buckets SET state = ? WHERE state = ?',
        [paar.value, paar.key],
      );
    }
    FeedbackService.log(
        '🗄️ Eimer-Zustände auf Haken umgestellt: $umgeschrieben Eimer, '
        'davon $markiert kristallin');
  }

  /// Spalte nachrüsten. SQLite kennt kein `ADD COLUMN IF NOT EXISTS`, ein
  /// zweiter Versuch würde also mit einem Fehler abbrechen.
  ///
  /// Fehlt die Tabelle ganz, ist nichts nachzurüsten – wie bei den anderen
  /// Schritten hinter [tableExists]. `PRAGMA table_info` schweigt dazu und
  /// gibt nur keine Zeilen zurück; erst das `ALTER TABLE` liefe auf den
  /// Fehler.
  @visibleForTesting
  static Future<void> addColumnIfMissing(
      Database db, String table, String column, String type) async {
    if (!await tableExists(db, table)) return;
    final spalten = await db.rawQuery('PRAGMA table_info($table)');
    final vorhanden = spalten.any((s) => s['name'] == column);
    if (vorhanden) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    FeedbackService.log('🗄️ Spalte $table.$column ergänzt');
  }

  /// DDL der Maßnahmen-Tabelle. Als Konstante, damit Neuanlage, Migration
  /// und Test garantiert dasselbe Schema verwenden.
  @visibleForTesting
  static const String hiveActionsTableSql = '''
      CREATE TABLE IF NOT EXISTS hive_actions (
        id TEXT PRIMARY KEY,
        hive_id TEXT NOT NULL,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        note TEXT,
        brood_frames INTEGER,
        bee_frames INTEGER,
        temper INTEGER,
        queen_seen INTEGER,
        swarm_cells INTEGER,
        amount REAL,
        unit TEXT,
        treatment TEXT,
        queen_step TEXT,
        frames_taken INTEGER,
        nucleus_kind TEXT,
        target_hive_id TEXT,
        from_location TEXT,
        from_position TEXT,
        from_number INTEGER,
        photo_paths TEXT,
        season_task TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  @visibleForTesting
  static const String hiveActionsIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_hive_actions_hive '
      'ON hive_actions (hive_id, date DESC)';

  Future<void> _createHiveActionsTable(Database db) async {
    await db.execute(hiveActionsTableSql);
    await db.execute(hiveActionsIndexSql);
  }

  /// DDL des Lagers. Der Bestand ist keine Spalte: Er ergibt sich aus der
  /// Summe der Bewegungen, damit es zu jedem Bestand eine Historie gibt.
  @visibleForTesting
  static const String stockItemsTableSql = '''
      CREATE TABLE IF NOT EXISTS stock_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        unit TEXT NOT NULL,
        min_quantity REAL,
        price_per_unit REAL,
        variety TEXT,
        jar_size_g INTEGER,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  @visibleForTesting
  static const String stockMovementsTableSql = '''
      CREATE TABLE IF NOT EXISTS stock_movements (
        id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL,
        date TEXT NOT NULL,
        quantity REAL NOT NULL,
        reason TEXT NOT NULL,
        note TEXT,
        hive_action_id TEXT,
        invoice_id TEXT,
        purchase_id TEXT,
        honey_event_id TEXT,
        order_id TEXT,
        customer_id TEXT,
        place TEXT,
        transfer_id TEXT,
        unit_cost REAL,
        created_at TEXT,
        FOREIGN KEY (item_id) REFERENCES stock_items (id) ON DELETE CASCADE
      )
    ''';

  @visibleForTesting
  static const String stockMovementsIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_stock_movements_item '
      'ON stock_movements (item_id, date DESC)';

  /// DDL der Einkäufe: „Ware ist da, hat das gekostet, hier ist der Beleg."
  ///
  /// Nur der Kopf der Lieferung. **Die Posten sind die Lagerbuchungen** mit
  /// `stock_movements.purchase_id` – es gibt keine zweite Wahrheit über
  /// Mengen, so wie der Bestand auch nirgends als Spalte steht.
  ///
  /// `total_gross` ist die Leitzahl und nicht die Summe der Zeilen: auf der
  /// Rechnung steht Versand, manchmal ein Rabatt. Ein Einkauf ohne Posten
  /// ist erlaubt (Werkzeug, Porto, Kursgebühr), dann fehlt nur die
  /// Lagerwirkung.
  ///
  /// Kein Fremdschlüssel von `stock_movements.purchase_id` hierher: eine
  /// Spalte, die über `ALTER TABLE` nachkommt, kann keine Beziehung
  /// mitbringen. Ein Gerät mit nachgerüsteter Spalte verhielte sich sonst
  /// anders als eine frische Installation – wie bei `invoice_id` räumt
  /// darum der Code auf, nicht SQLite.
  /// DDL der Abfüll-Vorgabe: was je Glas aus dem Lager geht.
  ///
  /// Je Glasgröße eine Handvoll Zeilen. Kein Fremdschlüssel auf
  /// `stock_items`: mit `ON DELETE CASCADE` verschwände die Zeile mit dem
  /// Posten, und beim nächsten Abfüllen fehlte stillschweigend das Etikett.
  /// Lieber steht sie da und sagt „Posten gelöscht".
  @visibleForTesting
  static const String bookingRulesTableSql = '''
      CREATE TABLE IF NOT EXISTS booking_rules (
        id TEXT PRIMARY KEY,
        action TEXT NOT NULL,
        scope_size_g INTEGER,
        target_kind TEXT NOT NULL,
        item_id TEXT,
        category TEXT,
        match_size INTEGER NOT NULL DEFAULT 0,
        match_variety INTEGER NOT NULL DEFAULT 0,
        quantity REAL NOT NULL DEFAULT 1,
        is_inbound INTEGER NOT NULL DEFAULT 0,
        is_target INTEGER NOT NULL DEFAULT 0,
        reason TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT
      )
    ''';

  @visibleForTesting
  static const String bookingRulesIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_booking_rules_action '
      'ON booking_rules (action, scope_size_g, sort_order)';

  /// DDL des Merkzettels: wer will was bis wann.
  ///
  /// Keine `invoice_id` und kein `settled`: dass abgerechnet ist, erkennt
  /// [OrderService.isSettled] an der Rechnung, die über `source_id` hierher
  /// zeigt. Ein zweiter, gespeicherter Stand könnte dem widersprechen.
  @visibleForTesting
  static const String ordersTableSql = '''
      CREATE TABLE IF NOT EXISTS orders (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        wanted_by TEXT,
        planned_date TEXT,
        done_at TEXT,
        delivered_at TEXT,
        -- Seit wann auf Bargeld gewartet wird. Dabei sind die Gläser schon
        -- ausgebucht; done_at kommt erst, wenn das Geld da ist.
        cash_pending_at TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  /// DDL der Zeilen: Sorte, Glasgröße, Anzahl – kein Preis.
  ///
  /// `ON DELETE CASCADE` wie bei `invoice_items`: ein gelöschter Merkzettel
  /// nimmt seine Zeilen mit. Hier trägt der Fremdschlüssel, weil die Tabelle
  /// mit ihm angelegt wird – anders als eine Spalte, die über `ALTER TABLE`
  /// nachkommt. Zusätzlich räumt [deleteOrder] von Hand auf: SQLite erzwingt
  /// Fremdschlüssel nur, wenn `PRAGMA foreign_keys` an ist, und das steht
  /// nicht in unserer Hand.
  @visibleForTesting
  static const String orderItemsTableSql = '''
      CREATE TABLE IF NOT EXISTS order_items (
        id TEXT PRIMARY KEY,
        order_id TEXT NOT NULL,
        variety TEXT NOT NULL,
        variety_name TEXT,
        jar_size_g INTEGER NOT NULL,
        jars INTEGER NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at TEXT,
        FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE CASCADE
      )
    ''';

  @visibleForTesting
  static const String orderItemsIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_order_items_order '
      'ON order_items (order_id, sort_order)';

  @visibleForTesting
  static const String purchasesTableSql = '''
      CREATE TABLE IF NOT EXISTS purchases (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL,
        supplier TEXT,
        invoice_number TEXT,
        total_gross REAL,
        vat_rate REAL,
        paid INTEGER DEFAULT 0,
        receipt_photo TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  /// DDL der Honig-Eimer. Ein Eimer ist ein Einzelstück: eigene Sorte,
  /// eigenes Erntedatum, eigener Zustand, eigener Platz. Der aktuelle
  /// Inhalt ist keine Spalte – er ergibt sich aus der Einwaage minus allem,
  /// was abgefüllt wurde.
  @visibleForTesting
  static const String honeyBucketsTableSql = '''
      CREATE TABLE IF NOT EXISTS honey_buckets (
        id TEXT PRIMARY KEY,
        code TEXT UNIQUE NOT NULL,
        number INTEGER NOT NULL,
        variety TEXT NOT NULL,
        variety_name TEXT,
        origin TEXT,
        origin_name TEXT,
        beekeeper TEXT,
        harvest_date TEXT NOT NULL,
        bucket_size_kg REAL,
        filled_kg REAL NOT NULL,
        water_content REAL,
        state TEXT NOT NULL,
        crystallization TEXT,
        location TEXT,
        place_number INTEGER,
        price_total REAL,
        purchase_id TEXT,
        label_photo TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  /// DDL des Eimer-Verlaufs. Ein Protokoll mit typabhängig leeren Spalten,
  /// wie es [hiveActionsTableSql] für die Stockkarte eines Volkes verwendet.
  @visibleForTesting
  static const String honeyEventsTableSql = '''
      CREATE TABLE IF NOT EXISTS honey_bucket_events (
        id TEXT PRIMARY KEY,
        bucket_id TEXT NOT NULL,
        date TEXT NOT NULL,
        kind TEXT NOT NULL,
        state TEXT,
        removed_kg REAL,
        jar_item_id TEXT,
        jar_count INTEGER,
        location TEXT,
        place_number INTEGER,
        note TEXT,
        photo TEXT,
        created_at TEXT,
        FOREIGN KEY (bucket_id) REFERENCES honey_buckets (id) ON DELETE CASCADE
      )
    ''';

  @visibleForTesting
  static const String honeyEventsIndexSql =
      'CREATE INDEX IF NOT EXISTS idx_honey_events_bucket '
      'ON honey_bucket_events (bucket_id, date DESC)';

  /// Der Migrationsschritt auf Version 5, vollständig. Als statische
  /// Methode, damit ein Test genau diesen Schritt gegen eine echte
  /// Datenbank fahren kann statt die Reihenfolge nachzubauen.
  @visibleForTesting
  /// DDL der anpassbaren Verzeichnisse.
  ///
  /// Eine Tabelle für alle sechs Verzeichnisse, mit typabhängig leeren
  /// Spalten – `marks` und `needs_attention` bedeuten nur bei den
  /// Honig-Zuständen etwas, `direction` nur bei den Buchungsgründen. Dasselbe
  /// Muster wie beim Eimer-Verlauf.
  ///
  /// `entry_key` statt `key`: KEY ist in SQL ein Schlüsselwort, und ein
  /// Spaltenname, der je nach Stelle anders gelesen wird, ist eine Falle.
  @visibleForTesting
  static const String catalogEntriesTableSql = '''
      CREATE TABLE IF NOT EXISTS catalog_entries (
        catalog TEXT NOT NULL,
        entry_key TEXT NOT NULL,
        label TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        color INTEGER,
        marks TEXT,
        needs_attention INTEGER,
        direction TEXT,
        grouping TEXT,
        archived INTEGER NOT NULL DEFAULT 0,
        built_in INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (catalog, entry_key)
      )
    ''';

  /// DDL der einstellbaren Zahlen und Schalter.
  ///
  /// Alles als Text gespeichert, gelesen wird mit `double.tryParse`: ein
  /// Wert, der nicht lesbar ist, fällt damit auf die Vorgabe zurück statt die
  /// App zu zerlegen.
  @visibleForTesting
  static const String appSettingsTableSql = '''
      CREATE TABLE IF NOT EXISTS app_settings (
        name TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''';

  /// Schritt auf v7: die Tabellen für die anpassbaren Verzeichnisse.
  ///
  /// Gesät werden sie nicht hier, sondern beim Start durch den
  /// PersonalizationService – der kennt die Werkseinstellung, und so gilt für
  /// Neuanlage und Migration derselbe Weg.
  @visibleForTesting
  static Future<void> createPersonalizationTables(Database db) async {
    await db.execute(catalogEntriesTableSql);
    await db.execute(appSettingsTableSql);
  }

  static Future<void> createStockTables(Database db) async {
    await db.execute(stockItemsTableSql);
    await db.execute(stockMovementsTableSql);
    await db.execute(stockMovementsIndexSql);
    await db.execute(honeyBucketsTableSql);
    await db.execute(honeyEventsTableSql);
    await db.execute(honeyEventsIndexSql);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE companies (
        id TEXT PRIMARY KEY,
        name TEXT,
        email TEXT,
        street TEXT,
        city TEXT,
        zipcode TEXT,
        phone TEXT,
        tax_id TEXT,
        website TEXT,
        account_holder TEXT,
        iban TEXT,
        bic TEXT,
        bank TEXT,
        paypal TEXT,
        invoice_number_pattern TEXT DEFAULT 'RE-{YEAR}-{SEQ:3}',
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id TEXT PRIMARY KEY,
        customer_number INTEGER,
        name TEXT,
        street TEXT,
        city TEXT,
        zipcode TEXT,
        phone TEXT,
        email TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id TEXT PRIMARY KEY,
        invoice_number TEXT,
        company_id TEXT,
        customer_id TEXT,
        date TEXT,
        payment_terms INTEGER DEFAULT 14,
        additional_info TEXT,
        tax_rate REAL,
        subtotal REAL,
        vat REAL,
        total REAL,
        synced INTEGER DEFAULT 0,
        header_text TEXT,
        header_text_size INTEGER DEFAULT 24,
        is_gross_price INTEGER DEFAULT 1,
        status TEXT DEFAULT 'draft',
        document_type TEXT DEFAULT 'invoice',
        delivery_date TEXT,
        source_id TEXT,
        sender_id TEXT,
        cash_paid INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id TEXT PRIMARY KEY,
        invoice_id TEXT NOT NULL,
        description TEXT,
        quantity REAL,
        unit TEXT,
        price REAL,
        tax_rate REAL,
        created_at TEXT,
        FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE design_settings (
        id TEXT PRIMARY KEY,
        company_id TEXT,
        header_text_color TEXT,
        header_text_size INTEGER,
        logo_url TEXT,
        top_header_url TEXT,
        logo_x REAL,
        logo_y REAL,
        logo_width REAL,
        logo_height REAL,
        header_x REAL,
        header_y REAL,
        header_width REAL,
        header_height REAL,
        logo_flip_h INTEGER,
        logo_flip_v INTEGER,
        header_flip_h INTEGER,
        header_flip_v INTEGER,
        layout_json TEXT,
        table_header_color TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE articles (
        id TEXT PRIMARY KEY,
        description TEXT,
        quantity REAL,
        unit TEXT,
        price REAL,
        tax_rate REAL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE letters (
        id TEXT PRIMARY KEY,
        company_id TEXT,
        sender_id TEXT,
        customer_id TEXT,
        letter_form TEXT,
        envelope_format TEXT,
        letter_date TEXT,
        location TEXT,
        ref_your TEXT,
        ref_your_date TEXT,
        ref_our TEXT,
        ref_our_date TEXT,
        subject TEXT,
        salutation TEXT,
        body TEXT,
        closing TEXT,
        signer_name TEXT,
        recipient_zusatz TEXT,
        recipient_name TEXT,
        recipient_street TEXT,
        recipient_city TEXT,
        recipient_country TEXT,
        show_fold_marks INTEGER DEFAULT 1,
        show_punch_mark INTEGER DEFAULT 1,
        status TEXT DEFAULT 'draft',
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await db.execute(sendersTableSql);
    await db.execute(remindersTableSql);
    await db.execute(repairsTableSql);
    await db.execute(bundleChoresTableSql);
    await db.execute(bundleChoreMarksTableSql);
    await db.execute(choreItemsTableSql);
    await db.execute(packMarksTableSql);
    await db.execute(deviceTestMarksTableSql);
    await db.execute(bloomSpansTableSql);
    await db.execute(bloomSightingsTableSql);

    await db.execute('''
      CREATE TABLE hives (
        id TEXT PRIMARY KEY,
        number INTEGER,
        name TEXT,
        kind TEXT,
        qr_id TEXT UNIQUE,
        queen_year INTEGER,
        queen_origin TEXT,
        -- Das Volk, aus dem dieses gebildet wurde. Kein REFERENCES: PRAGMA
        -- foreign_keys ist aus, geräumt wird in deleteHive.
        mother_id TEXT,
        location TEXT,
        position TEXT,
        status TEXT DEFAULT 'aktiv',
        notes TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');

    await _createHiveActionsTable(db);
    await createStockTables(db);
    await createPersonalizationTables(db);
    await createPurchases(db);
    await createBookingRules(db);
    // Die eine Zeile, ohne die ein Abfüllen nichts ins Lager legt. Ändern
    // und löschen darf sie der Imker, fehlen soll sie am ersten Tag nicht.
    await _seedTargetRule(db);
    await createOrders(db);
    await createScanCodes(db);
    await createCashEntries(db);
    await createStoredFiles(db);
    await createPlaceShorts(db);
    await createBucketTimers(db);
    await createPlaces(db);
    await createStockPlaces(db);
    await createApiaries(db);

    FeedbackService.log('🗄️ SQLite-Schema erstellt (v$_dbVersion)');
  }

  // ============ COMPANY OPERATIONS ============

  Future<void> insertCompany(CompanyModel company) async {
    try {
      final db = await database;
      await db.insert(
        'companies',
        company.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      FeedbackService.logDbOperation('INSERT', 'companies', id: company.id);
    } catch (e) {
      FeedbackService.logError('insertCompany: $e', context: 'companies');
      rethrow;
    }
  }

  Future<List<CompanyModel>> getAllCompanies() => readList(
        operation: 'getAllCompanies',
        table: 'companies',
        query: (db) => db.query('companies'),
        build: CompanyModel.fromMap,
      );

  Future<void> updateCompany(CompanyModel company) async {
    try {
      final db = await database;
      await db.update(
        'companies',
        company.toMap(),
        where: 'id = ?',
        whereArgs: [company.id],
      );
      FeedbackService.logDbOperation('UPDATE', 'companies', id: company.id);
    } catch (e) {
      FeedbackService.logError('updateCompany: $e', context: 'companies');
      rethrow;
    }
  }

  // ============ CUSTOMER OPERATIONS ============

  Future<void> insertCustomer(CustomerModel customer) async {
    try {
      final db = await database;
      var data = customer.toMap();
      if (customer.customerNumber == null) {
        final next = await getNextCustomerNumber();
        data['customer_number'] = next;
      }
      await db.insert(
        'customers',
        data,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      FeedbackService.logDbOperation('INSERT', 'customers', id: customer.id);
    } catch (e) {
      FeedbackService.logError('insertCustomer: $e', context: 'customers');
      rethrow;
    }
  }

  /// Die nächste freie Kundennummer.
  ///
  /// Der Rückfall auf 1 ist der schlimmste von allen: Lässt sich die höchste
  /// Nummer nicht lesen, bekommt der neue Kunde die **1**, die es längst
  /// gibt — zwei Kunden mit derselben Nummer, und das fällt erst auf der
  /// Rechnung auf. Darum wird der Fehler vermerkt und der Streifen auf dem
  /// Start-Bildschirm geht an.
  Future<int> getNextCustomerNumber() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
          'SELECT MAX(customer_number) as max_num FROM customers');
      final current = result.first['max_num'] as int?;
      return (current ?? 0) + 1;
    } catch (e) {
      noteReadFailure('getNextCustomerNumber', 'customers', e);
      return 1;
    }
  }

  Future<CustomerModel?> getCustomer(String id) async {
    final db = await database;
    final result = await db.query('customers', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? CustomerModel.fromMap(result.first) : null;
  }

  Future<List<CustomerModel>> getAllCustomers() => readList(
        operation: 'getAllCustomers',
        table: 'customers',
        query: (db) => db.query('customers'),
        build: CustomerModel.fromMap,
      );

  Future<void> updateCustomer(CustomerModel customer) async {
    final db = await database;
    await db.update(
      'customers',
      customer.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'customers', id: customer.id);
  }

  Future<void> deleteCustomer(String id) async {
    final db = await database;
    await db.delete('customers', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'customers', id: id);
  }

  // ============ INVOICE OPERATIONS ============

  /// Wird gerufen, wenn sich an den Rechnungen etwas geändert hat.
  ///
  /// Daran hängt das Widget auf dem Startbildschirm: Es kann die Datenbank
  /// nicht lesen und braucht die Zahlen abgelegt. Hier und nicht in den
  /// Bildschirmen, weil acht Stellen Rechnungen schreiben — eine davon
  /// würde man vergessen, und dann stünde auf dem Startbildschirm eine
  /// Zahl, die nicht mehr stimmt.
  ///
  /// Gesetzt wird das in `main()`. In den Tests bleibt es leer, dort gibt es
  /// keinen Startbildschirm.
  static void Function()? onInvoicesChanged;

  Future<void> insertInvoice(InvoiceModel invoice) async {
    try {
      final db = await database;
      await db.insert(
        'invoices',
        invoice.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      FeedbackService.logDbOperation('INSERT', 'invoices', id: invoice.id);
      onInvoicesChanged?.call();
    } catch (e) {
      FeedbackService.logError('insertInvoice: $e', context: 'invoices');
      rethrow;
    }
  }

  Future<InvoiceModel?> getInvoice(String id) async {
    final db = await database;
    final result = await db.query('invoices', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? InvoiceModel.fromMap(result.first) : null;
  }

  Future<List<InvoiceModel>> getInvoicesByCompany(String companyId) async {
    final db = await database;
    final result = await db.query(
      'invoices',
      where: 'company_id = ?',
      whereArgs: [companyId],
      orderBy: 'date DESC',
    );
    return result.map((map) => InvoiceModel.fromMap(map)).toList();
  }

  Future<List<InvoiceModel>> getAllInvoices() => readList(
        operation: 'getAllInvoices',
        table: 'invoices',
        query: (db) => db.query('invoices', orderBy: 'date DESC'),
        build: InvoiceModel.fromMap,
      );

  /// Offline-only → immer leer.
  Future<List<InvoiceModel>> getUnsyncedInvoices() async => [];

  Future<void> deleteInvoice(String id) async {
    final db = await database;
    await db.delete('invoice_items', where: 'invoice_id = ?', whereArgs: [id]);
    // Von Hand, weil hier keine Fremdschlüssel greifen: sonst bleiben die
    // Mahnstufen einer gelöschten Rechnung stehen.
    await db
        .delete('payment_reminders', where: 'invoice_id = ?', whereArgs: [id]);
    await db.delete('invoices', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'invoices', id: id);
    onInvoicesChanged?.call();
  }

  /// Setzt den Stand – und nimmt den Barhaken mit, wenn der Stand nicht
  /// mehr „bezahlt" ist.
  ///
  /// Hier und nicht in den Bildschirmen: Vier Stellen setzen den Stand (die
  /// Liste, der Start-Bildschirm, das Verschicken aus der Liste und aus der
  /// Vorschau). Stünde die Regel dort, vergäße sie eine – und auf dem Beleg
  /// stünde „Bar bezahlt", während in der Liste „Entwurf" steht.
  Future<void> updateInvoiceStatus(String id, String status) async {
    try {
      final db = await database;
      await db.update(
        'invoices',
        {
          'status': status,
          if (status != 'paid') 'cash_paid': 0,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      FeedbackService.logDbOperation('UPDATE_STATUS', 'invoices', id: id);
      onInvoicesChanged?.call();
    } catch (e) {
      FeedbackService.logError('updateInvoiceStatus: $e', context: 'invoices');
      rethrow;
    }
  }

  Future<List<String>> getAllInvoiceNumbers() async {
    final db = await database;
    final result = await db.query('invoices', columns: ['invoice_number']);
    return result
        .map((r) => r['invoice_number'] as String)
        .where((n) => n.isNotEmpty)
        .toList();
  }

  // ============ INVOICE ITEM OPERATIONS ============

  Future<void> insertInvoiceItem(InvoiceItemModel item) async {
    final db = await database;
    await db.insert(
      'invoice_items',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<InvoiceItemModel>> getInvoiceItems(String invoiceId) async {
    final db = await database;
    final result = await db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'created_at ASC',
    );
    return result.map((map) => InvoiceItemModel.fromMap(map)).toList();
  }

  /// Alle Belegposten in einer Abfrage.
  ///
  /// Für die Schnellrechnung: sie liest aus allen Rechnungen ab, welche
  /// Posten die üblichen sind. Je Beleg einzeln zu fragen wären bei
  /// zweihundert Rechnungen zweihundert Abfragen.
  Future<List<InvoiceItemModel>> getAllInvoiceItems() => readList(
        operation: 'getAllInvoiceItems',
        table: 'invoice_items',
        query: (db) => db.query('invoice_items', orderBy: 'created_at ASC'),
        build: InvoiceItemModel.fromMap,
      );

  // ============ ARTICLE TEMPLATE OPERATIONS ============

  Future<List<InvoiceItemModel>> getAllArticles() async {
    try {
      final db = await database;
      final result = await db.query('articles', orderBy: 'created_at DESC');
      return result.map((map) => InvoiceItemModel.fromMap({
            ...map,
            'invoice_id': '',
          })).toList();
    } catch (e) {
      FeedbackService.logError('getAllArticles: $e', context: 'articles');
      rethrow;
    }
  }

  Future<void> insertArticle(InvoiceItemModel article) async {
    final db = await database;
    await db.insert(
      'articles',
      {
        'id': article.id,
        'description': article.description,
        'quantity': article.quantity,
        'unit': article.unit,
        'price': article.price,
        'tax_rate': article.taxRate,
        'created_at': article.createdAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'articles', id: article.id);
  }

  Future<void> updateArticle(InvoiceItemModel article) async {
    final db = await database;
    await db.update(
      'articles',
      {
        'description': article.description,
        'quantity': article.quantity,
        'unit': article.unit,
        'price': article.price,
        'tax_rate': article.taxRate,
      },
      where: 'id = ?',
      whereArgs: [article.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'articles', id: article.id);
  }

  Future<void> deleteArticle(String id) async {
    final db = await database;
    await db.delete('articles', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'articles', id: id);
  }

  // ============ DESIGN SETTINGS OPERATIONS ============

  Future<void> insertDesignSettings(DesignSettingsModel settings) async {
    try {
      final db = await database;
      await db.insert(
        'design_settings',
        settings.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      FeedbackService.logDbOperation('UPSERT', 'design_settings',
          id: settings.companyId);
    } catch (e) {
      FeedbackService.logError('insertDesignSettings: $e',
          context: 'design_settings');
      rethrow;
    }
  }

  Future<DesignSettingsModel?> getDesignSettings(String companyId) async {
    final db = await database;
    final result = await db.query(
      'design_settings',
      where: 'company_id = ?',
      whereArgs: [companyId],
    );
    return result.isNotEmpty ? DesignSettingsModel.fromMap(result.first) : null;
  }

  Future<void> updateDesignSettings(DesignSettingsModel settings) async {
    final db = await database;
    await db.update(
      'design_settings',
      settings.toMap(),
      where: 'company_id = ?',
      whereArgs: [settings.companyId],
    );
    FeedbackService.logDbOperation('UPDATE', 'design_settings',
        id: settings.companyId);
  }

  // ============ SENDER OPERATIONS ============

  Future<List<SenderModel>> getAllSenders() => readList(
        operation: 'getAllSenders',
        table: 'senders',
        query: (db) => db.query('senders', orderBy: 'name ASC'),
        build: SenderModel.fromMap,
      );

  Future<SenderModel?> getSender(String id) async {
    final db = await database;
    final r = await db.query('senders', where: 'id = ?', whereArgs: [id]);
    return r.isNotEmpty ? SenderModel.fromMap(r.first) : null;
  }

  Future<void> insertSender(SenderModel sender) async {
    final db = await database;
    await db.insert('senders', sender.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'senders', id: sender.id);
  }

  Future<void> updateSender(SenderModel sender) async {
    final db = await database;
    await db.update('senders', sender.toMap(),
        where: 'id = ?', whereArgs: [sender.id]);
    FeedbackService.logDbOperation('UPDATE', 'senders', id: sender.id);
  }

  /// Löscht einen Absender und löst die Spuren der Belege, die ihn tragen.
  ///
  /// Von Hand, weil `PRAGMA foreign_keys` aus ist: ohne das Lösen stünde an
  /// Rechnung und Brief eine Kennung, zu der es nichts mehr gibt, und beide
  /// fielen beim Drucken auf die Betriebsanschrift zurück, ohne dass man
  /// sähe, warum. So ist es dieselbe Wirkung, nur sichtbar.
  Future<void> deleteSender(String id) async {
    final db = await database;
    await db.update('invoices', {'sender_id': null},
        where: 'sender_id = ?', whereArgs: [id]);
    await db.update('letters', {'sender_id': null},
        where: 'sender_id = ?', whereArgs: [id]);
    await db.delete('senders', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'senders', id: id);
  }

  /// Wie viele Belege diesen Absender tragen – Rechnungen, Angebote,
  /// Bestellungen und Briefe zusammen. Für die Rückfrage vor dem Löschen.
  Future<int> countDocumentsForSender(String id) async {
    final db = await database;
    final a = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM invoices WHERE sender_id = ?', [id]);
    final b = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM letters WHERE sender_id = ?', [id]);
    return ((a.first['n'] as int?) ?? 0) + ((b.first['n'] as int?) ?? 0);
  }

  // ============ PAYMENT REMINDER OPERATIONS ============

  /// Alle Stufen aller Rechnungen, die jüngste zuerst.
  ///
  /// Für die Liste und die Auswertung: Sie je Rechnung einzeln zu holen
  /// wäre ein Datenbankaufruf pro Zeile.
  Future<List<PaymentReminderModel>> getAllReminders() => readList(
        operation: 'getAllReminders',
        table: 'payment_reminders',
        query: (db) =>
            db.query('payment_reminders', orderBy: 'sent_at DESC'),
        build: PaymentReminderModel.fromMap,
      );

  Future<void> insertReminder(PaymentReminderModel mahnung) async {
    final db = await database;
    await db.insert('payment_reminders', mahnung.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'payment_reminders',
        id: mahnung.id);
  }

  Future<void> deleteReminder(String id) async {
    final db = await database;
    await db.delete('payment_reminders', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'payment_reminders', id: id);
  }

  // ============ LETTER OPERATIONS ============

  Future<List<LetterModel>> getAllLetters() => readList(
        operation: 'getAllLetters',
        table: 'letters',
        query: (db) => db.query('letters', orderBy: 'created_at DESC'),
        build: LetterModel.fromMap,
      );

  Future<LetterModel?> getLetter(String id) async {
    final db = await database;
    final result = await db.query('letters', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? LetterModel.fromMap(result.first) : null;
  }

  Future<void> insertLetter(LetterModel letter) async {
    final db = await database;
    await db.insert(
      'letters',
      letter.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'letters', id: letter.id);
  }

  Future<void> updateLetter(LetterModel letter) async {
    final db = await database;
    await db.update(
      'letters',
      letter.toMap(),
      where: 'id = ?',
      whereArgs: [letter.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'letters', id: letter.id);
  }

  Future<void> deleteLetter(String id) async {
    final db = await database;
    await db.delete('letters', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'letters', id: id);
  }

  Future<void> updateLetterStatus(String id, String status) async {
    final db = await database;
    await db.update(
      'letters',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ============ HIVE OPERATIONS (Imkerei) ============

  Future<List<HiveModel>> getAllHives() => readList(
        operation: 'getAllHives',
        table: 'hives',
        query: (db) => db.query('hives', orderBy: 'number ASC'),
        build: HiveModel.fromMap,
      );

  Future<HiveModel?> getHive(String id) async {
    final db = await database;
    final result = await db.query('hives', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? HiveModel.fromMap(result.first) : null;
  }

  Future<HiveModel?> getHiveByQrId(String qrId) async {
    final db = await database;
    final result =
        await db.query('hives', where: 'qr_id = ?', whereArgs: [qrId]);
    return result.isNotEmpty ? HiveModel.fromMap(result.first) : null;
  }

  Future<void> insertHive(HiveModel hive) async {
    final db = await database;
    await db.insert(
      'hives',
      hive.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'hives', id: hive.id);
  }

  Future<void> updateHive(HiveModel hive) async {
    final db = await database;
    await db.update(
      'hives',
      hive.toMap(),
      where: 'id = ?',
      whereArgs: [hive.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'hives', id: hive.id);
  }

  Future<void> deleteHive(String id) async {
    final db = await database;
    // Maßnahmen hängen am Volk und werden mitgelöscht (Fremdschlüssel sind
    // in sqflite standardmäßig nicht aktiv, deshalb explizit).
    await db.delete('hive_actions', where: 'hive_id = ?', whereArgs: [id]);
    // Die Ableger bleiben – nur ihre Spur zum Muttervolk wird geleert.
    // Ein Ableger ist ein Volk, das am Stand steht; dass seine Mutter
    // gelöscht wurde, ist kein Grund, ihn mitzunehmen. Ohne diese Zeile
    // zeigte er auf ein Volk, das es nicht mehr gibt.
    await db.update(
      'hives',
      {'mother_id': null},
      where: 'mother_id = ?',
      whereArgs: [id],
    );
    // Dasselbe für die Maßnahmen, die auf dieses Volk zeigen: Die Schwächung
    // am Spendervolk bleibt stehen — die Waben sind wirklich hinausgegangen
    // —, nur der Verweis auf den Ableger wird geleert.
    await db.update(
      'hive_actions',
      {'target_hive_id': null},
      where: 'target_hive_id = ?',
      whereArgs: [id],
    );
    await db.delete('hives', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'hives', id: id);
  }

  /// Die nächste freie Nummer **an diesem Stand**.
  ///
  /// Gezählt wird je Standort und Aufstellungsort zusammen: „Reihe 2" gibt
  /// es am Hausstand und am Feldweg, und beide Reihen fangen bei 1 an.
  /// Vorgeschlagen wird nur beim Anlegen – zieht ein Volk um, behält es
  /// seine Nummer, bis der Imker sie ändert.
  Future<int> getNextHiveNumber({String? location, String? position}) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT MAX(number) as max_num FROM hives '
        "WHERE LOWER(TRIM(COALESCE(location, ''))) = ? "
        "AND LOWER(TRIM(COALESCE(position, ''))) = ?",
        [
          (location ?? '').trim().toLowerCase(),
          (position ?? '').trim().toLowerCase(),
        ],
      );
      final current = result.first['max_num'] as int?;
      return (current ?? 0) + 1;
    } catch (e) {
      // Wie bei der Kundennummer: Die 1 ist am Stand längst vergeben, und
      // zwei Völker mit derselben Nummer sind am Stand nicht auseinander
      // zu halten. Also vermerken.
      noteReadFailure('getNextHiveNumber', 'hives', e);
      return 1;
    }
  }

  // ============ HIVE ACTION OPERATIONS (Maßnahmen) ============

  /// Maßnahmen eines Volkes, neueste zuerst.
  Future<List<HiveActionModel>> getHiveActions(String hiveId) => readList(
        operation: 'getHiveActions',
        table: 'hive_actions',
        query: (db) => db.query(
          'hive_actions',
          where: 'hive_id = ?',
          whereArgs: [hiveId],
          orderBy: 'date DESC, created_at DESC',
        ),
        build: HiveActionModel.fromMap,
      );

  /// Die Maßnahmen, aus denen dieses Volk entstanden ist – eine je
  /// Spendervolk, in der Reihenfolge, in der sie eingetragen wurden.
  ///
  /// Nichts wird doppelt geführt: Die Schwächung steht am Spendervolk, und
  /// wer wissen will, woraus ein Ableger kam, dreht dieselbe Spalte um.
  Future<List<HiveActionModel>> getNucleusDonors(String hiveId) => readList(
        operation: 'getNucleusDonors',
        table: 'hive_actions',
        query: (db) => db.query(
          'hive_actions',
          where: 'target_hive_id = ?',
          whereArgs: [hiveId],
          orderBy: 'created_at ASC',
        ),
        build: HiveActionModel.fromMap,
      );

  /// Alle Maßnahmen über alle Völker, neueste zuerst.
  Future<List<HiveActionModel>> getAllHiveActions({int? limit}) => readList(
        operation: 'getAllHiveActions',
        table: 'hive_actions',
        query: (db) => db.query(
          'hive_actions',
          orderBy: 'date DESC, created_at DESC',
          limit: limit,
        ),
        build: HiveActionModel.fromMap,
      );

  /// Jeweils jüngste Maßnahme je Volk – für die Völker-Übersicht.
  Future<Map<String, HiveActionModel>> getLatestActionPerHive() async {
    try {
      final db = await database;
      final result = await db.rawQuery('''
        SELECT a.* FROM hive_actions a
        JOIN (
          SELECT hive_id, MAX(date) AS max_date
          FROM hive_actions GROUP BY hive_id
        ) neueste
          ON a.hive_id = neueste.hive_id AND a.date = neueste.max_date
      ''');
      final map = <String, HiveActionModel>{};
      for (final row in result) {
        final action = HiveActionModel.fromMap(row);
        // Bei gleichem Datum gewinnt der zuletzt erfasste Eintrag.
        final vorhanden = map[action.hiveId];
        if (vorhanden == null ||
            action.createdAt.isAfter(vorhanden.createdAt)) {
          map[action.hiveId] = action;
        }
      }
      return map;
    } catch (e) {
      noteReadFailure('getLatestActionPerHive', 'hive_actions', e);
      return {};
    }
  }

  Future<HiveActionModel?> getHiveAction(String id) async {
    final db = await database;
    final result =
        await db.query('hive_actions', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? HiveActionModel.fromMap(result.first) : null;
  }

  Future<void> insertHiveAction(HiveActionModel action) async {
    final db = await database;
    await db.insert(
      'hive_actions',
      action.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'hive_actions', id: action.id);
  }

  /// Einen Ableger und die Schwächungen seiner Spendervölker in **einem**
  /// Zug schreiben.
  ///
  /// Zusammen, weil es zusammengehört: Ein Ableger ohne die Maßnahme am
  /// Spendervolk behauptet, es sei nichts weggenommen worden, und eine
  /// Maßnahme ohne Ableger zeigt auf ein Volk, das es nicht gibt. Geht etwas
  /// schief, steht hinterher nichts Halbes da.
  Future<void> insertNucleus(
    HiveModel nucleus,
    List<HiveActionModel> donorActions,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'hives',
        nucleus.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final action in donorActions) {
        await txn.insert(
          'hive_actions',
          action.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    FeedbackService.logDbOperation('INSERT', 'hives', id: nucleus.id);
    for (final action in donorActions) {
      FeedbackService.logDbOperation('INSERT', 'hive_actions', id: action.id);
    }
  }

  Future<void> updateHiveAction(HiveActionModel action) async {
    final db = await database;
    await db.update(
      'hive_actions',
      action.toMap(),
      where: 'id = ?',
      whereArgs: [action.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'hive_actions', id: action.id);
  }

  Future<void> deleteHiveAction(String id) async {
    final db = await database;
    await db.delete('hive_actions', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'hive_actions', id: id);
  }

  /// Anzahl Maßnahmen je Typ – Grundlage für Auswertungen.
  Future<Map<String, int>> countActionsByType() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT type, COUNT(*) AS anzahl FROM hive_actions GROUP BY type',
      );
      return {
        for (final r in result)
          r['type'] as String: (r['anzahl'] as num).toInt(),
      };
    } catch (e) {
      noteReadFailure('countActionsByType', 'hive_actions', e);
      return {};
    }
  }

  // ============ STOCK OPERATIONS (Lager) ============

  Future<List<StockItemModel>> getAllStockItems() => readList(
        operation: 'getAllStockItems',
        table: 'stock_items',
        query: (db) =>
            db.query('stock_items', orderBy: 'name COLLATE NOCASE ASC'),
        build: StockItemModel.fromMap,
      );

  Future<StockItemModel?> getStockItem(String id) async {
    final db = await database;
    final result =
        await db.query('stock_items', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? StockItemModel.fromMap(result.first) : null;
  }

  Future<void> insertStockItem(StockItemModel item) async {
    final db = await database;
    await db.insert(
      'stock_items',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'stock_items', id: item.id);
  }

  Future<void> updateStockItem(StockItemModel item) async {
    final db = await database;
    await db.update(
      'stock_items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'stock_items', id: item.id);
  }

  Future<void> deleteStockItem(String id) async {
    final db = await database;
    // Bewegungen und Orte hängen am Posten. Fremdschlüssel sind in sqflite
    // standardmäßig nicht aktiv, deshalb explizit löschen.
    await db.delete('stock_movements', where: 'item_id = ?', whereArgs: [id]);
    await db
        .delete('stock_item_places', where: 'item_id = ?', whereArgs: [id]);
    await db.delete('repairs', where: 'item_id = ?', whereArgs: [id]);
    await db.delete('stock_items', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'stock_items', id: id);
  }

  // ── Reparaturen ────────────────────────────────────────────────

  /// Alle Schäden, der jüngste zuerst – oder die eines Postens.
  ///
  /// Offen und erledigt kommen zusammen: Welche offen sind, entscheidet
  /// `RepairTally` an einer Stelle, und zwei Abfragen für dieselbe Frage
  /// wären zwei Stellen zum Vergessen.
  Future<List<RepairModel>> getRepairs({String? itemId}) => readList(
        operation: 'getRepairs',
        table: 'repairs',
        query: (db) => db.query(
          'repairs',
          where: itemId == null ? null : 'item_id = ?',
          whereArgs: itemId == null ? null : [itemId],
          orderBy: 'reported_at DESC, id',
        ),
        build: RepairModel.fromMap,
      );

  Future<void> insertRepair(RepairModel schaden) async {
    final db = await database;
    await db.insert('repairs', schaden.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'repairs', id: schaden.id);
  }

  Future<void> updateRepair(RepairModel schaden) async {
    final db = await database;
    await db.update('repairs', schaden.toMap(),
        where: 'id = ?', whereArgs: [schaden.id]);
    FeedbackService.logDbOperation('UPDATE', 'repairs', id: schaden.id);
  }

  Future<void> deleteRepair(String id) async {
    final db = await database;
    await db.delete('repairs', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'repairs', id: id);
  }

  // ── Die eigenen Schritte an den Gängen ─────────────────────────

  /// Alle eigenen Schritte in ihrer Reihenfolge – oder die eines Gangs,
  /// jeder mit seinem Material.
  ///
  /// Sortiert nach `position`, bei gleichem Wert nach Anlagezeit: So
  /// rutscht ein neuer Schritt ans Ende und nicht irgendwohin.
  ///
  /// Das Material kommt in **einem** Zug mit und nicht je Schritt einzeln:
  /// Bei zehn Schritten wären es sonst elf Abfragen für eine Liste.
  Future<List<BundleChore>> getBundleChores({String? bundleId}) async {
    final schritte = await readList(
      operation: 'getBundleChores',
      table: 'bundle_chores',
      query: (db) => db.query(
        'bundle_chores',
        where: bundleId == null ? null : 'bundle_id = ?',
        whereArgs: bundleId == null ? null : [bundleId],
        orderBy: 'position, created_at, id',
      ),
      build: BundleChore.fromMap,
    );
    if (schritte.isEmpty) return schritte;

    final posten = await getChoreItems();
    final jeSchritt = <String, List<ChoreItem>>{};
    for (final p in posten) {
      (jeSchritt[p.choreId] ??= []).add(p);
    }
    return [
      for (final s in schritte)
        s.copyWith(items: jeSchritt[s.id] ?? const <ChoreItem>[]),
    ];
  }

  /// Das Material aller eigenen Schritte, in ihrer Reihenfolge.
  Future<List<ChoreItem>> getChoreItems() => readList(
        operation: 'getChoreItems',
        table: 'bundle_chore_items',
        query: (db) => db.query(
          'bundle_chore_items',
          orderBy: 'position, name, id',
        ),
        build: ChoreItem.fromMap,
      );

  /// Setzt das Material eines Schritts auf genau [posten].
  ///
  /// Erst löschen, dann schreiben: Eine Zeile, die der Imker weggenommen
  /// hat, verschwindet damit auch, und es kann keine Dublette geben, wenn er
  /// zweimal speichert.
  Future<void> setChoreItems(String choreId, List<ChoreItem> posten) async {
    final db = await database;
    await db.delete('bundle_chore_items',
        where: 'chore_id = ?', whereArgs: [choreId]);
    for (final p in posten) {
      await db.insert('bundle_chore_items', p.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    FeedbackService.logDbOperation('UPDATE', 'bundle_chore_items',
        id: choreId);
  }

  Future<void> insertBundleChore(BundleChore schritt) async {
    final db = await database;
    await db.insert('bundle_chores', schritt.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'bundle_chores', id: schritt.id);
  }

  Future<void> updateBundleChore(BundleChore schritt) async {
    final db = await database;
    await db.update('bundle_chores', schritt.toMap(),
        where: 'id = ?', whereArgs: [schritt.id]);
    FeedbackService.logDbOperation('UPDATE', 'bundle_chores', id: schritt.id);
  }

  /// Löscht einen Schritt **mit seinen Haken und seinem Material**.
  ///
  /// Fremdschlüssel sind in dieser Datenbank aus, `ON DELETE CASCADE` würde
  /// nie feuern. Bliebe ein Haken stehen, zählte er bei einem später
  /// angelegten Schritt mit derselben Kennung wieder mit; bliebe das
  /// Material stehen, stünde es für immer auf der Packliste.
  Future<void> deleteBundleChore(String id) async {
    final db = await database;
    await db
        .delete('bundle_chore_marks', where: 'chore_id = ?', whereArgs: [id]);
    await db
        .delete('bundle_chore_items', where: 'chore_id = ?', whereArgs: [id]);
    await db.delete('bundle_chores', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'bundle_chores', id: id);
  }

  // ── Die Haken an der Packliste ─────────────────────────────────

  /// Alle Packlisten-Haken – über alle Gänge und alle Jahre.
  ///
  /// Unausgewertet, wie bei den eigenen Schritten: Erst der Stand sagt,
  /// welches Jahr gemeint ist. Im Vorlauf ist es der kommende Durchgang.
  Future<List<PackMark>> getPackMarks() => readList(
        operation: 'getPackMarks',
        table: 'pack_marks',
        query: (db) => db.query('pack_marks', orderBy: 'scope_id, item_key'),
        build: PackMark.fromMap,
      );

  Future<void> markPack(PackMark haken) async {
    final db = await database;
    await db.insert('pack_marks', haken.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'pack_marks', id: haken.id);
  }

  Future<void> unmarkPack(
      String scopeId, String itemKey, int seasonYear) async {
    final db = await database;
    await db.delete('pack_marks',
        where: 'scope_id = ? AND item_key = ? AND season_year = ?',
        whereArgs: [scopeId, itemKey, seasonYear]);
    FeedbackService.logDbOperation('DELETE', 'pack_marks', id: itemKey);
  }

  // ── Der Blühkalender ───────────────────────────────────────────

  /// Alle eingetragenen Blütezeiten.
  ///
  /// Sortiert nach Pflanze und Stand, damit der Eintrag ohne Stand (NULL)
  /// vor den Ständen steht: Er ist die Grundlage, die für alle gilt.
  Future<List<BloomSpan>> getBloomSpans() => readList(
        operation: 'getBloomSpans',
        table: 'bloom_spans',
        query: (db) => db.query(
          'bloom_spans',
          orderBy: 'plant, location IS NOT NULL, location, id',
        ),
        build: BloomSpan.fromMap,
      );

  Future<void> insertBloomSpan(BloomSpan zeitraum) async {
    final db = await database;
    await db.insert('bloom_spans', zeitraum.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'bloom_spans', id: zeitraum.id);
  }

  Future<void> updateBloomSpan(BloomSpan zeitraum) async {
    final db = await database;
    await db.update('bloom_spans', zeitraum.toMap(),
        where: 'id = ?', whereArgs: [zeitraum.id]);
    FeedbackService.logDbOperation('UPDATE', 'bloom_spans', id: zeitraum.id);
  }

  Future<void> deleteBloomSpan(String id) async {
    final db = await database;
    await db.delete('bloom_spans', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'bloom_spans', id: id);
  }

  /// Alle Beobachtungen, die neueste zuerst.
  Future<List<BloomSighting>> getBloomSightings() => readList(
        operation: 'getBloomSightings',
        table: 'bloom_sightings',
        query: (db) => db.query(
          'bloom_sightings',
          orderBy: 'seen_on DESC, id',
        ),
        build: BloomSighting.fromMap,
      );

  Future<void> insertBloomSighting(BloomSighting beobachtung) async {
    final db = await database;
    await db.insert('bloom_sightings', beobachtung.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'bloom_sightings',
        id: beobachtung.id);
  }

  Future<void> deleteBloomSighting(String id) async {
    final db = await database;
    await db.delete('bloom_sightings', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'bloom_sightings', id: id);
  }

  /// Eine Pflanze ganz aus dem Kalender nehmen: Zeiträume **und**
  /// Beobachtungen.
  ///
  /// Fremdschlüssel sind aus, `ON DELETE CASCADE` würde nie feuern. Bliebe
  /// eine Beobachtung stehen, stünde die Pflanze weiter im Kalender – nur
  /// ohne den Zeitraum, den er gerade gelöscht hat.
  Future<void> deleteBloomPlant(String plant) async {
    final db = await database;
    await db.delete('bloom_sightings', where: 'plant = ?', whereArgs: [plant]);
    await db.delete('bloom_spans', where: 'plant = ?', whereArgs: [plant]);
    // Beide Tabellen vermerken, sonst steht im Protokoll die halbe Wahrheit.
    FeedbackService.logDbOperation('DELETE', 'bloom_sightings', id: plant);
    FeedbackService.logDbOperation('DELETE', 'bloom_spans', id: plant);
  }

  /// Die Haken einer Saison – oder alle, wenn kein Jahr genannt ist.
  Future<List<BundleChoreMark>> getBundleChoreMarks({int? seasonYear}) =>
      readList(
        operation: 'getBundleChoreMarks',
        table: 'bundle_chore_marks',
        query: (db) => db.query(
          'bundle_chore_marks',
          where: seasonYear == null ? null : 'season_year = ?',
          whereArgs: seasonYear == null ? null : [seasonYear],
          orderBy: 'done_at, id',
        ),
        build: BundleChoreMark.fromMap,
      );

  /// Setzt den Haken für Schritt und Saison.
  ///
  /// `replace` auf die Eindeutigkeit von Schritt und Jahr: Zweimal abhaken
  /// bleibt ein Haken, nur das Datum wird neuer.
  Future<void> markBundleChore(BundleChoreMark haken) async {
    final db = await database;
    await db.insert('bundle_chore_marks', haken.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'bundle_chore_marks',
        id: haken.id);
  }

  /// Nimmt den Haken für Schritt und Saison zurück.
  Future<void> unmarkBundleChore(String choreId, int seasonYear) async {
    final db = await database;
    await db.delete('bundle_chore_marks',
        where: 'chore_id = ? AND season_year = ?',
        whereArgs: [choreId, seasonYear]);
    FeedbackService.logDbOperation('DELETE', 'bundle_chore_marks',
        id: '$choreId/$seasonYear');
  }

  // ── Die Orte eines Lagerpostens ────────────────────────────────

  /// Die Orte eines Postens in ihrer Reihenfolge, oder alle Zeilen, wenn
  /// kein Posten genannt ist.
  Future<List<StockItemPlaceModel>> getStockItemPlaces({String? itemId}) =>
      readList(
        operation: 'getStockItemPlaces',
        table: 'stock_item_places',
        query: (db) => db.query(
          'stock_item_places',
          where: itemId == null ? null : 'item_id = ?',
          whereArgs: itemId == null ? null : [itemId],
          orderBy: 'sort_order, place COLLATE NOCASE',
        ),
        build: StockItemPlaceModel.fromMap,
      );

  Future<void> insertStockItemPlace(StockItemPlaceModel zeile) async {
    final db = await database;
    await db.insert('stock_item_places', zeile.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'stock_item_places',
        id: zeile.id);
  }

  Future<void> updateStockItemPlace(StockItemPlaceModel zeile) async {
    final db = await database;
    await db.update('stock_item_places', zeile.toMap(),
        where: 'id = ?', whereArgs: [zeile.id]);
    FeedbackService.logDbOperation('UPDATE', 'stock_item_places',
        id: zeile.id);
  }

  /// Einen Ort vom Posten nehmen.
  ///
  /// Die **Buchungen bleiben stehen** und behalten ihren Ort: Dass im Mai
  /// 60 Gläser aus dem Keller gingen, bleibt wahr, auch wenn der Posten
  /// dort nicht mehr geführt wird. Liegt dort noch ein Bestand, zeigt das
  /// Lager ihn weiter — siehe `StockPlaceService.remove`, das genau das
  /// vorher prüft.
  Future<void> deleteStockItemPlace(String id) async {
    final db = await database;
    await db.delete('stock_item_places', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'stock_item_places', id: id);
  }

  /// Abfrage hinter [getStockBalances]. Als Konstante, damit ein Test
  /// genau die Abfrage prüft, die auch die App stellt.
  @visibleForTesting
  static const String stockBalancesSql =
      'SELECT item_id, SUM(quantity) AS bestand '
      'FROM stock_movements GROUP BY item_id';

  /// Bestand je Posten: die Summe aller Bewegungen.
  ///
  /// Posten ohne Bewegung fehlen in der Rückgabe – der Aufrufer behandelt
  /// einen fehlenden Eintrag als Bestand 0.
  Future<Map<String, double>> getStockBalances() async {
    try {
      final db = await database;
      final result = await db.rawQuery(stockBalancesSql);
      return {
        for (final r in result)
          r['item_id'] as String: (r['bestand'] as num?)?.toDouble() ?? 0,
      };
    } catch (e) {
      noteReadFailure('getStockBalances', 'stock_movements', e);
      return {};
    }
  }

  /// Abfrage hinter [getStockBalancesByPlace].
  ///
  /// Einfache Anführungszeichen um den leeren Text: In SQLite ist `""` ein
  /// Spaltenname, und die Abfrage bräche mit „no such column" ab.
  @visibleForTesting
  static const String stockPlaceBalancesSql =
      "SELECT item_id, LOWER(TRIM(COALESCE(place, ''))) AS ort, "
      'SUM(quantity) AS bestand FROM stock_movements '
      'GROUP BY item_id, ort';

  /// Bestand je Posten **und Ort**: die Summe der Buchungen eines Ortes.
  ///
  /// Der innere Schlüssel ist der Ortsname klein geschrieben; der **leere
  /// Text** steht für „ohne Ort" — Buchungen aus der Zeit vor Schema v28
  /// und solche, bei denen kein Ort angegeben wurde. Sie werden nicht auf
  /// einen Ort verteilt: eine erfundene Zuordnung wäre schlimmer als eine
  /// Zeile, die „ohne Ort" heißt und sich umlagern lässt.
  Future<Map<String, Map<String, double>>> getStockBalancesByPlace() async {
    try {
      final db = await database;
      final result = await db.rawQuery(stockPlaceBalancesSql);
      final je = <String, Map<String, double>>{};
      for (final r in result) {
        final posten = r['item_id'] as String;
        final ort = (r['ort'] as String?) ?? '';
        final menge = (r['bestand'] as num?)?.toDouble() ?? 0;
        (je[posten] ??= <String, double>{})[ort] = menge;
      }
      return je;
    } catch (e) {
      noteReadFailure('getStockBalancesByPlace', 'stock_movements', e);
      return {};
    }
  }

  /// Die beiden Hälften einer Umlagerung löschen.
  ///
  /// Zusammen, nicht einzeln: Eine Umlagerung hat den Gesamtbestand nicht
  /// verändert, und wenn sie zurückgeht, soll er sich auch nicht ändern.
  Future<void> deleteStockMovementsForTransfer(String transferId) async {
    final db = await database;
    await db.delete('stock_movements',
        where: 'transfer_id = ?', whereArgs: [transferId]);
    FeedbackService.logDbOperation('DELETE', 'stock_movements',
        id: transferId);
  }

  /// Bewegungen eines Postens, neueste zuerst.
  Future<List<StockMovementModel>> getStockMovements(String itemId,
      {int? limit}) => readList(
        operation: 'getStockMovements',
        table: 'stock_movements',
        query: (db) => db.query(
          'stock_movements',
          where: 'item_id = ?',
          whereArgs: [itemId],
          orderBy: 'date DESC, created_at DESC',
          limit: limit,
        ),
        build: StockMovementModel.fromMap,
      );

  /// Alle Abgänge, die als Verbrauch gelten – für die Hochrechnung.
  ///
  /// Die Auswahl der Gründe steht in `SupplyForecast.consumptionReasons`
  /// und wird hier **übergeben**, nicht zum zweiten Mal hingeschrieben.
  /// Gefiltert wird in der Abfrage und nicht nachträglich: Über die Jahre
  /// hat ein Betrieb Zehntausende Buchungen, und für eine Einkaufsliste
  /// braucht niemand die Verkäufe.
  Future<List<StockMovementModel>> getConsumptionMovements(
      List<String> reasons) {
    if (reasons.isEmpty) return Future.value(const []);
    final platzhalter = List.filled(reasons.length, '?').join(', ');
    return readList(
      operation: 'getConsumptionMovements',
      table: 'stock_movements',
      query: (db) => db.query(
        'stock_movements',
        where: 'reason IN ($platzhalter) AND quantity < 0',
        whereArgs: reasons,
        orderBy: 'date DESC',
      ),
      build: StockMovementModel.fromMap,
    );
  }

  Future<void> insertStockMovement(StockMovementModel movement) async {
    final db = await database;
    await db.insert(
      'stock_movements',
      movement.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'stock_movements',
        id: movement.id);
  }

  /// Mehrere Buchungen in **einem** Schritt schreiben – entweder alle oder
  /// keine.
  ///
  /// Für die Umlagerung: ihre beiden Hälften halten den Gesamtbestand nur
  /// zusammen gleich. Bliebe nach einem Fehler der Abgang allein stehen,
  /// wäre Material verschwunden, das noch im Regal liegt.
  Future<void> insertStockMovements(List<StockMovementModel> movements) async {
    if (movements.isEmpty) return;
    final db = await database;
    await db.transaction((txn) async {
      for (final movement in movements) {
        await txn.insert(
          'stock_movements',
          movement.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    for (final movement in movements) {
      FeedbackService.logDbOperation('INSERT', 'stock_movements',
          id: movement.id);
    }
  }

  Future<void> deleteStockMovement(String id) async {
    final db = await database;
    await db.delete('stock_movements', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'stock_movements', id: id);
  }

  /// Bewegungen einer Maßnahme – damit eine geänderte oder gelöschte
  /// Maßnahme ihre Buchung nicht im Lager zurücklässt.
  Future<List<StockMovementModel>> getStockMovementsForAction(
      String hiveActionId) => readList(
        operation: 'getStockMovementsForAction',
        table: 'stock_movements',
        query: (db) => db.query(
          'stock_movements',
          where: 'hive_action_id = ?',
          whereArgs: [hiveActionId],
        ),
        build: StockMovementModel.fromMap,
      );

  Future<void> deleteStockMovementsForAction(String hiveActionId) async {
    final db = await database;
    await db.delete('stock_movements',
        where: 'hive_action_id = ?', whereArgs: [hiveActionId]);
  }

  /// Bewegungen, die zu einer Rechnung gehören. Grundlage dafür, dass eine
  /// zweimal gespeicherte Rechnung den Bestand nicht zweimal mindert.
  Future<List<StockMovementModel>> getStockMovementsForInvoice(
      String invoiceId) => readList(
        operation: 'getStockMovementsForInvoice',
        table: 'stock_movements',
        query: (db) => db.query(
          'stock_movements',
          where: 'invoice_id = ?',
          whereArgs: [invoiceId],
        ),
        build: StockMovementModel.fromMap,
      );

  /// Die Lagerzeilen eines ohne Rechnung abgehakten Merkzettels.
  ///
  /// Zwilling von [getStockMovementsForInvoice]: Der Direktverkauf hat
  /// keinen Beleg, auf den die Buchung zeigen könnte – sie zeigt auf die
  /// Bestellung.
  Future<List<StockMovementModel>> getStockMovementsForOrder(
      String orderId) => readList(
        operation: 'getStockMovementsForOrder',
        table: 'stock_movements',
        query: (db) => db.query(
          'stock_movements',
          where: 'order_id = ?',
          whereArgs: [orderId],
        ),
        build: StockMovementModel.fromMap,
      );

  /// Die Lagerzeilen einer Abfüllung – nur die, die ihre Kennung tragen.
  ///
  /// Zeilen aus der Zeit vor Schema v18 haben keine; die sucht `HoneyService`
  /// über Notiz und Datum und legt sie dem Imker zur Bestätigung vor.
  Future<List<StockMovementModel>> getStockMovementsForHoneyEvent(
      String honeyEventId) => readList(
        operation: 'getStockMovementsForHoneyEvent',
        table: 'stock_movements',
        query: (db) => db.query(
          'stock_movements',
          where: 'honey_event_id = ?',
          whereArgs: [honeyEventId],
          orderBy: 'created_at',
        ),
        build: StockMovementModel.fromMap,
      );

  /// Lagerzeilen ohne Verknüpfung, die nach Notiz und Datum zu einer
  /// Abfüllung passen könnten.
  ///
  /// Für die Zeit vor Schema v18, in der nur die Notiz „abgefüllt SO-26-042"
  /// an der Zeile stand. Gefunden heißt hier **vermutet**: Der Aufrufer legt
  /// sie dem Imker vor, bevor etwas zurückgedreht wird.
  Future<List<StockMovementModel>> findUnlinkedHoneyMovements({
    required List<String> notes,
    required DateTime date,
  }) async {
    if (notes.isEmpty) return [];
    final tag = date.toIso8601String().substring(0, 10);
    final platzhalter = List.filled(notes.length, '?').join(', ');
    return readList(
      operation: 'findUnlinkedHoneyMovements',
      table: 'stock_movements',
      query: (db) => db.query(
        'stock_movements',
        where: 'honey_event_id IS NULL AND note IN ($platzhalter) '
            'AND date LIKE ?',
        whereArgs: [...notes, '$tag%'],
        orderBy: 'created_at',
      ),
      build: StockMovementModel.fromMap,
    );
  }

  Future<void> deleteStockMovementsForInvoice(String invoiceId) async {
    final db = await database;
    await db.delete('stock_movements',
        where: 'invoice_id = ?', whereArgs: [invoiceId]);
  }

  /// Die Buchungen eines Merkzettels löschen – wenn der Haken „ohne
  /// Rechnung erledigt" wieder weggeht, kommen die Gläser zurück.
  Future<void> deleteStockMovementsForOrder(String orderId) async {
    final db = await database;
    await db.delete('stock_movements',
        where: 'order_id = ?', whereArgs: [orderId]);
  }

  /// Die Posten eines Einkaufs. Grundlage dafür, dass ein zweimal
  /// gespeicherter Einkauf den Bestand nicht zweimal erhöht.
  Future<List<StockMovementModel>> getStockMovementsForPurchase(
      String purchaseId) => readList(
        operation: 'getStockMovementsForPurchase',
        table: 'stock_movements',
        query: (db) => db.query(
          'stock_movements',
          where: 'purchase_id = ?',
          whereArgs: [purchaseId],
          orderBy: 'created_at',
        ),
        build: StockMovementModel.fromMap,
      );

  Future<void> deleteStockMovementsForPurchase(String purchaseId) async {
    final db = await database;
    await db.delete('stock_movements',
        where: 'purchase_id = ?', whereArgs: [purchaseId]);
  }

  // ============ PURCHASE OPERATIONS (Einkäufe) ============

  /// Alle Einkäufe, der neueste zuerst.
  Future<List<PurchaseModel>> getAllPurchases() => readList(
        operation: 'getAllPurchases',
        table: 'purchases',
        query: (db) =>
            db.query('purchases', orderBy: 'date DESC, created_at DESC'),
        build: PurchaseModel.fromMap,
      );

  Future<PurchaseModel?> getPurchase(String id) async {
    final db = await database;
    final result = await db.query('purchases', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? PurchaseModel.fromMap(result.first) : null;
  }

  Future<void> insertPurchase(PurchaseModel purchase) async {
    final db = await database;
    await db.insert(
      'purchases',
      purchase.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'purchases', id: purchase.id);
  }

  Future<void> updatePurchase(PurchaseModel purchase) async {
    final db = await database;
    await db.update(
      'purchases',
      purchase.toMap(),
      where: 'id = ?',
      whereArgs: [purchase.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'purchases', id: purchase.id);
  }

  /// Löscht den Einkauf **und seine Lagerbuchungen**.
  ///
  /// Die Buchungen gehören zum Einkauf, nicht zum Lager: bliebe eine
  /// zurück, zeigte das Lager einen Zugang ohne Beleg und ohne Weg, ihn
  /// loszuwerden – `isLinked` sperrt das Löschen am Posten ja gerade.
  /// Die zugekauften Eimer dagegen **bleiben**: Der Honig steht im Keller,
  /// auch wenn der Beleg weg ist. Sie verlieren nur ihre Spur zur
  /// Lieferung, wie ein Ableger sein Muttervolk verliert.
  Future<void> deletePurchase(String id) async {
    final db = await database;
    await deleteStockMovementsForPurchase(id);
    await db.update('honey_buckets', {'purchase_id': null},
        where: 'purchase_id = ?', whereArgs: [id]);
    await db.delete('purchases', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'purchases', id: id);
  }

  /// Die Eimer, die aus dieser Lieferung entstanden sind – der zuerst
  /// angelegte zuerst, damit die Codes in der Reihenfolge stehen, in der
  /// sie vergeben wurden.
  Future<List<HoneyBucketModel>> getHoneyBucketsForPurchase(String id) =>
      readList(
        operation: 'getHoneyBucketsForPurchase',
        table: 'honey_buckets',
        query: (db) => db.query('honey_buckets',
            where: 'purchase_id = ?', whereArgs: [id], orderBy: 'number ASC'),
        build: HoneyBucketModel.fromMap,
      );

  // ============ ORDER OPERATIONS (Bestellungen als Merkzettel) ============

  /// Alle Merkzettel. Sortiert wird nicht hier, sondern in
  /// [OrderService.sorted]: die Reihenfolge hängt am Termin und daran, ob
  /// schon eine Rechnung dazu existiert – und das weiß die Tabelle nicht.
  Future<List<OrderModel>> getAllOrders() => readList(
        operation: 'getAllOrders',
        table: 'orders',
        query: (db) => db.query('orders', orderBy: 'created_at DESC'),
        build: OrderModel.fromMap,
      );

  Future<OrderModel?> getOrder(String id) async {
    final db = await database;
    final reihen = await db.query('orders', where: 'id = ?', whereArgs: [id]);
    return reihen.isNotEmpty ? OrderModel.fromMap(reihen.first) : null;
  }

  Future<void> insertOrder(OrderModel order) async {
    final db = await database;
    await db.insert(
      'orders',
      order.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'orders', id: order.id);
  }

  Future<void> updateOrder(OrderModel order) async {
    final db = await database;
    await db.update(
      'orders',
      order.toMap(),
      where: 'id = ?',
      whereArgs: [order.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'orders', id: order.id);
  }

  /// Löscht den Merkzettel **und seine Zeilen**.
  ///
  /// Die Zeilen von Hand, nicht nur über `ON DELETE CASCADE`: das greift in
  /// SQLite erst, wenn `PRAGMA foreign_keys = ON` gesetzt ist, und das
  /// hängt an der Verbindung, nicht am Schema. Bliebe eine Zeile zurück,
  /// stünde sie für immer ohne Merkzettel da.
  Future<void> deleteOrder(String id) async {
    final db = await database;
    await db.delete('order_items', where: 'order_id = ?', whereArgs: [id]);
    await db.delete('orders', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'orders', id: id);
  }

  /// Die Zeilen eines Merkzettels, in der Reihenfolge, in der sie
  /// aufgeschrieben wurden.
  Future<List<OrderItemModel>> getOrderItems(String orderId) async {
    final db = await database;
    final reihen = await db.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: 'sort_order, created_at',
    );
    return reihen.map((m) => OrderItemModel.fromMap(m)).toList();
  }

  /// Alle Zeilen aller Merkzettel – für die Liste, die zu jedem die
  /// Zusammenfassung zeigt. Eine Abfrage statt einer je Karte.
  Future<List<OrderItemModel>> getAllOrderItems() => readList(
        operation: 'getAllOrderItems',
        table: 'order_items',
        query: (db) => db.query('order_items', orderBy: 'order_id, sort_order'),
        build: OrderItemModel.fromMap,
      );

  /// Setzt die Zeilen eines Merkzettels neu: erst weg, dann hin.
  ///
  /// Dasselbe Vorgehen wie bei der Abfüll-Vorgabe. Einzelne Zeilen
  /// abzugleichen wäre aufwändiger und hätte keinen Gewinn – gelöschte,
  /// geänderte und neue Zeilen kommen beim Speichern gemeinsam an.
  Future<void> replaceOrderItems(
      String orderId, List<OrderItemModel> zeilen) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('order_items', where: 'order_id = ?', whereArgs: [orderId]);
      for (var i = 0; i < zeilen.length; i++) {
        await txn.insert(
          'order_items',
          zeilen[i].copyWith(orderId: orderId, sortOrder: i).toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    FeedbackService.logDbOperation('REPLACE', 'order_items', id: orderId);
  }

  // ============ BOOKING RULES (Buchungsregeln) ============

  /// Alle Zeilen aller Handlungen, nach Handlung, Größe und Reihenfolge.
  Future<List<BookingRuleModel>> getAllBookingRules() => readList(
        operation: 'getAllBookingRules',
        table: 'booking_rules',
        query: (db) => db.query('booking_rules',
            orderBy: 'action, scope_size_g, sort_order'),
        build: BookingRuleModel.fromMap,
      );

  /// Die Zeilen einer Handlung – mit [sizeG] nur die, die für diese Größe
  /// gelten.
  ///
  /// „Gelten" heißt: die Zeilen **dieser** Größe und die ohne Größe. Eine
  /// Zeile ohne Größe gilt für jede, und genau das macht sie zum Weg,
  /// etwas einmal festzulegen statt je Größe. Ohne [sizeG] kommt alles,
  /// was zur Handlung gehört – das braucht der Regel-Bildschirm.
  Future<List<BookingRuleModel>> getBookingRules(String action,
      {int? sizeG}) => readList(
        operation: 'getBookingRules',
        table: 'booking_rules',
        query: (db) => db.query(
          'booking_rules',
          where: sizeG == null
              ? 'action = ?'
              : 'action = ? AND (scope_size_g IS NULL OR scope_size_g = ?)',
          whereArgs: sizeG == null ? [action] : [action, sizeG],
          orderBy: 'sort_order',
        ),
        build: BookingRuleModel.fromMap,
      );

  /// Die Zeilen einer Handlung in **einem** Größen-Abschnitt ersetzen –
  /// alte weg, neue hinein. [scopeSizeG] `null` meint den Abschnitt „gilt
  /// für jede Größe".
  ///
  /// Ersetzen und nicht zusammenführen: der Bildschirm zeigt eine Karte je
  /// Abschnitt und speichert sie als Ganzes. Eine gelöschte Zeile bliebe
  /// sonst stehen und ginge beim nächsten Mal weiter ab.
  ///
  /// Dass nur **ein** Abschnitt angefasst wird, ist der Grund für das
  /// `IS NULL` unten: mit `scope_size_g = ?` und `null` löscht SQLite
  /// nichts, und die alten Zeilen stünden danach neben den neuen.
  Future<void> replaceBookingRules(
    String action,
    int? scopeSizeG,
    List<BookingRuleModel> rules,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'booking_rules',
        where: scopeSizeG == null
            ? 'action = ? AND scope_size_g IS NULL'
            : 'action = ? AND scope_size_g = ?',
        whereArgs: scopeSizeG == null ? [action] : [action, scopeSizeG],
      );
      for (var i = 0; i < rules.length; i++) {
        await txn.insert(
          'booking_rules',
          rules[i]
              .copyWith(
                action: action,
                scopeSizeG: scopeSizeG,
                clearScopeSizeG: scopeSizeG == null,
                sortOrder: i,
              )
              .toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    FeedbackService.logUserAction('Buchungsregeln gespeichert', context: {
      'handlung': action,
      'groesse': scopeSizeG == null ? 'alle' : '$scopeSizeG g',
      'zeilen': rules.length.toString(),
    });
  }

  // ============ HONEY BUCKET OPERATIONS (Eimer) ============

  /// Alle Eimer, neueste Ernte zuerst.
  Future<List<HoneyBucketModel>> getAllHoneyBuckets() => readList(
        operation: 'getAllHoneyBuckets',
        table: 'honey_buckets',
        query: (db) => db.query('honey_buckets',
            orderBy: 'harvest_date DESC, number DESC'),
        build: HoneyBucketModel.fromMap,
      );

  Future<HoneyBucketModel?> getHoneyBucket(String id) async {
    final db = await database;
    final result =
        await db.query('honey_buckets', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? HoneyBucketModel.fromMap(result.first) : null;
  }

  /// Eimer über den Code, der auf ihm steht – z.B. 'SO-042'.
  Future<HoneyBucketModel?> getHoneyBucketByCode(String code) async {
    final db = await database;
    final result =
        await db.query('honey_buckets', where: 'code = ?', whereArgs: [code]);
    return result.isNotEmpty ? HoneyBucketModel.fromMap(result.first) : null;
  }

  Future<void> insertHoneyBucket(HoneyBucketModel bucket) async {
    final db = await database;
    await db.insert(
      'honey_buckets',
      bucket.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'honey_buckets', id: bucket.id);
  }

  Future<void> updateHoneyBucket(HoneyBucketModel bucket) async {
    final db = await database;
    await db.update(
      'honey_buckets',
      bucket.toMap(),
      where: 'id = ?',
      whereArgs: [bucket.id],
    );
    FeedbackService.logDbOperation('UPDATE', 'honey_buckets', id: bucket.id);
  }

  Future<void> deleteHoneyBucket(String id) async {
    final db = await database;
    // Verlauf und Uhren hängen am Eimer. Fremdschlüssel sind in sqflite
    // standardmäßig nicht aktiv, deshalb explizit löschen.
    await db
        .delete('honey_bucket_events', where: 'bucket_id = ?', whereArgs: [id]);
    await db.delete('bucket_timers', where: 'bucket_id = ?', whereArgs: [id]);
    await db.delete('honey_buckets', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'honey_buckets', id: id);
  }

  /// Höchste bisher vergebene Eimernummer. 0, wenn es keine gibt.
  ///
  /// Die Nummer ist global laufend, nicht je Sorte: Dadurch genügen die
  /// drei Ziffern zur Identifikation, auch wenn das Sortenkürzel auf dem
  /// Eimer verwischt ist.
  Future<int> getHighestBucketNumber() async {
    try {
      final db = await database;
      final result = await db
          .rawQuery('SELECT MAX(number) AS max_num FROM honey_buckets');
      return (result.first['max_num'] as num?)?.toInt() ?? 0;
    } catch (e) {
      // 0 heißt „noch kein Eimer", und der nächste bekäme die 1 — die auf
      // einem Eimer im Keller schon steht. Darum vermerken.
      noteReadFailure('getHighestBucketNumber', 'honey_buckets', e);
      return 0;
    }
  }

  /// Alle vergebenen Codes – Grundlage für den Abgleich einer Kamera-Lesung.
  Future<List<String>> getAllBucketCodes() async {
    final zeilen = await readList<String>(
      operation: 'getAllBucketCodes',
      table: 'honey_buckets',
      query: (db) => db.query('honey_buckets', columns: ['code']),
      build: (r) => (r['code'] as String?) ?? '',
    );
    return zeilen.where((c) => c.isNotEmpty).toList();
  }

  /// Verlauf eines Eimers, neuestes Ereignis zuerst.
  /// Alle Verlaufszeilen bestimmter Arten, über alle Eimer hinweg.
  ///
  /// Für die Wärmeschrank-Uhren beim Start: eine Abfrage statt einer je
  /// Eimer.
  Future<List<HoneyBucketEventModel>> getHoneyEventsOfKinds(
      List<String> kinds) async {
    if (kinds.isEmpty) return const [];
    final platzhalter = List.filled(kinds.length, '?').join(', ');
    return readList(
      operation: 'getHoneyEventsOfKinds',
      table: 'honey_bucket_events',
      query: (db) => db.query(
        'honey_bucket_events',
        where: 'kind IN ($platzhalter)',
        whereArgs: kinds,
        orderBy: 'date DESC, created_at DESC',
      ),
      build: HoneyBucketEventModel.fromMap,
    );
  }

  Future<List<HoneyBucketEventModel>> getHoneyEvents(String bucketId) =>
      readList(
        operation: 'getHoneyEvents',
        table: 'honey_bucket_events',
        query: (db) => db.query(
          'honey_bucket_events',
          where: 'bucket_id = ?',
          whereArgs: [bucketId],
          orderBy: 'date DESC, created_at DESC',
        ),
        build: HoneyBucketEventModel.fromMap,
      );

  /// Abfrage hinter [getBottledKgPerBucket] und
  /// [getWithdrawnKgPerBucket]. Erwartet die Ereignisart als Parameter: Beide
  /// Wege nehmen Honig aus dem Eimer und schreiben dieselbe Spalte, nur zählt
  /// der eine Gläser und der andere nicht. Als Konstante, damit ein Test
  /// dieselbe Abfrage prüft.
  @visibleForTesting
  static const String bottledKgSql =
      'SELECT bucket_id, SUM(removed_kg) AS entnommen '
      'FROM honey_bucket_events WHERE kind = ? GROUP BY bucket_id';

  /// Abgefüllte Menge je Eimer. Eimer ohne Abfüllung fehlen in der Rückgabe –
  /// der Aufrufer behandelt einen fehlenden Eintrag als 0.
  Future<Map<String, double>> getBottledKgPerBucket() =>
      _removedKgPerBucket(HoneyEventKinds.bottling);

  /// Ohne Gläser entnommene Menge je Eimer – Met, Fassware, Futterhonig.
  ///
  /// Getrennt von der Abfüllung, damit die Statistik „abgefüllt" nicht Honig
  /// zählt, der nie in ein Glas kam.
  Future<Map<String, double>> getWithdrawnKgPerBucket() =>
      _removedKgPerBucket(HoneyEventKinds.withdrawal);

  /// Rest je Eimer: Tara und Rückstellprobe – Honig, der nie Ware war.
  ///
  /// Dritte eigene Art aus demselben Grund wie die zweite: „abgefüllt" soll
  /// zählen, was in Gläsern steht, und „entnommen", was als Met oder Futter
  /// wegging. Der Rest ist keines von beiden.
  Future<Map<String, double>> getRemainderKgPerBucket() =>
      _removedKgPerBucket(HoneyEventKinds.remainder);

  Future<Map<String, double>> _removedKgPerBucket(String kind) async {
    try {
      final db = await database;
      final result = await db.rawQuery(bottledKgSql, [kind]);
      return {
        for (final r in result)
          r['bucket_id'] as String:
              (r['entnommen'] as num?)?.toDouble() ?? 0,
      };
    } catch (e) {
      noteReadFailure('_removedKgPerBucket($kind)', 'honey_bucket_events', e);
      return {};
    }
  }

  Future<void> insertHoneyEvent(HoneyBucketEventModel event) async {
    final db = await database;
    await db.insert(
      'honey_bucket_events',
      event.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    FeedbackService.logDbOperation('INSERT', 'honey_bucket_events',
        id: event.id);
  }

  Future<void> deleteHoneyEvent(String id) async {
    final db = await database;
    await db.delete('honey_bucket_events', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'honey_bucket_events', id: id);
  }

  // ============ SCAN CODE OPERATIONS (gelernte Codes) ============

  /// Den gelernten Code zu einem Wert — oder null.
  Future<ScanCodeModel?> getScanCode(String value) async {
    final db = await database;
    final reihen =
        await db.query('scan_codes', where: 'value = ?', whereArgs: [value]);
    return reihen.isEmpty ? null : ScanCodeModel.fromMap(reihen.first);
  }

  /// Alle Codes, die auf ein Ziel zeigen.
  ///
  /// Dafür steht am Eimer, am Volk und am Ort, **welche** Aufkleber und
  /// Chips dorthin führen — und was ein „Verknüpfung lösen" betrifft.
  Future<List<ScanCodeModel>> getScanCodesForTarget(
      String kind, String target) async {
    final db = await database;
    final reihen = await db.query('scan_codes',
        where: 'kind = ? AND target = ?',
        whereArgs: [kind, target],
        orderBy: 'created_at');
    return reihen.map(ScanCodeModel.fromMap).toList();
  }

  /// Alle Codes einer Art — für die Aufkleber-Seite.
  ///
  /// Dort steht, welche Aufkleber es überhaupt gibt, samt ihrer Rolle. Ohne
  /// diese Liste käme man an das Blatt eines Ortes nur über einen Scan, und
  /// an das erste Etikett gar nicht: Wer noch keinen Aufkleber hat, kann
  /// keinen scannen.
  Future<List<ScanCodeModel>> getScanCodesByKind(String kind) async {
    final db = await database;
    final reihen = await db.query('scan_codes',
        where: 'kind = ?', whereArgs: [kind], orderBy: 'target, created_at');
    return reihen.map(ScanCodeModel.fromMap).toList();
  }

  /// Einen Code lernen. Ein zweites Lernen desselben Werts **ersetzt** die
  /// alte Zuordnung — `value` ist eindeutig, und `replace` heißt genau das.
  Future<void> upsertScanCode(ScanCodeModel code) async {
    final db = await database;
    await db.insert('scan_codes', code.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('UPSERT', 'scan_codes', id: code.id);
  }

  /// Die Verknüpfung eines Codes lösen.
  Future<void> deleteScanCode(String value) async {
    final db = await database;
    await db.delete('scan_codes', where: 'value = ?', whereArgs: [value]);
    FeedbackService.logDbOperation('DELETE', 'scan_codes', id: value);
  }

  // ============ BUCKET TIMER OPERATIONS (Uhren am Eimer) ============

  /// Die Uhren eines Eimers, die zuletzt gestartete zuerst.
  Future<List<BucketTimerModel>> getBucketTimers(String bucketId,
      {bool onlyRunning = false}) async {
    final db = await database;
    final reihen = await db.query(
      'bucket_timers',
      where:
          onlyRunning ? 'bucket_id = ? AND done_at IS NULL' : 'bucket_id = ?',
      whereArgs: [bucketId],
      orderBy: 'started_at DESC',
    );
    return reihen.map(BucketTimerModel.fromMap).toList();
  }

  /// Alle laufenden Uhren – beim Start der App gebraucht, um die Weckzeiten
  /// wieder anzumelden. Ein Neustart des Handys löscht die Weckzeiten, nicht
  /// die Uhren.
  Future<List<BucketTimerModel>> getRunningBucketTimers() async {
    final db = await database;
    final reihen = await db.query('bucket_timers',
        where: 'done_at IS NULL', orderBy: 'started_at');
    return reihen.map(BucketTimerModel.fromMap).toList();
  }

  /// Die zuletzt gestartete Uhr mit dieser Beschriftung an einem Eimer
  /// derselben Größe – null, wenn es noch keine gab.
  ///
  /// Daraus kommt der Vorschlag für den nächsten Lauf. **Gespeichert wird
  /// dafür nichts.** Eine Einstellung „Melitherm-Intervall" wäre eine zweite
  /// Wahrheit neben den Läufen, die ohnehin dastehen, und müsste gepflegt
  /// werden, während die Läufe von selbst mitwachsen.
  ///
  /// Die Größe trennt: ein 25er braucht länger als ein 12,5er. Eimer **ohne**
  /// Größenangabe bilden ihre eigene Gruppe, denn eine geratene Größe wäre
  /// ein geratener Vorschlag.
  Future<BucketTimerModel?> getLastBucketTimerLabelled(
    String label, {
    double? sizeKg,
  }) async {
    final db = await database;
    final reihen = await db.rawQuery(
      'SELECT t.* FROM bucket_timers t '
      'JOIN honey_buckets b ON b.id = t.bucket_id '
      'WHERE t.label = ? AND '
      '${sizeKg == null ? 'b.bucket_size_kg IS NULL' : 'b.bucket_size_kg = ?'} '
      'ORDER BY t.started_at DESC LIMIT 1',
      [label, ?sizeKg],
    );
    return reihen.isEmpty ? null : BucketTimerModel.fromMap(reihen.first);
  }

  Future<void> insertBucketTimer(BucketTimerModel timer) async {
    final db = await database;
    await db.insert('bucket_timers', timer.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    FeedbackService.logDbOperation('INSERT', 'bucket_timers', id: timer.id);
  }

  /// Eine Uhr abschließen. Zweimal abschließen ändert nichts mehr – die
  /// erste Zeit bleibt stehen, denn sie ist die wahre.
  Future<void> finishBucketTimer(String id, DateTime at) async {
    final db = await database;
    await db.update(
      'bucket_timers',
      {'done_at': at.toIso8601String()},
      where: 'id = ? AND done_at IS NULL',
      whereArgs: [id],
    );
    FeedbackService.logDbOperation('UPDATE', 'bucket_timers', id: id);
  }

  /// Alle laufenden Uhren eines Eimers abschließen – kommt er aus dem
  /// Schrank, ist keine davon noch gemeint.
  Future<void> finishBucketTimersOf(String bucketId, DateTime at) async {
    final db = await database;
    await db.update(
      'bucket_timers',
      {'done_at': at.toIso8601String()},
      where: 'bucket_id = ? AND done_at IS NULL',
      whereArgs: [bucketId],
    );
    FeedbackService.logDbOperation('UPDATE', 'bucket_timers', id: bucketId);
  }

  // ============ CASH ENTRY OPERATIONS ============

  /// Alle Einnahmen ohne Rechnung, die jüngste zuerst.
  Future<List<CashEntryModel>> getAllCashEntries() => readList(
        operation: 'getAllCashEntries',
        table: 'cash_entries',
        query: (db) => db.query('cash_entries', orderBy: 'date DESC'),
        build: CashEntryModel.fromMap,
      );

  Future<void> insertCashEntry(CashEntryModel eintrag) async {
    final db = await database;
    await db.insert('cash_entries', eintrag.toMap());
    FeedbackService.logDbOperation('INSERT', 'cash_entries', id: eintrag.id);
  }

  Future<void> updateCashEntry(CashEntryModel eintrag) async {
    final db = await database;
    await db.update('cash_entries', eintrag.toMap(),
        where: 'id = ?', whereArgs: [eintrag.id]);
    FeedbackService.logDbOperation('UPDATE', 'cash_entries', id: eintrag.id);
  }

  Future<void> deleteCashEntry(String id) async {
    final db = await database;
    await db.delete('cash_entries', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'cash_entries', id: id);
  }

  // ============ STORED FILE OPERATIONS ============

  /// Alle hinterlegten Dateien, die jüngste zuerst.
  Future<List<StoredFileModel>> getAllStoredFiles() => readList(
        operation: 'getAllStoredFiles',
        table: 'stored_files',
        query: (db) => db.query('stored_files', orderBy: 'created_at DESC'),
        build: StoredFileModel.fromMap,
      );

  Future<void> insertStoredFile(StoredFileModel datei) async {
    final db = await database;
    await db.insert('stored_files', datei.toMap());
    FeedbackService.logDbOperation('INSERT', 'stored_files', id: datei.id);
  }

  Future<void> updateStoredFile(StoredFileModel datei) async {
    final db = await database;
    await db.update('stored_files', datei.toMap(),
        where: 'id = ?', whereArgs: [datei.id]);
    FeedbackService.logDbOperation('UPDATE', 'stored_files', id: datei.id);
  }

  Future<void> deleteStoredFile(String id) async {
    final db = await database;
    await db.delete('stored_files', where: 'id = ?', whereArgs: [id]);
    FeedbackService.logDbOperation('DELETE', 'stored_files', id: id);
  }

  // ============ UTILITY OPERATIONS ============

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('invoice_items');
    await db.delete('invoices');
    await db.delete('customers');
    await db.delete('design_settings');
    await db.delete('companies');
    await db.delete('letters');
    await db.delete('senders');
    await db.delete('payment_reminders');
    await db.delete('hive_actions');
    await db.delete('hives');
    await db.delete('articles');
    await db.delete('stock_movements');
    await db.delete('stock_item_places');
    await db.delete('repairs');
    await db.delete('stock_items');
    await db.delete('honey_bucket_events');
    await db.delete('honey_buckets');
    await db.delete('order_items');
    await db.delete('orders');
    await db.delete('purchases');
    await db.delete('cash_entries');
    await db.delete('stored_files');
    // Die Kürzel gehören zu Aufstellungsorten, die es ohne Völker nicht
    // mehr gibt.
    await db.delete('place_shorts');
    // Die Kopien auf der Platte gehen mit: Eine Zeile ohne Datei wäre
    // nichts, eine Datei ohne Zeile wäre für immer unsichtbar und läge
    // trotzdem im Speicher.
    await FileStorage.deleteAll();
    // Die eigenen Schritte an den Gängen sind seine Daten, nicht der
    // Katalog: „Beuten reinigen" hat er selbst eingetragen, und nach
    // „alle Daten löschen" darf es nicht mehr dastehen. Die Haken zuerst —
    // Fremdschlüssel sind aus.
    await db.delete('bundle_chore_marks');
    await db.delete('bundle_chore_items');
    await db.delete('bundle_chores');
    // Was im Auto lag, lag für Völker und Arbeiten, die es nicht mehr gibt.
    await db.delete('pack_marks');
    await db.delete('bloom_spans');
    await db.delete('bloom_sightings');
    // Die gelernten Codes zeigen auf Eimer und Völker, die oben gerade
    // verschwunden sind. Bleiben sie liegen, führt ein Scan ins Leere.
    await db.delete('scan_codes');
    // Die Buchungsregeln sind Einstellungen und keine Daten – aber sie
    // zeigen über `item_id` auf Lagerposten, die oben gerade verschwunden
    // sind. Zurückgelassen wären sie eine Vorgabe voller toter Verweise.
    await db.delete('booking_rules');
    // Danach steht die Vorgabe so da wie auf einem frischen Gerät – eine
    // Zeile für die Ware, die beim Abfüllen entsteht. Ohne das wäre „alle
    // Daten löschen" strenger als eine Neuinstallation.
    await _seedTargetRule(db);
    FeedbackService.log('🗄️ Alle Daten gelöscht');
  }
}
