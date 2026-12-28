import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/bucket_code.dart';

/// Die anpassbaren Verzeichnisse: Aussaat, Änderung, Rückfall.
///
/// Die Verzeichnisse liegen als statischer Zustand in den Modellklassen –
/// deshalb setzt jeder Test sie hinterher zurück, sonst trüge der nächste die
/// Einstellungen des vorigen mit sich.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = PersonalizationService();

  Future<Database> frischeDb() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 7),
    );
    await DatabaseService.createPersonalizationTables(db);
    dienst.databaseOverride = db;
    addTearDown(() async {
      dienst.databaseOverride = null;
      dienst.resetForTests();
      await db.close();
    });
    return db;
  }

  group('Aussaat', () {
    test('die Ablegerarten stehen im Verzeichnis', () async {
      // Bis Build 94 fehlten sie in der Aussaat: Der Imker konnte eine Art
      // umbenennen oder ausblenden, und es gab keine Zeile, in die das
      // hätte geschrieben werden können.
      await frischeDb();
      await dienst.load();

      final arten = dienst.entries(Catalogs.nucleusKind);
      expect(arten.map((e) => e.key), NucleusKinds.defaultAll);
      expect(arten.first.label,
          NucleusKinds.defaultLabels[NucleusKinds.defaultAll.first]);
      expect(arten.every((e) => e.builtIn), isTrue);
    });

    test('die Volksarten stehen im Verzeichnis, und Umbenennen zieht mit',
        () async {
      // Vor Build 95 war die Art ein freies Textfeld. Jetzt entscheidet die
      // Reihenfolge im Verzeichnis, wie die Völker unter einem Stand stehen –
      // und die Beschriftung, was am Volk steht.
      await frischeDb();
      await dienst.load();

      final arten = dienst.entries(Catalogs.hiveKind);
      expect(arten.map((e) => e.key), HiveKinds.defaultAll);
      expect(HiveKinds.all, HiveKinds.defaultAll);

      final wirtschaft = dienst.entry(Catalogs.hiveKind, HiveKinds.production)!;
      await dienst.save(wirtschaft.copyWith(label: 'Standvolk'));

      expect(HiveKinds.labelOf(HiveKinds.production), 'Standvolk',
          reason: 'am Volk steht weiter der Schlüssel, angezeigt wird '
              'der neue Name');
      expect(HiveKinds.all, HiveKinds.defaultAll,
          reason: 'umbenennen ist kein Umsortieren');
    });

    test('eine Art, die an Völkern steht, lässt sich nicht löschen',
        () async {
      // Wäre die Zeile weg, stünde am Volk der nackte Schlüssel und ließe
      // sich nie wieder umbenennen.
      final db = await frischeDb();
      await dienst.load();
      // Dieses Blatt baut nur die Verzeichnistabellen – `hives` braucht es
      // sonst nicht, hier aber für die Zählung der Benutzung.
      await db.execute('CREATE TABLE hives (id TEXT PRIMARY KEY, '
          'qr_id TEXT, kind TEXT, created_at TEXT)');
      await db.insert('hives', {
        'id': 'v1',
        'qr_id': 'qr-v1',
        'kind': HiveKinds.production,
        'created_at': DateTime(2026, 1, 1).toIso8601String(),
      });

      expect((await dienst.usageCounts(Catalogs.hiveKind))[
          HiveKinds.production], 1);
      expect(await dienst.remove(Catalogs.hiveKind, HiveKinds.production),
          isFalse);
      expect(HiveKinds.all, contains(HiveKinds.production));
    });

    test('legt jedes Verzeichnis mit der Werkseinstellung an', () async {
      final db = await frischeDb();
      await dienst.load();

      for (final verzeichnis in Catalogs.all) {
        final vorgabe = CatalogDefaults.of(verzeichnis);
        final gesaet = dienst.entries(verzeichnis);
        expect(gesaet.length, vorgabe.length, reason: verzeichnis);
        for (var i = 0; i < vorgabe.length; i++) {
          expect(gesaet[i].key, vorgabe[i].key, reason: '$verzeichnis[$i]');
          expect(gesaet[i].label, vorgabe[i].label, reason: '$verzeichnis[$i]');
          expect(gesaet[i].builtIn, isTrue, reason: '$verzeichnis[$i]');
        }
      }
      expect(await db.query('catalog_entries'),
          hasLength(CatalogDefaults.all().length));
    });

    test('ein zweiter Start ändert nichts und verdoppelt nichts', () async {
      final db = await frischeDb();
      await dienst.load();
      final nachErstem = await db.query('catalog_entries');
      await dienst.load();

      expect((await db.query('catalog_entries')).toString(),
          nachErstem.toString());
    });

    test('rührt eine Änderung von mir nicht an', () async {
      await frischeDb();
      await dienst.load();
      final geimpft = dienst.entry(Catalogs.honeyState, HoneyStates.seeded)!;
      await dienst.save(geimpft.copyWith(label: 'angestellt, rühren!'));

      // Noch ein Start: die Aussaat darf nicht zurückschlagen.
      await dienst.load();

      expect(HoneyStates.labelOf(HoneyStates.seeded), 'angestellt, rühren!');
    });

    test('ergänzt einen Eintrag, der in der Tabelle fehlt', () async {
      // So kommen Einträge an, die eine neue Fassung der App mitbringt.
      final db = await frischeDb();
      await dienst.load();
      await db.delete('catalog_entries',
          where: 'catalog = ? AND entry_key = ?',
          whereArgs: [Catalogs.honeyState, HoneyStates.feedHoney]);

      await dienst.load();

      expect(dienst.entry(Catalogs.honeyState, HoneyStates.feedHoney),
          isNotNull);
    });
  });

  group('Was eine Änderung bewirkt', () {
    test('eine neue Beschriftung kommt in der App an', () async {
      await frischeDb();
      await dienst.load();
      final sorte = dienst.entry(Catalogs.honeyVariety, HoneyVarieties.rape)!;

      await dienst.save(sorte.copyWith(label: 'Rapshonig, cremig'));

      expect(HoneyVarieties.labelOf(HoneyVarieties.rape), 'Rapshonig, cremig');
      // Der Schlüssel bleibt – alte Eimer zeigen weiter aufs Richtige.
      expect(HoneyVarieties.all, contains('RA'));
    });

    test('ein zusätzlicher Schritt verlängert die Kette', () async {
      await frischeDb();
      await dienst.load();

      await dienst.save(CatalogEntry(
        catalog: Catalogs.honeyState,
        key: 'waermeschrank',
        label: 'im Wärmeschrank',
        // Zwischen „geimpft" (2) und „abfüllfertig" (3).
        sortOrder: 2,
      ));
      await dienst.reorder(Catalogs.honeyState, [
        HoneyStates.extracted,
        HoneyStates.seeded,
        'waermeschrank',
        HoneyStates.readyToBottle,
        ...HoneyStates.defaultAside,
      ]);

      expect(HoneyStates.steps, [
        HoneyStates.extracted,
        HoneyStates.seeded,
        'waermeschrank',
        HoneyStates.readyToBottle,
      ]);
      expect(HoneyStates.ticksOf('waermeschrank'), 3);
      expect(HoneyStates.ticksOf(HoneyStates.readyToBottle), 4);
      // Der neue Schritt nimmt die vorherigen mit.
      expect(HoneyStates.isDone('waermeschrank', HoneyStates.seeded), isTrue);
      expect(HoneyStates.isDone('waermeschrank', HoneyStates.readyToBottle),
          isFalse);
      // Und die Striche wachsen von selbst mit.
      expect(HoneyStates.strokeHint('waermeschrank'), '|||');
      expect(HoneyStates.strokeHint(HoneyStates.readyToBottle), '||||');
    });

    test('ein zusätzlicher Schritt schiebt die Abzweige nicht in die Kette',
        () async {
      // Sie stehen hinten im Verzeichnis, aber nicht, weil sie hinten
      // stehen: [HoneyStates.isAside] hält sie heraus, auch wenn jemand sie
      // nach vorn zieht.
      await frischeDb();
      await dienst.load();

      await dienst.reorder(Catalogs.honeyState, [
        HoneyStates.feedHoney,
        HoneyStates.extracted,
        HoneyStates.empty,
        HoneyStates.seeded,
        HoneyStates.otherUse,
        HoneyStates.readyToBottle,
      ]);

      expect(HoneyStates.steps, [
        HoneyStates.extracted,
        HoneyStates.seeded,
        HoneyStates.readyToBottle,
      ]);
    });

    test('ein ausgeblendeter Eintrag verlässt die Auswahl, nicht die Daten',
        () async {
      await frischeDb();
      await dienst.load();
      final heide = dienst.entry(Catalogs.honeyVariety, HoneyVarieties.heather)!;

      await dienst.save(heide.copyWith(archived: true));

      expect(HoneyVarieties.all, isNot(contains(HoneyVarieties.heather)));
      // Ein alter Eimer mit dieser Sorte zeigt weiter seinen Namen.
      expect(HoneyVarieties.labelOf(HoneyVarieties.heather), 'Heide');
      expect(HoneyVarieties.isKnown(HoneyVarieties.heather), isTrue);
    });

    test('ein ausgeblendeter Zustand verbiegt alte Eimer nicht', () async {
      await frischeDb();
      await dienst.load();
      final geimpft = dienst.entry(Catalogs.honeyState, HoneyStates.seeded)!;

      await dienst.save(geimpft.copyWith(archived: true));

      expect(HoneyStates.steps, isNot(contains(HoneyStates.seeded)));
      // Der Eimer, der darauf steht, behält Beschriftung und Zustand.
      expect(HoneyStates.normalize(HoneyStates.seeded), HoneyStates.seeded);
      expect(
          HoneyStates.labelOf(HoneyStates.seeded), 'geimpft – täglich rühren');
    });

    test('ein Werkseintrag lässt sich nicht löschen', () async {
      await frischeDb();
      await dienst.load();

      expect(await dienst.remove(Catalogs.honeyState, HoneyStates.seeded),
          isFalse);
      expect(dienst.entry(Catalogs.honeyState, HoneyStates.seeded), isNotNull);
    });

    test('ein selbst angelegter Eintrag lässt sich löschen', () async {
      await frischeDb();
      await dienst.load();
      await dienst.save(const CatalogEntry(
        catalog: Catalogs.honeyVariety,
        key: 'LÖ',
        label: 'Löwenzahn',
        sortOrder: 99,
      ));
      expect(HoneyVarieties.all, contains('LÖ'));

      expect(await dienst.remove(Catalogs.honeyVariety, 'LÖ'), isTrue);
      expect(HoneyVarieties.all, isNot(contains('LÖ')));
    });

    test('Zurücksetzen holt die Werkseinstellung zurück', () async {
      final db = await frischeDb();
      await dienst.load();
      final geimpft = dienst.entry(Catalogs.honeyState, HoneyStates.seeded)!;
      await dienst.save(geimpft.copyWith(label: 'irgendwas'));
      await dienst.save(const CatalogEntry(
        catalog: Catalogs.honeyState,
        key: 'erfunden',
        label: 'erfunden',
        sortOrder: 50,
      ));

      await dienst.resetToDefaults(Catalogs.honeyState);

      expect(HoneyStates.labelOf(HoneyStates.seeded),
          'geimpft – täglich rühren');
      expect(HoneyStates.steps, HoneyStates.defaultSteps);
      // Nicht nur das, was die Modelle ohne Einträge ohnehin sagen:
      // Die Werkseinträge müssen wirklich wieder in der Datenbank
      // stehen. Sät das Zurücksetzen nichts nach, fände der Imker beim
      // nächsten Öffnen eine leere Liste vor.
      expect(dienst.entries(Catalogs.honeyState).map((e) => e.key),
          CatalogDefaults.of(Catalogs.honeyState).map((e) => e.key),
          reason: 'Nach dem Zurücksetzen steht jeder Werkseintrag wieder '
              'da, in seiner Reihenfolge');
      // Und zwar als Zeile in der Datenbank, nicht nur als Rückfall der
      // Modelle: Ohne Zeile griffe das nächste Umbenennen ins Leere, und
      // der Imker sähe seinen neuen Namen nirgends.
      final reihen = await db.query('catalog_entries',
          where: 'catalog = ?', whereArgs: [Catalogs.honeyState]);
      expect(reihen.length, CatalogDefaults.of(Catalogs.honeyState).length,
          reason: 'Jeder Werkseintrag steht wieder als Zeile da — ohne '
              'Zeile gälte zwar die Werkseinstellung, aber ein Umbenennen '
              'legte eine Zeile an, die niemand gesehen hat');
      expect(reihen.any((r) => r['entry_key'] == 'erfunden'), isFalse,
          reason: 'Und das selbst Angelegte ist wirklich weg, nicht nur '
              'unsichtbar');
    });
  });

  group('Wenn nichts zu laden ist', () {
    test('ohne Datenbank gilt die Werkseinstellung', () async {
      // Keine Tabellen, kein Schema – load() darf nicht durchschlagen.
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
      dienst.databaseOverride = db;
      addTearDown(() async {
        dienst.databaseOverride = null;
        dienst.resetForTests();
        await db.close();
      });

      await dienst.load();

      expect(dienst.isLoaded, isFalse);
      expect(HoneyStates.steps, HoneyStates.defaultSteps);
      expect(HoneyStates.labelOf(HoneyStates.seeded),
          'geimpft – täglich rühren');
    });

    test('eine leere Tabelle gilt wie die Werkseinstellung', () async {
      final db = await frischeDb();
      await db.delete('catalog_entries');

      expect(dienst.entries(Catalogs.honeyState).map((e) => e.key),
          CatalogDefaults.of(Catalogs.honeyState).map((e) => e.key));
      expect(HoneyStates.steps, HoneyStates.defaultSteps);
    });

    test('eine Kette ohne sichtbaren Schritt bleibt die Werkseinstellung',
        () async {
      // Alle Haken ausgeblendet wäre eine App, an der man nichts mehr
      // abhaken kann.
      await frischeDb();
      await dienst.load();
      for (final schritt in HoneyStates.defaultSteps) {
        final e = dienst.entry(Catalogs.honeyState, schritt)!;
        await dienst.save(e.copyWith(archived: true));
      }

      expect(HoneyStates.steps, HoneyStates.defaultSteps);
    });
  });

  group('Einstellbare Zahlen', () {
    test('ohne Eintrag gilt die Vorgabe', () async {
      await frischeDb();
      await dienst.load();

      expect(dienst.number(AppNumbers.warmerFirstHours, 48), 48);
    });

    test('ein gesetzter Wert kommt zurück, auch nach neuem Laden', () async {
      await frischeDb();
      await dienst.load();

      await dienst.setNumber(AppNumbers.warmerFirstHours, 36);
      expect(dienst.number(AppNumbers.warmerFirstHours, 48), 36);

      await dienst.load();
      expect(dienst.number(AppNumbers.warmerFirstHours, 48), 36);
    });

    test('ein unlesbarer Wert fällt auf die Vorgabe zurück', () async {
      final db = await frischeDb();
      await db.insert('app_settings',
          {'name': AppNumbers.warmerFirstHours, 'value': 'bald'});

      await dienst.load();

      expect(dienst.number(AppNumbers.warmerFirstHours, 48), 48);
    });
  });

  group('Buchungsgründe tragen eine Richtung', () {
    test('die Werkseinstellung behält ihre beiden Listen genau', () async {
      await frischeDb();
      await dienst.load();

      expect(StockReasons.inbound, [
        StockReasons.purchase,
        StockReasons.harvest,
        StockReasons.bottling,
        StockReasons.transfer,
        StockReasons.correction,
      ]);
      expect(StockReasons.outbound, [
        StockReasons.sale,
        StockReasons.consumption,
        StockReasons.ownUse,
        StockReasons.loss,
        StockReasons.bottling,
        StockReasons.transfer,
        StockReasons.correction,
      ]);

      // Zur Hand wählt man die Umlagerung nicht: Sie entsteht paarweise,
      // und eine Hälfte allein würde den Gesamtbestand verschieben.
      expect(StockReasons.manualInbound, isNot(contains(StockReasons.transfer)));
      expect(
          StockReasons.manualOutbound, isNot(contains(StockReasons.transfer)));
    });

    test('ein eigener Grund landet in der Liste seiner Richtung', () async {
      await frischeDb();
      await dienst.load();

      await dienst.save(const CatalogEntry(
        catalog: Catalogs.stockReason,
        key: 'messe',
        label: 'Messeverkauf',
        sortOrder: 99,
        direction: CatalogDirections.outbound,
      ));

      expect(StockReasons.outbound, contains('messe'));
      expect(StockReasons.inbound, isNot(contains('messe')));
      expect(StockReasons.directionOf('messe'), CatalogDirections.outbound);
    });
  });

  group('Anlegen und zählen', () {
    /// Eine Datenbank, die auch die Datentabellen kennt – nur damit lässt
    /// sich zählen, wer einen Eintrag benutzt.
    Future<Database> dbMitDaten() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 7),
      );
      await DatabaseService.createPersonalizationTables(db);
      await DatabaseService.createStockTables(db);
      dienst.databaseOverride = db;
      addTearDown(() async {
        dienst.databaseOverride = null;
        dienst.resetForTests();
        await db.close();
      });
      return db;
    }

    var zaehler = 0;
    Future<void> eimerMit(Database db, String sorte, String zustand) {
      final nr = ++zaehler;
      return db.insert('honey_buckets', {
          'id': 'b$nr',
          'code': '$sorte-${nr.toString().padLeft(3, '0')}',
          'number': nr,
          'variety': sorte,
          'harvest_date': DateTime(2026, 7, 1).toIso8601String(),
          'filled_kg': 25.0,
          'state': zustand,
          'created_at': DateTime(2026, 7, 1).toIso8601String(),
      });
    }

    test('aus der Beschriftung wird ein brauchbarer Schlüssel', () {
      expect(PersonalizationService.keyFromLabel('Messeverkauf'),
          'messeverkauf');
      expect(PersonalizationService.keyFromLabel('Für Bekannte'),
          'fuer_bekannte');
      expect(PersonalizationService.keyFromLabel('  Löwenzahn / Mai  '),
          'loewenzahn_mai');
      expect(PersonalizationService.keyFromLabel('Größe 500g'),
          'groesse_500g');
      // Nichts Verwertbares darf keinen leeren Schlüssel ergeben.
      expect(PersonalizationService.keyFromLabel('???'), 'eigener');
    });

    test('ein mitgegebener Schlüssel bleibt, wie er geschrieben ist', () {
      expect(PersonalizationService.keyAsGiven('LZ'), 'LZ');
      expect(PersonalizationService.keyAsGiven('  lz  '), 'lz');
      expect(PersonalizationService.keyAsGiven('L-Z!'), 'LZ');
      expect(PersonalizationService.keyAsGiven('!!'), 'eigener');
    });

    test('eine eigene Sorte ist sofort als Code gültig', () async {
      // Die Kamera und die Eingabe von Hand prüfen gegen das Verzeichnis –
      // eine neue Sorte muss dort ankommen, sonst wäre ihr Eimer nicht
      // auffindbar.
      await frischeDb();
      await dienst.load();
      expect(BucketCode.isWellFormed('LZ-001'), isFalse);

      await dienst.add(Catalogs.honeyVariety, key: 'LZ', label: 'Löwenzahn');

      expect(BucketCode.isWellFormed('LZ-001'), isTrue);
      expect(BucketCode.format('LZ', 1, 2026), 'LZ-26-001');
    });

    test('eine geänderte Stundenzahl gilt sofort', () async {
      await frischeDb();
      await dienst.load();
      addTearDown(HoneyWarmer.useDefaults);
      expect(HoneyWarmer.firstHours, HoneyWarmer.defaultFirstHours);

      await dienst.setNumber(AppNumbers.warmerFirstHours, 36);

      // Sofort, nicht erst beim nächsten Start: der Bildschirm zeigt die
      // Zahl unmittelbar nach dem Speichern an.
      expect(HoneyWarmer.firstHours, 36);
      expect(dienst.number(AppNumbers.warmerFirstHours, 48), 36);

      // Und sie übersteht den Neustart.
      dienst.resetForTests();
      await dienst.load();
      expect(HoneyWarmer.firstHours, 36);
    });

    test('die Frist für eine fehlende Rechnung gilt genauso sofort',
        () async {
      await frischeDb();
      await dienst.load();
      addTearDown(OrderInvoiceDeadline.useDefaults);
      expect(OrderInvoiceDeadline.days, OrderInvoiceDeadline.defaultDays);

      await dienst.setNumber(AppNumbers.invoiceGraceDays, 10);
      expect(OrderInvoiceDeadline.days, 10);

      dienst.resetForTests();
      await dienst.load();
      expect(OrderInvoiceDeadline.days, 10);
    });

    test('die Tara-Grenze am Eimer gilt genauso sofort', () async {
      await frischeDb();
      await dienst.load();
      addTearDown(BucketRemainder.useDefaults);
      expect(BucketRemainder.grams, BucketRemainder.defaultG);

      await dienst.setNumber(AppNumbers.remainderG, 900);

      // Die Mutation, die das fangen soll: `_apply` liest den Schlüssel
      // nicht. Dann stünde die Zahl in den Einstellungen und wirkte nie.
      expect(BucketRemainder.grams, 900);
      expect(BucketRemainder.kg, 0.9);

      dienst.resetForTests();
      await dienst.load();
      expect(BucketRemainder.grams, 900);
    });

    test('eine unbrauchbare Tara-Grenze fällt auf die Vorgabe zurück',
        () async {
      final db = await frischeDb();
      await db.insert(
          'app_settings', {'name': AppNumbers.remainderG, 'value': '0'});
      addTearDown(BucketRemainder.useDefaults);

      await dienst.load();

      // Null Gramm wäre keine Grenze – dann wäre der Haken nie vorbelegt.
      expect(BucketRemainder.grams, BucketRemainder.defaultG);
    });

    test('eine unbrauchbare Frist fällt auf die Vorgabe zurück', () async {
      final db = await frischeDb();
      await db.insert('app_settings',
          {'name': AppNumbers.invoiceGraceDays, 'value': '0'});
      addTearDown(OrderInvoiceDeadline.useDefaults);

      await dienst.load();

      // Eine Frist von null Tagen wäre keine – dann stünde an jeder
      // Lieferung vom selben Tag schon „zu spät".
      expect(OrderInvoiceDeadline.days, OrderInvoiceDeadline.defaultDays);
    });

    test('derselbe Schlüssel wird durchgezählt', () {
      expect(PersonalizationService.freeKey('raps', {}), 'raps');
      expect(PersonalizationService.freeKey('raps', {'raps'}), 'raps_2');
      expect(PersonalizationService.freeKey('raps', {'raps', 'raps_2'}),
          'raps_3');
    });

    test('ein neuer Eintrag hängt sich hinten an', () async {
      await frischeDb();
      await dienst.load();
      final vorher = dienst.entries(Catalogs.hiveActionType);

      final eintrag = await dienst
          .add(Catalogs.hiveActionType, label: 'Waben umhängen');

      expect(eintrag.key, 'waben_umhaengen');
      expect(eintrag.builtIn, isFalse);
      final nachher = dienst.entries(Catalogs.hiveActionType);
      expect(nachher.length, vorher.length + 1);
      expect(nachher.last.key, eintrag.key);
      // Und er ist in der App angekommen, nicht nur in der Tabelle.
      expect(HiveActionTypes.all, contains(eintrag.key));
      expect(HiveActionTypes.labelOf(eintrag.key), 'Waben umhängen');
    });

    test('eine eigene Sorte behält ihr Kürzel als Schlüssel', () async {
      await frischeDb();
      await dienst.load();

      final eintrag = await dienst.add(Catalogs.honeyVariety,
          key: 'LZ', label: 'Löwenzahn');

      // Das Kürzel steht auf dem Eimer – es darf weder aus der
      // Beschriftung gebildet noch kleingeschrieben werden, sonst stünde
      // auf dem nächsten Eimer `lz-001` neben `SO-042`.
      expect(eintrag.key, 'LZ');
      expect(HoneyVarieties.labelOf('LZ'), 'Löwenzahn');
      expect(HoneyVarieties.all, contains('LZ'));
    });

    test('gezählt wird, was in den Daten steht', () async {
      final db = await dbMitDaten();
      await dienst.load();
      await eimerMit(db, HoneyVarieties.summer, HoneyStates.extracted);
      await eimerMit(db, HoneyVarieties.summer, HoneyStates.seeded);
      await eimerMit(db, HoneyVarieties.rape, HoneyStates.seeded);

      final sorten = await dienst.usageCounts(Catalogs.honeyVariety);
      expect(sorten[HoneyVarieties.summer], 2);
      expect(sorten[HoneyVarieties.rape], 1);
      expect(sorten[HoneyVarieties.lime], isNull);

      final zustaende = await dienst.usageCounts(Catalogs.honeyState);
      expect(zustaende[HoneyStates.seeded], 2);
      expect(zustaende[HoneyStates.extracted], 1);
    });

    test('der Verlauf zählt mit', () async {
      final db = await dbMitDaten();
      await dienst.load();
      await db.insert('honey_bucket_events', {
        'id': 'e1',
        'bucket_id': 'b1',
        'date': DateTime(2026, 7, 2).toIso8601String(),
        'kind': HoneyEventKinds.state,
        'state': HoneyStates.stirred,
        'created_at': DateTime(2026, 7, 2).toIso8601String(),
      });

      final zustaende = await dienst.usageCounts(Catalogs.honeyState);
      expect(zustaende[HoneyStates.stirred], 1,
          reason: 'ein gelöschter Zustand machte alte Verlaufszeilen '
              'unlesbar');
    });

    test('ohne Datentabellen zählt nichts und stürzt nichts', () async {
      // Auf einer frischen Installation gibt es die Tabellen noch nicht.
      await frischeDb();
      await dienst.load();
      expect(await dienst.usageCounts(Catalogs.honeyState), isEmpty);
    });

    test('ein benutzter eigener Eintrag wird nicht gelöscht', () async {
      final db = await dbMitDaten();
      await dienst.load();
      final eintrag =
          await dienst.add(Catalogs.honeyVariety, key: 'LZ', label: 'Löwenzahn');
      await eimerMit(db, eintrag.key, HoneyStates.extracted);

      expect(await dienst.remove(Catalogs.honeyVariety, eintrag.key), isFalse,
          reason: 'sonst zeigte der Eimer nur noch den nackten Schlüssel');
      expect(dienst.entry(Catalogs.honeyVariety, eintrag.key), isNotNull);

      // Ausblenden geht dagegen immer.
      await dienst.save(eintrag.copyWith(archived: true));
      expect(dienst.entries(Catalogs.honeyVariety, withArchived: false)
          .map((e) => e.key), isNot(contains(eintrag.key)));
      expect(HoneyVarieties.labelOf(eintrag.key), 'Löwenzahn',
          reason: 'am alten Eimer bleibt die Beschriftung lesbar');
    });

    test('ein unbenutzter eigener Eintrag darf weg', () async {
      await dbMitDaten();
      await dienst.load();
      final eintrag =
          await dienst.add(Catalogs.honeyVariety, key: 'LZ', label: 'Löwenzahn');

      expect(await dienst.remove(Catalogs.honeyVariety, eintrag.key), isTrue);
      expect(dienst.entry(Catalogs.honeyVariety, eintrag.key), isNull);
    });
  });

  group('Bildschirme zurücksetzen', () {
    test('ein Bildschirm kommt an seinen Werksplatz zurück', () async {
      // Der Imker hat die Völker ausgeblendet. Nach dem Zurücksetzen muss
      // der Knopf wieder unten in der Leiste stehen, sonst findet er ihn nur
      // noch über „Mehr" – oder gar nicht.
      await frischeDb();
      await dienst.load();
      final werk = CatalogDefaults.of(Catalogs.screen)
          .firstWhere((e) => e.key == ScreenRegistry.hives);

      await dienst.saveScreenPlaces([
        (key: ScreenRegistry.hives, group: ScreenGroups.hidden),
      ]);
      expect(ScreenPlaces.groupOf(ScreenRegistry.hives), ScreenGroups.hidden);

      await dienst.resetScreenPlaces();

      final nachher = dienst.entry(Catalogs.screen, ScreenRegistry.hives)!;
      expect(nachher.grouping, werk.grouping,
          reason: 'die Völker müssen wieder unten in der Leiste stehen, '
              'sonst fehlt der Knopf dort und steht nur noch in „Mehr“');
      expect(nachher.sortOrder, werk.sortOrder,
          reason: 'an der Stelle innerhalb der Leiste, nicht irgendwo '
              'dahinter');
    });

    test('ein eigener Name am Bildschirm ist danach weg', () async {
      // Am Gerät: „Meine Völker" steht unten in der Leiste. Nach dem
      // Zurücksetzen soll wieder der Werksname dastehen, damit der Imker
      // ihn in der Anleitung findet.
      await frischeDb();
      await dienst.load();
      final werk = CatalogDefaults.of(Catalogs.screen)
          .firstWhere((e) => e.key == ScreenRegistry.hives);
      final eigener = dienst.entry(Catalogs.screen, ScreenRegistry.hives)!;
      await dienst.save(eigener.copyWith(label: 'Meine Völker'));
      expect(ScreenPlaces.labelOf(ScreenRegistry.hives), 'Meine Völker');

      await dienst.resetScreenPlaces();

      expect(ScreenPlaces.labelOf(ScreenRegistry.hives), werk.label,
          reason: 'sonst steht unten ein Name, den die Anleitung nicht kennt');
    });

    test('eine selbst angelegte Gruppe verschwindet', () async {
      // Am Gerät: „Meins" steht als Überschrift in „Mehr". Nach dem
      // Zurücksetzen darf sie nicht mehr da sein, sonst gäbe es zwei
      // Stände der Gruppen – einen eingerichteten und einen vergessenen.
      await frischeDb();
      await dienst.load();
      await dienst.add(Catalogs.screenGroup, label: 'Meins');
      expect(
          dienst.entries(Catalogs.screenGroup).map((e) => e.key),
          contains('meins'));

      await dienst.resetScreenPlaces();

      expect(
          dienst.entries(Catalogs.screenGroup).map((e) => e.key),
          CatalogDefaults.of(Catalogs.screenGroup).map((e) => e.key),
          reason: 'nur die Werksgruppen dürfen nach dem Zurücksetzen da '
              'sein, eine eigene Überschrift bliebe als Rest stehen');
    });

    test('andere Verzeichnisse bleiben unberührt', () async {
      // Wer die Bildschirme zurücksetzt, will nicht seine Honigzustände
      // verlieren – die hat er mühsam eingerichtet.
      await frischeDb();
      await dienst.load();
      final geimpft = dienst.entry(Catalogs.honeyState, HoneyStates.seeded)!;
      await dienst.save(geimpft.copyWith(label: 'Honig rührt sich'));

      await dienst.resetScreenPlaces();

      expect(HoneyStates.labelOf(HoneyStates.seeded), 'Honig rührt sich',
          reason: 'das Zurücksetzen der Bildschirme löschte sonst die '
              'eigenen Honigzustände');
    });
  });
}
