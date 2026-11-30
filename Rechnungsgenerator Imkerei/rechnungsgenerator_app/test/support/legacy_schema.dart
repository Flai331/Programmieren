/// Eingefrorene Tabellen aus alten Schema-Versionen.
///
/// Ein Migrationstest, der seine Ausgangslage aus den heutigen Konstanten
/// von `DatabaseService` baut, prüft sich selbst: die Spalte, die der
/// Schritt ergänzen soll, wäre schon da. Hier liegt deshalb der Stand von
/// damals, von Hand ausgeschrieben – Geschichte ändert sich nicht mehr.
///
/// Gemeinsam statt in jedem Test eine eigene Kopie: zwei Abschriften
/// desselben alten Stands können auseinanderlaufen, und dann prüft eine von
/// beiden etwas, das es nie gab.
library;

/// Die Lagerbewegungen von v5 bis v9: ohne `purchase_id` und `unit_cost`.
/// So liegt die Tabelle auf jedem Gerät, das den Einkauf noch nicht kennt.
const String stockMovementsV9Sql = '''
  CREATE TABLE stock_movements (
    id TEXT PRIMARY KEY,
    item_id TEXT NOT NULL,
    date TEXT NOT NULL,
    quantity REAL NOT NULL,
    reason TEXT NOT NULL,
    note TEXT,
    hive_action_id TEXT,
    invoice_id TEXT,
    created_at TEXT,
    FOREIGN KEY (item_id) REFERENCES stock_items (id) ON DELETE CASCADE
  )
''';

/// Die Honigeimer von v5 bis v11: ohne `origin`, `origin_name` und
/// `beekeeper`. So liegt die Tabelle auf jedem Gerät, auf dem jeder Eimer
/// noch ein „Schleuderdatum" hatte und sonst nichts über seine Herkunft.
const String honeyBucketsV11Sql = '''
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
    crystallization TEXT,
    location TEXT,
    label_photo TEXT,
    note TEXT,
    created_at TEXT,
    updated_at TEXT
  )
''';
