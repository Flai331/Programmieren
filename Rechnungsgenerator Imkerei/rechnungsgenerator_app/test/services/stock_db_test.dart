import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

import '../support/legacy_schema.dart';

/// Schema der Datenbank-Version 4 – so, wie es auf den Installationen
/// liegt, die das Lager noch nicht kennen. Nur die Tabellen, die der
/// Migrationsschritt berühren könnte.
const _v4Hives = '''
  CREATE TABLE hives (
    id TEXT PRIMARY KEY,
    number INTEGER,
    name TEXT,
    qr_id TEXT UNIQUE,
    queen_year INTEGER,
    queen_origin TEXT,
    location TEXT,
    position TEXT,
    status TEXT DEFAULT 'aktiv',
    notes TEXT,
    created_at TEXT,
    updated_at TEXT
  )
''';

const _v4Invoices = '''
  CREATE TABLE invoices (
    id TEXT PRIMARY KEY,
    invoice_number TEXT,
    customer_id TEXT,
    date TEXT,
    status TEXT,
    created_at TEXT,
    updated_at TEXT
  )
''';

/// Die Eimer-Tabelle in Version 5: ohne die Spalte `crystallization`, mit den
/// neun alten Zustandswerten. Eine eingefrorene Kopie, denn
/// [DatabaseService.honeyBucketsTableSql] beschreibt inzwischen v6 – nur so
/// prüft der Test den Schritt und nicht sich selbst.
const _v5HoneyBuckets = '''
  CREATE TABLE honey_buckets (
    id TEXT PRIMARY KEY,
    code TEXT UNIQUE NOT NULL,
    number INTEGER NOT NULL,
    variety TEXT NOT NULL,
    variety_name TEXT,
    harvest_date TEXT NOT NULL,
    bucket_size_kg REAL,
    filled_kg REAL NOT NULL,
    water_content REAL,
    state TEXT NOT NULL,
    location TEXT,
    label_photo TEXT,
    note TEXT,
    created_at TEXT,
    updated_at TEXT
  )
''';

/// Die neun Zustände, die ein Eimer vor v6 tragen konnte, und was aus jedem
/// werden muss. Geschichte, nicht ableitbar – deshalb hier von Hand.
const _v5Zustaende = <String, (String, String?)>{
  'frisch': (HoneyStates.extracted, null),
  'zu_impfen': (HoneyStates.extracted, null),
  'geimpft': (HoneyStates.seeded, null),
  'zu_ruehren': (HoneyStates.seeded, null),
  // Seit v15 sind „fertig gerührt" und „abfüllfertig" ein Haken. Die
  // Abbildung zieht das hier gleich mit durch: Ein Eimer aus v5 landet auf
  // dem Haken, auf dem er heute stehen würde – v15 findet dann nichts mehr
  // zu tun.
  'geruehrt': (HoneyStates.readyToBottle, null),
  'abfuellfertig': (HoneyStates.readyToBottle, null),
  'leer': (HoneyStates.empty, null),
  'grob': (HoneyStates.extracted, HoneyCrystallization.coarse),
  'fest': (HoneyStates.extracted, HoneyCrystallization.solid),
};

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<Database> openV4() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 4),
    );
    await db.execute(_v4Hives);
    await db.execute(_v4Invoices);
    await db.execute(DatabaseService.hiveActionsTableSql);
    await db.execute(DatabaseService.hiveActionsIndexSql);
    return db;
  }

  Future<List<String>> tables(Database db) async {
    final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name");
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<List<String>> spalten(Database db, String tabelle) async {
    final rows = await db.rawQuery('PRAGMA table_info($tabelle)');
    return rows.map((r) => r['name'] as String).toList();
  }

  group('Migration v4 → v5', () {
    test('legt die vier Lager-Tabellen an', () async {
      final db = await openV4();
      addTearDown(db.close);

      expect(await tables(db), isNot(contains('stock_items')));

      await DatabaseService.createStockTables(db);

      expect(
          await tables(db),
          containsAll([
            'stock_items',
            'stock_movements',
            'honey_buckets',
            'honey_bucket_events',
          ]));
    });

    test('legt die Indizes an', () async {
      final db = await openV4();
      addTearDown(db.close);

      await DatabaseService.createStockTables(db);

      final indizes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index'");
      final namen = indizes.map((r) => r['name'] as String);
      expect(namen, contains('idx_stock_movements_item'));
      expect(namen, contains('idx_honey_events_bucket'));
    });

    test('bestehende Völker, Maßnahmen und Rechnungen bleiben erhalten',
        () async {
      final db = await openV4();
      addTearDown(db.close);

      await db.insert('hives', {
        'id': 'h1',
        'number': 1,
        'name': 'Altvolk',
        'qr_id': 'hive-abc',
        'status': 'aktiv',
        'created_at': DateTime(2026, 3, 1).toIso8601String(),
      });
      await db.insert('hive_actions', {
        'id': 'a1',
        'hive_id': 'h1',
        'date': DateTime(2026, 5, 12).toIso8601String(),
        'type': HiveActionTypes.inspection,
        'note': 'vor der Migration',
        'created_at': DateTime(2026, 5, 12).toIso8601String(),
      });
      await db.insert('invoices', {
        'id': 'r1',
        'invoice_number': '2026-001',
        'customer_id': 'k1',
        'date': DateTime(2026, 6, 1).toIso8601String(),
        'status': 'bezahlt',
        'created_at': DateTime(2026, 6, 1).toIso8601String(),
      });

      await DatabaseService.createStockTables(db);

      expect(await db.query('hives'), hasLength(1));
      expect(HiveModel.fromMap((await db.query('hives')).first).name,
          'Altvolk');
      final massnahmen = await db.query('hive_actions');
      expect(massnahmen, hasLength(1));
      expect(HiveActionModel.fromMap(massnahmen.first).note,
          'vor der Migration');
      expect(await db.query('invoices'), hasLength(1));
    });

    test('ist mehrfach ausführbar', () async {
      // Ein abgebrochenes Update darf beim zweiten Versuch nicht scheitern.
      final db = await openV4();
      addTearDown(db.close);

      for (var i = 0; i < 3; i++) {
        await DatabaseService.createStockTables(db);
      }

      final alle = await tables(db);
      expect(alle.where((t) => t == 'stock_items'), hasLength(1));
      expect(alle.where((t) => t == 'honey_buckets'), hasLength(1));
    });

    test('erhält schon gebuchte Bewegungen bei nochmaligem Lauf', () async {
      final db = await openV4();
      addTearDown(db.close);

      await DatabaseService.createStockTables(db);
      await db.insert('stock_items', _glas().toMap());
      await db.insert('stock_movements', _bewegung(quantity: 200).toMap());

      // Noch einmal – etwa weil die Version nicht fortgeschrieben wurde.
      await DatabaseService.createStockTables(db);

      expect(await db.query('stock_movements'), hasLength(1));
      expect(await db.query('stock_items'), hasLength(1));
    });
  });

  group('Die Lager-Tabellen halten, was die Modelle schreiben', () {
    Future<Database> openV5() async {
      final db = await openV4();
      await DatabaseService.createStockTables(db);
      return db;
    }

    test('Posten gehen unverändert hinein und heraus', () async {
      final db = await openV5();
      addTearDown(db.close);

      final glas = _glas();
      await db.insert('stock_items', glas.toMap());

      final gelesen =
          StockItemModel.fromMap((await db.query('stock_items')).single);
      expect(gelesen.name, glas.name);
      expect(gelesen.minQuantity, 50);
      expect(gelesen.jarSizeG, 500);
      expect(gelesen.variety, HoneyVarieties.summer);
      expect(gelesen.isFilledJar, isTrue);
      expect(gelesen.isEmptyJar, isFalse);
      expect(gelesen.jarSizeKg, 0.5);
    });

    test('ein Eimer geht unverändert hinein und heraus', () async {
      final db = await openV5();
      addTearDown(db.close);

      final eimer = _eimer();
      await db.insert('honey_buckets', eimer.toMap());

      final gelesen =
          HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
      expect(gelesen.code, 'SO-042');
      expect(gelesen.number, 42);
      expect(gelesen.filledKg, 25);
      expect(gelesen.waterContent, 17.2);
      expect(gelesen.state, HoneyStates.extracted);
    });

    test('derselbe Code kann nicht zweimal vergeben werden', () async {
      final db = await openV5();
      addTearDown(db.close);

      await db.insert('honey_buckets', _eimer().toMap());
      // Der Code steht mit Permanentmarker auf dem Eimer – zwei Eimer mit
      // demselben Code wären nicht mehr unterscheidbar.
      await expectLater(
        db.insert('honey_buckets', _eimer(id: 'b2').toMap()),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('Abgeleitete Zahlen kommen aus der Datenbank', () {
    Future<Database> openV5() async {
      final db = await openV4();
      await DatabaseService.createStockTables(db);
      return db;
    }

    test('Bestand ist die Summe der Bewegungen', () async {
      final db = await openV5();
      addTearDown(db.close);

      await db.insert('stock_items', _glas().toMap());
      await db.insert('stock_movements',
          _bewegung(id: 'm1', quantity: 200).toMap());
      await db.insert(
          'stock_movements',
          _bewegung(id: 'm2', quantity: -80, reason: StockReasons.sale)
              .toMap());
      await db.insert(
          'stock_movements',
          _bewegung(id: 'm3', quantity: -5, reason: StockReasons.ownUse)
              .toMap());

      final rows = await db.rawQuery(DatabaseService.stockBalancesSql);
      final bestand = {
        for (final r in rows)
          r['item_id'] as String: (r['bestand'] as num).toDouble(),
      };

      expect(bestand['glas-500'], 115);
    });

    test('ein Posten ohne Bewegung fehlt in der Abfrage', () async {
      final db = await openV5();
      addTearDown(db.close);

      await db.insert('stock_items', _glas().toMap());

      final rows = await db.rawQuery(DatabaseService.stockBalancesSql);
      expect(rows, isEmpty);
    });

    test('Inhalt eines Eimers nach zwei Abfüllungen', () async {
      final db = await openV5();
      addTearDown(db.close);

      await db.insert('honey_buckets', _eimer().toMap());
      // Zwei Abfüllungen: 5 kg und 7,5 kg von 25 kg Einwaage.
      await db.insert(
          'honey_bucket_events', _abfuellung(id: 'e1', kg: 5).toMap());
      await db.insert(
          'honey_bucket_events', _abfuellung(id: 'e2', kg: 7.5).toMap());
      // Ein Zustandswechsel darf die Rechnung nicht beeinflussen.
      await db.insert(
          'honey_bucket_events',
          HoneyBucketEventModel(
            id: 'e3',
            bucketId: 'b1',
            date: DateTime(2026, 8, 2),
            kind: HoneyEventKinds.state,
            state: HoneyStates.readyToBottle,
            createdAt: DateTime(2026, 8, 2),
          ).toMap());

      final rows = await db.rawQuery(
          DatabaseService.bottledKgSql, [HoneyEventKinds.bottling]);
      final abgefuellt = {
        for (final r in rows)
          r['bucket_id'] as String: (r['entnommen'] as num).toDouble(),
      };

      expect(abgefuellt['b1'], 12.5);
      // Was übrig ist, wird daraus abgeleitet – nicht gespeichert.
      final eimer =
          HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
      expect(eimer.filledKg - abgefuellt['b1']!, 12.5);
    });

    test('ein Eimer ohne Abfüllung fehlt in der Abfrage', () async {
      final db = await openV5();
      addTearDown(db.close);

      await db.insert('honey_buckets', _eimer().toMap());

      final rows = await db.rawQuery(
          DatabaseService.bottledKgSql, [HoneyEventKinds.bottling]);
      expect(rows, isEmpty);
    });

    test('der Verlauf verschwindet mit seinem Eimer', () async {
      final db = await openV5();
      addTearDown(db.close);
      await db.execute('PRAGMA foreign_keys = ON');

      await db.insert('honey_buckets', _eimer().toMap());
      await db.insert(
          'honey_bucket_events', _abfuellung(id: 'e1', kg: 5).toMap());

      await db.delete('honey_buckets', where: 'id = ?', whereArgs: ['b1']);

      expect(await db.query('honey_bucket_events'), isEmpty);
    });
  });

  group('Migration v6 → v7: die anpassbaren Verzeichnisse', () {
    test('legt die zwei Tabellen an', () async {
      final db = await openV4();
      addTearDown(db.close);

      expect(await tables(db), isNot(contains('catalog_entries')));

      await DatabaseService.createPersonalizationTables(db);

      expect(await tables(db),
          containsAll(['catalog_entries', 'app_settings']));
    });

    test('legt sie leer an – gesät wird beim Start', () async {
      // Absicht: Die Werkseinstellung kennt der PersonalizationService, nicht
      // die Migration. So gilt für Neuanlage und Hochziehen derselbe Weg.
      final db = await openV4();
      addTearDown(db.close);

      await DatabaseService.createPersonalizationTables(db);

      expect(await db.query('catalog_entries'), isEmpty);
      expect(await db.query('app_settings'), isEmpty);
    });

    test('ein zweiter Durchlauf ändert nichts', () async {
      final db = await openV4();
      addTearDown(db.close);

      await DatabaseService.createPersonalizationTables(db);
      await db.insert('app_settings', {'name': 'probe', 'value': '7'});
      await DatabaseService.createPersonalizationTables(db);

      expect((await db.query('app_settings')).single['value'], '7');
    });

    test('ein Schlüssel kommt genau einmal je Verzeichnis vor', () async {
      // Der Primärschlüssel ist (catalog, entry_key): derselbe Schlüssel darf
      // in zwei Verzeichnissen stehen, in einem aber nicht zweimal.
      final db = await openV4();
      addTearDown(db.close);
      await DatabaseService.createPersonalizationTables(db);

      await db.insert('catalog_entries', {
        'catalog': Catalogs.honeyState,
        'entry_key': 'sonstiges',
        'label': 'Erster',
        'sort_order': 0,
      });
      await db.insert('catalog_entries', {
        'catalog': Catalogs.hiveActionType,
        'entry_key': 'sonstiges',
        'label': 'Geht auch',
        'sort_order': 0,
      });
      expect(await db.query('catalog_entries'), hasLength(2));

      await expectLater(
        db.insert('catalog_entries', {
          'catalog': Catalogs.honeyState,
          'entry_key': 'sonstiges',
          'label': 'Zweiter',
          'sort_order': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('Migration v5 → v6: Zustände werden Haken', () {
    Future<Database> openV5() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 5),
      );
      await db.execute(_v5HoneyBuckets);
      await db.execute(DatabaseService.honeyEventsTableSql);
      // Je ein Eimer in jedem der neun alten Zustände.
      var nr = 0;
      for (final alt in _v5Zustaende.keys) {
        nr++;
        await db.insert('honey_buckets', {
          'id': 'b$nr',
          'code': 'SO-${nr.toString().padLeft(3, '0')}',
          'number': nr,
          'variety': HoneyVarieties.summer,
          'harvest_date': DateTime(2026, 7, 14).toIso8601String(),
          'filled_kg': 25.0,
          'state': alt,
          'created_at': DateTime(2026, 7, 14).toIso8601String(),
        });
      }
      return db;
    }

    Future<Map<String, HoneyBucketModel>> eimerNachAltzustand(
        Database db) async {
      final reihen = await db.query('honey_buckets', orderBy: 'number');
      final nachNummer = {
        for (final r in reihen)
          (r['number'] as int): HoneyBucketModel.fromMap(r)
      };
      var nr = 0;
      return {
        for (final alt in _v5Zustaende.keys) alt: nachNummer[++nr]!,
      };
    }

    test('jeder der neun alten Werte landet auf dem richtigen Haken',
        () async {
      final db = await openV5();
      addTearDown(db.close);

      await DatabaseService.migrateHoneyStatesToTicks(db);

      final eimer = await eimerNachAltzustand(db);
      _v5Zustaende.forEach((alt, erwartet) {
        final (zustand, markierung) = erwartet;
        expect(eimer[alt]!.state, zustand,
            reason: '\'$alt\' muss zu \'$zustand\' werden');
        expect(eimer[alt]!.crystallization, markierung,
            reason: 'Markierung von \'$alt\'');
      });
    });

    test('kein alter Wert bleibt in der Tabelle stehen', () async {
      final db = await openV5();
      addTearDown(db.close);

      await DatabaseService.migrateHoneyStatesToTicks(db);

      final reihen = await db.query('honey_buckets', columns: ['state']);
      for (final r in reihen) {
        expect(HoneyStates.all, contains(r['state'] as String));
      }
    });

    test('der Honig gilt nie als weiter, als er ist', () async {
      // Der böse Fehler wäre ein stilles Umkippen nach vorn: ein Eimer, der
      // nur geschleudert war, dürfte nach der Migration nicht als gerührt
      // gelten. Also: nie mehr Haken als vorher.
      final db = await openV5();
      addTearDown(db.close);

      await DatabaseService.migrateHoneyStatesToTicks(db);

      final eimer = await eimerNachAltzustand(db);
      _v5Zustaende.forEach((alt, _) {
        final vorher = HoneyStates.ticksOf(HoneyStates.normalize(alt));
        expect(HoneyStates.ticksOf(eimer[alt]!.state),
            lessThanOrEqualTo(vorher),
            reason: '\'$alt\' hat Haken dazugewonnen');
      });
    });

    test('ein zweiter Durchlauf ändert nichts mehr', () async {
      // ALTER TABLE kennt kein IF NOT EXISTS; liefe der Schritt doch zweimal,
      // bräche er sonst ab.
      final db = await openV5();
      addTearDown(db.close);

      await DatabaseService.migrateHoneyStatesToTicks(db);
      final ersterLauf = await db.query('honey_buckets', orderBy: 'number');
      await DatabaseService.migrateHoneyStatesToTicks(db);
      final zweiterLauf = await db.query('honey_buckets', orderBy: 'number');

      expect(zweiterLauf.toString(), ersterLauf.toString());
    });

    test('die Spalte fehlt vorher und ist hinterher da', () async {
      final db = await openV5();
      addTearDown(db.close);

      Future<bool> hatSpalte() async {
        final s = await db.rawQuery('PRAGMA table_info(honey_buckets)');
        return s.any((r) => r['name'] == 'crystallization');
      }

      expect(await hatSpalte(), isFalse);
      await DatabaseService.migrateHoneyStatesToTicks(db);
      expect(await hatSpalte(), isTrue);
    });

    test('der Verlauf bleibt unangetastet', () async {
      // Dort steht, was damals geschah. Beim Anzeigen bringt normalize() die
      // alten Werte auf die heutigen Beschriftungen.
      final db = await openV5();
      addTearDown(db.close);
      await db.insert('honey_bucket_events', {
        'id': 'e1',
        'bucket_id': 'b1',
        'date': DateTime(2026, 7, 20).toIso8601String(),
        'kind': HoneyEventKinds.state,
        'state': 'zu_ruehren',
        'created_at': DateTime(2026, 7, 20).toIso8601String(),
      });

      await DatabaseService.migrateHoneyStatesToTicks(db);

      final reihen = await db.query('honey_bucket_events');
      expect(reihen.single['state'], 'zu_ruehren');
      expect(HoneyStates.labelOf('zu_ruehren'), 'geimpft – täglich rühren');
    });
  });

  group('Migration v9 → v10: der Einkauf', () {
    /// Eine Installation, die den Einkauf noch nicht kennt: Lager ja,
    /// `purchases` nein, und an `stock_movements` fehlen die zwei Spalten.
    Future<Database> openV9() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 9),
      );
      await db.execute(DatabaseService.stockItemsTableSql);
      // Eingefroren, nicht aus `stockMovementsTableSql`: die beschreibt
      // inzwischen v10, und damit prüfte der Test sich selbst.
      await db.execute(stockMovementsV9Sql);
      return db;
    }

    test('legt die Einkaufs-Tabelle an', () async {
      final db = await openV9();
      addTearDown(db.close);

      expect(await tables(db), isNot(contains('purchases')));

      await DatabaseService.createPurchases(db);

      expect(await tables(db), contains('purchases'));
    });

    test('rüstet purchase_id und unit_cost nach', () async {
      final db = await openV9();
      addTearDown(db.close);

      // Ausgeschrieben und nicht aus `purchaseMovementColumns` gelesen: ein
      // Test, der die Namen aus der Konstante nimmt, bestätigt nur sich
      // selbst – umbenannt wäre sie, und er bliebe grün.
      final vorher = await spalten(db, 'stock_movements');
      expect(vorher, isNot(contains('purchase_id')));
      expect(vorher, isNot(contains('unit_cost')));

      await DatabaseService.createPurchases(db);

      final nachher = await spalten(db, 'stock_movements');
      expect(nachher, contains('purchase_id'));
      expect(nachher, contains('unit_cost'));
    });

    test('gebuchte Bewegungen bleiben erhalten und werden lesbar', () async {
      final db = await openV9();
      addTearDown(db.close);
      await db.insert('stock_items', _glas().toMap());
      await db.insert('stock_movements', {
        'id': 'alt-1',
        'item_id': 'glas-500',
        'date': DateTime(2026, 4, 1).toIso8601String(),
        'quantity': 200.0,
        'reason': StockReasons.purchase,
        'note': 'vor der Migration',
        'created_at': DateTime(2026, 4, 1).toIso8601String(),
      });

      await DatabaseService.createPurchases(db);

      final reihe = (await db.query('stock_movements')).single;
      // Erst die Spalten, dann die Werte: `reihe['purchase_id']` wäre auch
      // null, wenn die Spalte gar nicht angelegt worden wäre – die Prüfung
      // auf null ginge dann durch, ohne etwas zu zeigen.
      expect(reihe.keys, containsAll(['purchase_id', 'unit_cost']));
      expect(reihe['purchase_id'], isNull);
      expect(reihe['unit_cost'], isNull);

      final gelesen = StockMovementModel.fromMap(reihe);
      expect(gelesen.note, 'vor der Migration');
      expect(gelesen.quantity, 200);
      expect(gelesen.isLinked, isFalse,
          reason: 'eine von Hand gebuchte Bewegung bleibt von Hand löschbar');
    });

    test('ist mehrfach ausführbar', () async {
      // Ein abgebrochenes Update darf beim zweiten Versuch nicht scheitern –
      // und `ALTER TABLE ADD COLUMN` würde es, denn SQLite kennt kein
      // „if not exists" für Spalten.
      final db = await openV9();
      addTearDown(db.close);

      for (var i = 0; i < 3; i++) {
        await DatabaseService.createPurchases(db);
      }

      expect((await tables(db)).where((t) => t == 'purchases'), hasLength(1));
      expect(await spalten(db, 'stock_movements'), contains('purchase_id'));
    });

    test('danach lässt sich ein Einkauf mit Posten schreiben', () async {
      final db = await openV9();
      addTearDown(db.close);
      await db.insert('stock_items', _glas().toMap());

      await DatabaseService.createPurchases(db);

      await db.insert('purchases', {
        'id': 'ek-1',
        'date': DateTime(2026, 12, 3).toIso8601String(),
        'supplier': 'Glashandel Nord',
        'invoice_number': 'R-4711',
        'total_gross': 195.9,
        'vat_rate': 19.0,
        'paid': 0,
        'created_at': DateTime(2026, 12, 3).toIso8601String(),
      });
      await db.insert('stock_movements', {
        'id': 'neu-1',
        'item_id': 'glas-500',
        'date': DateTime(2026, 12, 3).toIso8601String(),
        'quantity': 500.0,
        'reason': StockReasons.purchase,
        'purchase_id': 'ek-1',
        'unit_cost': 0.38,
        'created_at': DateTime(2026, 12, 3).toIso8601String(),
      });

      final einkauf = PurchaseModel.fromMap((await db.query('purchases')).single);
      expect(einkauf.supplier, 'Glashandel Nord');
      expect(einkauf.vat, closeTo(195.9 - 195.9 / 1.19, 0.005));

      final posten =
          StockMovementModel.fromMap((await db.query('stock_movements')).single);
      expect(posten.purchaseId, 'ek-1');
      expect(posten.unitCost, 0.38);
      expect(posten.lineTotal, closeTo(190, 0.005));
      expect(posten.isLinked, isTrue);
    });
  });

  group('Migration v10 → v11: die Buchungsregeln', () {
    /// Eine Installation, die die Regeln noch nicht kennt. Mehr als die
    /// Version braucht der Schritt nicht: er legt nur seine eigene Tabelle
    /// an und greift keine bestehende an.
    Future<Database> openV10() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 10),
      );
      await db.execute(DatabaseService.stockItemsTableSql);
      return db;
    }

    test('legt die Tabelle samt Index an', () async {
      final db = await openV10();
      addTearDown(db.close);

      expect(await tables(db), isNot(contains('booking_rules')));

      await DatabaseService.createBookingRules(db);

      expect(await tables(db), contains('booking_rules'));
      final indizes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' "
          "AND tbl_name='booking_rules'");
      expect(indizes.map((r) => r['name']),
          contains('idx_booking_rules_action'));
    });

    test('ist mehrfach ausführbar', () async {
      final db = await openV10();
      addTearDown(db.close);

      for (var i = 0; i < 3; i++) {
        await DatabaseService.createBookingRules(db);
      }

      expect((await tables(db)).where((t) => t == 'booking_rules'),
          hasLength(1));
    });

    test('danach lässt sich eine Zeile schreiben und lesen', () async {
      final db = await openV10();
      addTearDown(db.close);

      await DatabaseService.createBookingRules(db);

      // Ausgeschrieben und nicht aus dem Modell gelesen: ein Test, der die
      // Namen aus `toMap()` nimmt, bestätigt nur sich selbst.
      await db.insert('booking_rules', {
        'id': 'r-1',
        'action': 'abfuellen',
        'scope_size_g': 500,
        'target_kind': 'gruppe',
        'item_id': null,
        'category': 'etiketten',
        'match_size': 1,
        'match_variety': 0,
        'quantity': 2.0,
        'is_inbound': 0,
        'is_target': 0,
        'reason': null,
        'sort_order': 1,
        'created_at': DateTime(2026, 11, 29).toIso8601String(),
      });

      final reihe = (await db.query('booking_rules')).single;
      expect(
          reihe.keys,
          containsAll([
            'id',
            'action',
            'scope_size_g',
            'target_kind',
            'item_id',
            'category',
            'match_size',
            'match_variety',
            'quantity',
            'is_inbound',
            'is_target',
            'reason',
            'sort_order',
            'created_at',
          ]));

      final gelesen = BookingRuleModel.fromMap(reihe);
      expect(gelesen.action, BookingActions.bottling);
      expect(gelesen.scopeSizeG, 500);
      expect(gelesen.category, StockCategories.labels);
      expect(gelesen.matchSize, isTrue);
      expect(gelesen.matchVariety, isFalse);
      expect(gelesen.quantity, 2);
      expect(gelesen.itemId, isNull);
      expect(gelesen.isItem, isFalse);
      expect(gelesen.quantityFor(120), 240);
    });

    test('eine Zeile ohne Menge gilt als eine je Stück', () async {
      final db = await openV10();
      addTearDown(db.close);
      await DatabaseService.createBookingRules(db);

      await db.insert('booking_rules', {
        'id': 'r-2',
        'action': 'abfuellen',
        'target_kind': 'gruppe',
        'category': 'glaeser',
        'created_at': DateTime(2026, 11, 29).toIso8601String(),
      });

      final reihe = (await db.query('booking_rules')).single;
      expect(reihe['quantity'], 1,
          reason: 'die Spalte hat den Vorgabewert 1 – stünde hier 0, ginge '
              'die Zeile wirkungslos durch');
      expect(BookingRuleModel.fromMap(reihe).quantityFor(120), 120);
    });
  });

  group('Migration v16 → v17: aus Abfüll-Vorgaben werden Buchungsregeln', () {
    /// Eine Installation mit der alten Tabelle, so wie sie von v11 bis v16
    /// auf den Geräten lag.
    Future<Database> openV16({List<Map<String, Object?>> zeilen = const []}) async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 16),
      );
      await db.execute('''
          CREATE TABLE bottling_rules (
            id TEXT PRIMARY KEY,
            jar_size_g INTEGER NOT NULL,
            slot TEXT NOT NULL,
            item_id TEXT,
            quantity_per_jar REAL NOT NULL DEFAULT 1,
            sort_order INTEGER NOT NULL DEFAULT 0,
            created_at TEXT)''');
      for (final z in zeilen) {
        await db.insert('bottling_rules', z);
      }
      return db;
    }

    Map<String, Object?> alteZeile(
      String id,
      int groesse,
      String slot, {
      String? postenId,
      double menge = 1,
      int reihe = 0,
    }) => {
          'id': id,
          'jar_size_g': groesse,
          'slot': slot,
          'item_id': postenId,
          'quantity_per_jar': menge,
          'sort_order': reihe,
          'created_at': DateTime(2026, 6, 1).toIso8601String(),
        };

    test('die alte Tabelle verschwindet, die neue steht da', () async {
      final db = await openV16();
      addTearDown(db.close);

      await DatabaseService.createBookingRulesFromBottling(db);

      expect(await tables(db), contains('booking_rules'));
      expect(await tables(db), isNot(contains('bottling_rules')),
          reason: 'zwei Tabellen für dieselbe Sache wären zwei Wahrheiten');
    });

    test('jede Vorgabe wird eine Regel derselben Größe und Menge', () async {
      final db = await openV16(zeilen: [
        alteZeile('a', 500, 'leergut', reihe: 0),
        alteZeile('b', 500, 'etikett', menge: 2, reihe: 1),
        alteZeile('c', 250, 'verschluss', reihe: 0),
        alteZeile('d', 500, 'posten', postenId: 'karton', menge: 0.5, reihe: 2),
      ]);
      addTearDown(db.close);

      await DatabaseService.createBookingRulesFromBottling(db);

      final neu = [
        for (final r in await db.query('booking_rules', orderBy: 'id'))
          BookingRuleModel.fromMap(r),
      ];
      // Vier übernommene plus die Zeile für das gefüllte Glas.
      expect(neu, hasLength(5));

      final leergut = neu.firstWhere((r) => r.id == 'a');
      expect(leergut.category, StockCategories.jars);
      expect(leergut.scopeSizeG, 500);
      expect(leergut.isInbound, isFalse);
      expect(leergut.matchSize, isTrue);
      expect(leergut.sortOrder, 1,
          reason: 'die Null bleibt dem gefüllten Glas');

      final etikett = neu.firstWhere((r) => r.id == 'b');
      expect(etikett.category, StockCategories.labels);
      expect(etikett.quantity, 2);
      expect(etikett.matchVariety, isFalse,
          reason: 'ein Etikett hängt künftig an der Größe, nicht am Honig');

      final verschluss = neu.firstWhere((r) => r.id == 'c');
      expect(verschluss.category, StockCategories.seals);
      expect(verschluss.scopeSizeG, 250);

      final karton = neu.firstWhere((r) => r.id == 'd');
      expect(karton.isItem, isTrue);
      expect(karton.itemId, 'karton');
      expect(karton.category, isNull);
      expect(karton.quantity, 0.5);
    });

    test('das gefüllte Glas kommt als Zeile dazu – ohne Größe', () async {
      final db = await openV16();
      addTearDown(db.close);

      await DatabaseService.createBookingRulesFromBottling(db);

      final ziel = [
        for (final r in await db.query('booking_rules', where: 'is_target = 1'))
          BookingRuleModel.fromMap(r),
      ];
      expect(ziel, hasLength(1));
      expect(ziel.single.scopeSizeG, isNull,
          reason: 'es entsteht bei jedem Abfüllen, in jeder Größe');
      expect(ziel.single.category, StockCategories.honey);
      expect(ziel.single.isInbound, isTrue);
      expect(ziel.single.matchSize, isTrue);
      expect(ziel.single.matchVariety, isTrue,
          reason: 'ein Eimer Sommerblüte darf nicht in den Raps-Posten laufen');
    });

    test('zweimal gelaufen gibt keine zweite Ziel-Zeile', () async {
      final db = await openV16(zeilen: [alteZeile('a', 500, 'leergut')]);
      addTearDown(db.close);

      await DatabaseService.createBookingRulesFromBottling(db);
      // Ein abgebrochener Schritt, der wiederholt wird: die alte Tabelle
      // ist weg, die Ziel-Zeile steht – es darf keine zweite entstehen.
      await DatabaseService.createBookingRulesFromBottling(db);

      expect(await db.query('booking_rules', where: 'is_target = 1'),
          hasLength(1),
          reason: 'zwei Ziel-Zeilen hieße: jedes Glas zweimal im Lager');
      expect(await db.query('booking_rules'), hasLength(2),
          reason: 'die übernommene Zeile bleibt eine');
    });

    test('ohne alte Tabelle läuft der Schritt trotzdem', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 16),
      );
      addTearDown(db.close);

      await DatabaseService.createBookingRulesFromBottling(db);

      expect(await tables(db), contains('booking_rules'));
      expect(await db.query('booking_rules'), hasLength(1),
          reason: 'nur das gefüllte Glas');
    });
  });

  group('Migration v11 → v12: die Herkunft am Eimer', () {
    /// Eine Installation mit Eimern, aber ohne Herkunft: die Tabelle so,
    /// wie sie von v5 bis v11 auf den Geräten lag.
    Future<Database> openV11() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 11),
      );
      await db.execute(honeyBucketsV11Sql);
      return db;
    }

    /// Ausgeschrieben, nicht aus `DatabaseService.honeyOriginColumns`
    /// gelesen: sonst schrumpft die Erwartung mit dem Fehler mit.
    const erwartet = {'origin', 'origin_name', 'beekeeper'};

    test('migriert werden genau diese drei Spalten', () {
      expect(DatabaseService.honeyOriginColumns.keys.toSet(), erwartet,
          reason: 'Liste im Code und Erwartung im Test dürfen nicht '
              'auseinanderlaufen');
    });

    test('die drei Spalten fehlen vorher und sind nachher da', () async {
      final db = await openV11();
      addTearDown(db.close);

      final vorher = await spalten(db, 'honey_buckets');
      for (final spalte in erwartet) {
        expect(vorher, isNot(contains(spalte)));
      }

      await DatabaseService.createHoneyOrigin(db);

      expect(await spalten(db, 'honey_buckets'), containsAll(erwartet));
    });

    test('ist mehrfach ausführbar', () async {
      final db = await openV11();
      addTearDown(db.close);

      for (var i = 0; i < 3; i++) {
        await DatabaseService.createHoneyOrigin(db);
      }

      final liste = await spalten(db, 'honey_buckets');
      expect(liste.where((s) => s == 'origin'), hasLength(1));
    });

    test('ein bestehender Eimer behält alles und liest sich als '
        'geschleudert', () async {
      final db = await openV11();
      addTearDown(db.close);
      // Ausgeschrieben: ein Test, der die Namen aus `toMap()` nimmt,
      // bestätigt nur sich selbst – und `toMap` kennt die neuen Spalten.
      await db.insert('honey_buckets', {
        'id': 'alt-1',
        'code': 'SO-042-26',
        'number': 42,
        'variety': HoneyVarieties.summer,
        'harvest_date': '2026-07-14T00:00:00.000',
        'bucket_size_kg': 25.0,
        'filled_kg': 25.0,
        'water_content': 17.2,
        'state': HoneyStates.readyToBottle,
        'location': 'Keller links',
        'note': 'erste Schleuderung',
        'created_at': '2026-07-14T18:00:00.000',
      });

      await DatabaseService.createHoneyOrigin(db);

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['code'], 'SO-042-26');
      expect(reihe['filled_kg'], 25.0);
      expect(reihe['state'], HoneyStates.readyToBottle);
      expect(reihe['note'], 'erste Schleuderung');
      // Erst nachsehen, dass die Spalten da sind: ein fehlender Schlüssel
      // liest sich aus der Zeile genauso wie ein leerer Wert, `isNull`
      // allein wäre also auch ohne Migration grün.
      expect(reihe.keys, containsAll(erwartet));
      expect(reihe['origin'], isNull,
          reason: 'kein erfundener Wert in deinen Daten');
      expect(reihe['origin_name'], isNull);
      expect(reihe['beekeeper'], isNull);

      // Und so liest die App ihn: vor dieser Änderung war jeder Eimer
      // einer, den der Imker selbst geschleudert hat – das Feld hieß ja
      // „Schleuderdatum".
      final gelesen = HoneyBucketModel.fromMap(reihe);
      expect(gelesen.origin, isNull, reason: 'in der Zeile steht nichts');
      expect(gelesen.originKey, HoneyOrigins.extracted);
      expect(gelesen.originLabel, 'Geschleudert');
      expect(gelesen.dateLabel, 'Schleuderdatum');
    });

    test('danach lässt sich die Herkunft schreiben und lesen', () async {
      final db = await openV11();
      addTearDown(db.close);
      await DatabaseService.createHoneyOrigin(db);

      await db.insert('honey_buckets', {
        'id': 'neu-1',
        'code': 'XX-001-26',
        'number': 1,
        'variety': HoneyVarieties.other,
        'variety_name': 'Methonig',
        'origin': HoneyOrigins.other,
        'origin_name': 'Reste vom Abfüllen',
        'beekeeper': 'Imkerei Degen',
        'harvest_date': '2026-12-03T00:00:00.000',
        'filled_kg': 4.5,
        'state': HoneyStates.readyToBottle,
        'created_at': '2026-12-03T10:00:00.000',
      });

      final gelesen = HoneyBucketModel.fromMap(
          (await db.query('honey_buckets')).single);
      expect(gelesen.originKey, HoneyOrigins.other);
      expect(gelesen.originName, 'Reste vom Abfüllen');
      expect(gelesen.beekeeper, 'Imkerei Degen');
      expect(gelesen.dateLabel, 'Datum',
          reason: '„Schleuderdatum" wäre bei Resten falsch');
    });
  });
}

StockItemModel _glas() => StockItemModel(
      id: 'glas-500',
      name: '500-g-Gläser Sommerblüte',
      // Abgefüllter Honig ist Ware, nicht Verpackung – deshalb Warengruppe
      // Honig. Leergut läge in der Gruppe Gläser, ohne Sorte.
      category: StockCategories.honey,
      unit: 'Stk',
      minQuantity: 50,
      pricePerUnit: 0.45,
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    );

StockMovementModel _bewegung({
  String id = 'm1',
  required double quantity,
  String reason = StockReasons.purchase,
}) =>
    StockMovementModel(
      id: id,
      itemId: 'glas-500',
      date: DateTime(2026, 4, 1),
      quantity: quantity,
      reason: reason,
      createdAt: DateTime(2026, 4, 1),
    );

HoneyBucketModel _eimer({String id = 'b1'}) => HoneyBucketModel(
      id: id,
      code: 'SO-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      waterContent: 17.2,
      state: HoneyStates.extracted,
      createdAt: DateTime(2026, 7, 14, 18),
    );

HoneyBucketEventModel _abfuellung({required String id, required double kg}) =>
    HoneyBucketEventModel(
      id: id,
      bucketId: 'b1',
      date: DateTime(2026, 8, 1),
      kind: HoneyEventKinds.bottling,
      removedKg: kg,
      jarItemId: 'glas-500',
      jarCount: (kg * 2).round(),
      createdAt: DateTime(2026, 8, 1),
    );
