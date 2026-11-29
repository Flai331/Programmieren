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
