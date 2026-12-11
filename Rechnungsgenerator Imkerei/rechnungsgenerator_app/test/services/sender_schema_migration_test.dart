import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v32 – die Absenderliste und ihre Spuren an Rechnung,
/// Angebot, Bestellung und Brief, dazu die Barzahlung an der Rechnung.
///
/// Geprüft wird an der Datenbank selbst (`PRAGMA table_info`): Eine frische
/// Anlage und eine Datenbank, die von v31 heraufgezogen wurde, müssen am
/// Ende dieselben Spalten haben. Für den Stand v31 wird das frische Schema
/// genommen und die v32-Teile wieder entfernt – so bleibt der Test nah an
/// einer echten alten Installation, ohne dass die alte Fassung von Hand
/// abgeschrieben werden muss.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = DatabaseService();
  final jetzt = DateTime(2026, 12, 11, 9);

  /// Die Spaltennamen einer Tabelle, als Menge.
  Future<Set<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return {for (final r in reihen) r['name'] as String};
  }

  /// Eine Datenbank im Stand v31: frisches Schema, dann die v32-Teile
  /// wieder heraus – die Tabelle `senders` und die drei neuen Spalten.
  Future<Database> stand31() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1, singleInstance: false),
    );
    addTearDown(() async {
      dienst.databaseForTests = null;
      await db.close();
    });
    await dienst.createSchemaForTests(db);
    await db.execute('DROP TABLE senders');
    await db.execute('ALTER TABLE invoices DROP COLUMN sender_id');
    await db.execute('ALTER TABLE invoices DROP COLUMN cash_paid');
    await db.execute('ALTER TABLE letters DROP COLUMN sender_id');
    return db;
  }

  group('Schema v32', () {
    test(
      'Stand v31 hat keine Absenderliste und keine der drei Spalten',
      () async {
        final db = await stand31();

        expect(await spalten(db, 'invoices'), isNot(contains('sender_id')));
        expect(await spalten(db, 'invoices'), isNot(contains('cash_paid')));
        expect(await spalten(db, 'letters'), isNot(contains('sender_id')));
        final tabellen = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='senders'",
        );
        expect(tabellen, isEmpty);
      },
    );

    test(
      'Upgrade von v31 legt senders an und ergänzt die drei Spalten',
      () async {
        final db = await stand31();

        await dienst.upgradeForTests(db, 31);

        expect(await spalten(db, 'senders'), {
          'id',
          'name',
          'street',
          'zipcode',
          'city',
          'created_at',
          'updated_at',
        });
        expect(
          await spalten(db, 'invoices'),
          containsAll(['sender_id', 'cash_paid']),
        );
        expect(await spalten(db, 'letters'), contains('sender_id'));
      },
    );

    test(
      'Bestehende Rechnung bekommt keinen Absender und keine Barzahlung',
      () async {
        final db = await stand31();
        final altRechnung =
            InvoiceModel(
                id: 'rechnung-alt',
                invoiceNumber: 'R-2026-001',
                companyId: 'firma-1',
                customerId: 'kunde-1',
                date: jetzt,
                paymentTerms: 14,
                taxRate: 7,
                subtotal: 100,
                vat: 7,
                total: 107,
                createdAt: jetzt,
              ).toMap()
              // Die v31-Zeile kennt die neuen Spalten nicht.
              ..remove('sender_id')
              ..remove('cash_paid');
        await db.insert('invoices', altRechnung);

        await dienst.upgradeForTests(db, 31);

        final zeile = (await db.query(
          'invoices',
          where: 'id = ?',
          whereArgs: ['rechnung-alt'],
        )).single;
        expect(zeile['sender_id'], isNull);
        expect(zeile['cash_paid'], 0);
      },
    );

    test('Zweimal hochziehen tut nichts kaputt', () async {
      final db = await stand31();

      await dienst.upgradeForTests(db, 31);
      final nachEinmal = await spalten(db, 'invoices');
      await dienst.upgradeForTests(db, 31);

      expect(await spalten(db, 'invoices'), nachEinmal);
      expect(await spalten(db, 'senders'), hasLength(7));
    });

    test('Frische Anlage hat die Absenderliste und dieselben Spalten wie das '
        'Upgrade', () async {
      final frisch = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1, singleInstance: false),
      );
      addTearDown(() async {
        dienst.databaseForTests = null;
        await frisch.close();
      });
      await dienst.createSchemaForTests(frisch);

      final hochgezogen = await stand31();
      await dienst.upgradeForTests(hochgezogen, 31);

      expect(
        await spalten(frisch, 'senders'),
        await spalten(hochgezogen, 'senders'),
      );
      expect(
        await spalten(frisch, 'invoices'),
        await spalten(hochgezogen, 'invoices'),
      );
      expect(
        await spalten(frisch, 'letters'),
        await spalten(hochgezogen, 'letters'),
      );
    });
  });
}
