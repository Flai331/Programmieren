import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/stock_service.dart';

/// Was beim Abfüllen aus dem Lager geht.
///
/// Der Anlass: bis Build 22 buchte das Abfüllen nur die gefüllten Gläser zu
/// und das Leergut ab. Etiketten und Gewährverschlüsse kamen nicht vor,
/// obwohl sie bei jedem Glas mit draufgehen – der Bestand war damit immer
/// falsch. Und der Dialog ließ jedes beliebige Glas wählen: ein Eimer
/// Sommerblüte konnte in den Raps-Posten laufen.
///
/// Geprüft wird beides an einer Stelle: die Rechnung ohne Datenbank
/// ([HoneyService.planBookings]) und dass [HoneyService.bottle] genau das
/// bucht, was die Rechnung ausgibt.

StockItemModel _posten({
  required String id,
  required String name,
  required String gruppe,
  String? sorte,
  int? groesse,
}) =>
    StockItemModel(
      id: id,
      name: name,
      category: gruppe,
      unit: 'Stk',
      variety: sorte,
      jarSizeG: groesse,
      createdAt: DateTime(2026, 3, 1),
    );

BottlingRuleModel _regel({
  required String id,
  required String slot,
  int groesse = 500,
  String? postenId,
  double jeGlas = 1,
  int reihenfolge = 0,
}) =>
    BottlingRuleModel(
      id: id,
      jarSizeG: groesse,
      slot: slot,
      itemId: postenId,
      quantityPerJar: jeGlas,
      sortOrder: reihenfolge,
      createdAt: DateTime(2026, 11, 29),
    );

HoneyBucketModel _eimer({
  String variety = HoneyVarieties.summer,
  String? varietyName,
  double filledKg = 60,
  String state = HoneyStates.readyToBottle,
}) =>
    HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: variety,
      varietyName: varietyName,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 60,
      filledKg: filledKg,
      state: state,
      createdAt: DateTime(2026, 7, 14, 18),
    );

/// Das Lager, in dem alles da ist, was eine 500-g-Abfüllung braucht – und
/// einiges, was absichtlich *nicht* passt: die falsche Sorte und die falsche
/// Größe stehen daneben, damit ein Treffer etwas beweist.
List<StockItemModel> _vollesLager() => [
      _posten(
          id: 'glas-so-500',
          name: 'Sommerblüte 500 g',
          gruppe: StockCategories.honey,
          sorte: HoneyVarieties.summer,
          groesse: 500),
      _posten(
          id: 'glas-fr-500',
          name: 'Frühblüte 500 g',
          gruppe: StockCategories.honey,
          sorte: HoneyVarieties.spring,
          groesse: 500),
      _posten(
          id: 'glas-so-250',
          name: 'Sommerblüte 250 g',
          gruppe: StockCategories.honey,
          sorte: HoneyVarieties.summer,
          groesse: 250),
      _posten(
          id: 'leer-500',
          name: 'Leergläser 500 g',
          gruppe: StockCategories.jars,
          groesse: 500),
      _posten(
          id: 'leer-250',
          name: 'Leergläser 250 g',
          gruppe: StockCategories.jars,
          groesse: 250),
      _posten(
          id: 'et-so-500',
          name: 'Etikett Sommerblüte 500 g',
          gruppe: StockCategories.labels,
          sorte: HoneyVarieties.summer,
          groesse: 500),
      _posten(
          id: 'et-fr-500',
          name: 'Etikett Frühblüte 500 g',
          gruppe: StockCategories.labels,
          sorte: HoneyVarieties.spring,
          groesse: 500),
      _posten(
          id: 'et-so-250',
          name: 'Etikett Sommerblüte 250 g',
          gruppe: StockCategories.labels,
          sorte: HoneyVarieties.summer,
          groesse: 250),
      _posten(
          id: 'vs-500',
          name: 'Gewährverschluss 500 g',
          gruppe: StockCategories.seals,
          groesse: 500),
      _posten(
          id: 'vs-250',
          name: 'Gewährverschluss 250 g',
          gruppe: StockCategories.seals,
          groesse: 250),
    ];

/// Die drei Rollen für 500 g, in der Reihenfolge des Vorschlags.
List<BottlingRuleModel> _dreiZeilen() => [
      _regel(id: 'r-leer', slot: BottlingSlots.emptyJar, reihenfolge: 0),
      _regel(id: 'r-et', slot: BottlingSlots.label, reihenfolge: 1),
      _regel(id: 'r-vs', slot: BottlingSlots.seal, reihenfolge: 2),
    ];

/// Die Zeile zu einer Vorgabe-Kennung – oder zum gefüllten Glas.
BottlingBooking _zeile(List<BottlingBooking> liste, String key) =>
    liste.firstWhere((b) => b.key == key,
        orElse: () => throw StateError('keine Zeile $key in $liste'));

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const plan = BottlingPlan(kg: 60, jars: 120, jarSizeG: 500);

  group('Eine Zeile der Vorgabe als Datensatz', () {
    test('eine fehlende Menge liest sich als eine je Glas', () {
      final zeile = BottlingRuleModel.fromMap({
        'id': 'r-1',
        'jar_size_g': 500,
        'slot': BottlingSlots.label,
        'created_at': DateTime(2026, 11, 29).toIso8601String(),
      });

      expect(zeile.quantityPerJar, 1);
      // Die Mutation, die das fangen soll: fehlende Menge als 0 lesen. Die
      // Zeile stünde dann in der Vorgabe und wäre stillschweigend
      // wirkungslos – ein Etikett, das nie abgebucht wird.
      expect(zeile.quantityPerJar, isNot(0));
      expect(zeile.quantityFor(120), 120);
      expect(zeile.isComplete, isTrue);
    });

    test('eine Zeile ohne Menge taugt nicht zum Buchen', () {
      expect(_regel(id: 'r', slot: BottlingSlots.label, jeGlas: 0).isComplete,
          isFalse);
      expect(_regel(id: 'r', slot: BottlingSlots.label, jeGlas: -1).isComplete,
          isFalse);
    });

    test('ein fester Posten ohne Posten taugt auch nicht', () {
      expect(_regel(id: 'r', slot: BottlingSlots.item).isComplete, isFalse,
          reason: 'so eine Zeile entsteht, wenn der Posten gelöscht wurde');
      expect(
          _regel(id: 'r', slot: BottlingSlots.item, postenId: 'karton')
              .isComplete,
          isTrue);
    });

    test('speichern und wieder lesen, Wert für Wert', () {
      final zeile = _regel(
          id: 'r-7',
          slot: BottlingSlots.item,
          groesse: 1000,
          postenId: 'karton',
          jeGlas: 1 / 12,
          reihenfolge: 3);

      final gelesen = BottlingRuleModel.fromMap(zeile.toMap());

      expect(gelesen.id, 'r-7');
      expect(gelesen.jarSizeG, 1000);
      expect(gelesen.slot, BottlingSlots.item);
      expect(gelesen.itemId, 'karton');
      expect(gelesen.quantityPerJar, closeTo(1 / 12, 0.000001));
      expect(gelesen.sortOrder, 3);
    });

    test('den festen Posten wieder loswerden', () {
      final zeile = _regel(
          id: 'r', slot: BottlingSlots.item, postenId: 'karton');

      final rolle =
          zeile.copyWith(slot: BottlingSlots.label, clearItemId: true);

      expect(rolle.itemId, isNull,
          reason: 'ohne das bliebe die Posten-Id an einer Rolle hängen');
      expect(rolle.isItem, isFalse);
    });
  });

  group('Die Vorgabe wird je Glasgröße aufgelöst', () {
    List<BottlingBooking> rechnen({
      List<BottlingRuleModel>? zeilen,
      List<StockItemModel>? lager,
      String sorte = HoneyVarieties.summer,
      String? sortenName,
      Map<String, String> gewaehlt = const {},
    }) =>
        HoneyService.planBookings(
          plan: plan,
          variety: sorte,
          jarSizeG: 500,
          rules: zeilen ?? _dreiZeilen(),
          items: lager ?? _vollesLager(),
          varietyLabel: sortenName,
          chosen: gewaehlt,
        );

    test('das gefüllte Glas kommt zu, die Vorgabe geht ab', () {
      final buchungen = rechnen();

      expect(buchungen, hasLength(4), reason: 'Glas plus drei Zeilen');

      final glas = _zeile(buchungen, BottlingBooking.targetKey);
      expect(buchungen.first.isTarget, isTrue,
          reason: 'das Glas steht zuerst, es ist der Zweck der Abfüllung');
      expect(glas.item?.id, 'glas-so-500');
      expect(glas.isInbound, isTrue);
      // Die Mutation, die das fangen soll: das Honigglas als Abgang buchen.
      // Dann stünde hier -120, und der Bestand liefe ins Minus.
      expect(glas.signedQuantity, 120);

      for (final key in ['r-leer', 'r-et', 'r-vs']) {
        final zeile = _zeile(buchungen, key);
        expect(zeile.isInbound, isFalse, reason: '$key ist ein Abgang');
        expect(zeile.quantity, 120);
        expect(zeile.signedQuantity, -120);
        expect(zeile.isBookable, isTrue);
        expect(zeile.gap, isNull);
      }

      expect(_zeile(buchungen, 'r-leer').item?.id, 'leer-500');
      expect(_zeile(buchungen, 'r-vs').item?.id, 'vs-500');
    });

    test('das Etikett wird über Sorte UND Größe gefunden', () {
      final etikett = _zeile(rechnen(), 'r-et');

      expect(etikett.item?.id, 'et-so-500');
      // Die beiden Mutationen, die das fangen soll: nur über die Größe
      // aufgelöst (dann wäre auch das Frühblüten-Etikett ein Treffer, und
      // bei zwei Treffern würde gefragt statt gebucht), oder nur über die
      // Sorte (dann käme das 250-g-Etikett in Frage).
      expect(etikett.item?.id, isNot('et-fr-500'));
      expect(etikett.item?.id, isNot('et-so-250'));
      expect(etikett.candidates, isEmpty,
          reason: 'genau einer passt, da gibt es nichts zu fragen');
    });

    test('der Verschluss hängt nur an der Größe, nicht an der Sorte', () {
      // Derselbe Verschluss für Frühblüte: eine Sorte, die es als Etikett in
      // 500 g auch gibt, damit der Unterschied allein am Verschluss liegt.
      final frueh = rechnen(sorte: HoneyVarieties.spring);

      expect(_zeile(frueh, 'r-vs').item?.id, 'vs-500');
      expect(_zeile(frueh, 'r-et').item?.id, 'et-fr-500');
      expect(_zeile(frueh, BottlingBooking.targetKey).item?.id, 'glas-fr-500');
    });

    test('mehrere passende Posten: gefragt, nicht geraten', () {
      final lager = _vollesLager()
        ..add(_posten(
            id: 'vs-500-alt',
            name: 'Gewährverschluss 500 g (alte Charge)',
            gruppe: StockCategories.seals,
            groesse: 500));

      final zeile = _zeile(rechnen(lager: lager), 'r-vs');

      expect(zeile.item, isNull, reason: 'nicht den ersten nehmen');
      expect(zeile.isAmbiguous, isTrue);
      expect(zeile.candidates.map((i) => i.id),
          containsAll(['vs-500', 'vs-500-alt']));
      expect(zeile.isBookable, isFalse);
      expect(zeile.gap?.message, contains('2'));
      expect(zeile.gap?.canCreate, isFalse,
          reason: 'anlegen hilft nicht, wenn es schon zwei gibt');

      // Und wenn gewählt wurde, wird gebucht.
      final gewaehlt =
          _zeile(rechnen(lager: lager, gewaehlt: {'r-vs': 'vs-500-alt'}),
              'r-vs');
      expect(gewaehlt.item?.id, 'vs-500-alt');
      expect(gewaehlt.isBookable, isTrue);
      expect(gewaehlt.gap, isNull);
    });

    test('eine Wahl, die zu keinem Posten passt, bleibt eine Rückfrage', () {
      final lager = _vollesLager()
        ..add(_posten(
            id: 'vs-500-alt',
            name: 'Gewährverschluss 500 g (alte Charge)',
            gruppe: StockCategories.seals,
            groesse: 500));

      // Der gewählte Posten ist gelöscht worden, während der Dialog offenstand.
      final zeile = _zeile(
          rechnen(lager: lager, gewaehlt: {'r-vs': 'weg'}), 'r-vs');

      expect(zeile.item, isNull);
      expect(zeile.isBookable, isFalse);
    });

    test('fehlender Posten: Hinweis mit allem, was zum Anlegen fehlt', () {
      final ohneEtikett = _vollesLager()
          .where((i) => i.category != StockCategories.labels)
          .toList();

      final zeile = _zeile(rechnen(lager: ohneEtikett), 'r-et');

      expect(zeile.item, isNull);
      expect(zeile.isBookable, isFalse,
          reason: 'was nicht gefunden ist, lässt sich nicht buchen');
      expect(zeile.isAmbiguous, isFalse);
      expect(zeile.label, contains('Etikett'),
          reason: 'die Zeile muss sagen, *was* fehlt');
      expect(zeile.gap, isNotNull);
      expect(zeile.gap!.message, contains('fehlt'));
      expect(zeile.gap!.canCreate, isTrue);
      expect(zeile.gap!.category, StockCategories.labels);
      expect(zeile.gap!.variety, HoneyVarieties.summer);
      expect(zeile.gap!.jarSizeG, 500);

      // Die anderen Zeilen bleiben buchbar: eine Lücke hält nicht alles auf.
      expect(_zeile(rechnen(lager: ohneEtikett), 'r-leer').isBookable, isTrue);
    });

    test('auch das gefüllte Glas kann fehlen – ohne Sorte kein Verschweigen',
        () {
      final ohneGlas = _vollesLager()
          .where((i) => i.category != StockCategories.honey)
          .toList();

      final glas = _zeile(rechnen(lager: ohneGlas), BottlingBooking.targetKey);

      expect(glas.item, isNull);
      expect(glas.isBookable, isFalse);
      expect(glas.gap?.canCreate, isTrue);
      expect(glas.gap?.category, StockCategories.honey);
      expect(glas.gap?.variety, HoneyVarieties.summer);
      expect(glas.gap?.jarSizeG, 500);
    });

    test('der freie Sortenname steht im Hinweis', () {
      final ohneGlas = _vollesLager()
          .where((i) => i.category != StockCategories.honey)
          .toList();

      final glas = _zeile(
          rechnen(
              lager: ohneGlas,
              sorte: HoneyVarieties.other,
              sortenName: 'Methonig'),
          BottlingBooking.targetKey);

      expect(glas.label, contains('Methonig'),
          reason: 'bei „Sonstiges" hilft der Schlüssel XX niemandem');
    });

    test('Menge je Glas: zwei Etiketten, ein Karton je zwölf', () {
      final lager = _vollesLager()
        ..add(_posten(
            id: 'karton', name: 'Karton 12er', gruppe: StockCategories.other));

      final buchungen = rechnen(
        lager: lager,
        zeilen: [
          _regel(id: 'r-et', slot: BottlingSlots.label, jeGlas: 2),
          _regel(
              id: 'r-karton',
              slot: BottlingSlots.item,
              postenId: 'karton',
              jeGlas: 1 / 12,
              reihenfolge: 1),
        ],
      );

      expect(_zeile(buchungen, 'r-et').quantity, 240);
      // Die Mutation, die das fangen soll: `quantity_per_jar` ignorieren und
      // immer ein Stück je Glas buchen.
      expect(_zeile(buchungen, 'r-et').quantity, isNot(120));
      expect(_zeile(buchungen, 'r-karton').quantity, closeTo(10, 0.0001));
      expect(_zeile(buchungen, 'r-karton').item?.id, 'karton');
      expect(_zeile(buchungen, 'r-karton').label, 'Karton 12er');
    });

    test('ein gelöschter Posten macht die Zeile sichtbar kaputt', () {
      final buchungen = rechnen(zeilen: [
        _regel(id: 'r-weg', slot: BottlingSlots.item, postenId: 'gibt-es-nicht')
      ]);

      final zeile = _zeile(buchungen, 'r-weg');
      expect(zeile.item, isNull);
      expect(zeile.isBookable, isFalse);
      expect(zeile.gap, isNotNull,
          reason: 'still verschwinden darf die Zeile nicht');
      expect(zeile.gap!.canCreate, isFalse,
          reason: 'anlegen hilft nicht, die Vorgabe muss geändert werden');
    });

    test('ohne Vorgabe wird nur das Glas gebucht', () {
      final buchungen = rechnen(zeilen: const []);

      expect(buchungen, hasLength(1));
      expect(buchungen.single.isTarget, isTrue);
      expect(buchungen.single.signedQuantity, 120);
    });

    test('die Zeilen stehen in ihrer Reihenfolge, das Glas zuerst', () {
      final buchungen = rechnen(zeilen: [
        _regel(id: 'r-vs', slot: BottlingSlots.seal, reihenfolge: 2),
        _regel(id: 'r-leer', slot: BottlingSlots.emptyJar, reihenfolge: 0),
        _regel(id: 'r-et', slot: BottlingSlots.label, reihenfolge: 1),
      ]);

      expect(buchungen.map((b) => b.key).toList(),
          [BottlingBooking.targetKey, 'r-leer', 'r-et', 'r-vs']);
    });

    test('eine Zeile aus einer späteren Fassung wird nicht gebucht', () {
      final zeile = _zeile(
          rechnen(zeilen: [_regel(id: 'r-neu', slot: 'kiste-pro-palette')]),
          'r-neu');

      expect(zeile.isBookable, isFalse);
      expect(zeile.gap, isNotNull);
      expect(zeile.gap!.canCreate, isFalse);
    });

    test('ohne Gläser wird nichts gebucht', () {
      // 0,3 kg in 500-g-Gläser sind null Gläser: die Entnahme wird am Eimer
      // vermerkt, aber im Lager gibt es nichts zu buchen.
      final buchungen = HoneyService.planBookings(
        plan: const BottlingPlan(kg: 0.3, jars: 0, jarSizeG: 500),
        variety: HoneyVarieties.summer,
        jarSizeG: 500,
        rules: _dreiZeilen(),
        items: _vollesLager(),
      );

      expect(buchungen.every((b) => b.isBookable), isFalse);
      expect(buchungen.every((b) => b.quantity == 0), isTrue);
    });
  });

  group('Der Vorschlag für eine leere Vorgabe', () {
    test('Leergut, Etikett und Verschluss, je eines pro Glas', () {
      final vorschlag = HoneyService.suggestedRules(500);

      expect(vorschlag.map((r) => r.slot).toList(),
          [BottlingSlots.emptyJar, BottlingSlots.label, BottlingSlots.seal]);
      expect(vorschlag.every((r) => r.quantityPerJar == 1), isTrue);
      expect(vorschlag.every((r) => r.jarSizeG == 500), isTrue);
      expect(vorschlag.map((r) => r.sortOrder).toList(), [0, 1, 2]);
      expect(vorschlag.every((r) => r.isComplete), isTrue,
          reason: 'der Vorschlag muss ohne Nacharbeit buchbar sein');
      expect(vorschlag.map((r) => r.id).toSet(), hasLength(3),
          reason: 'gleiche Kennungen würden sich beim Speichern überschreiben');
    });

    test('vorgeschlagen heißt nicht angewandt – die Größe kommt mit', () {
      expect(HoneyService.suggestedRules(250).every((r) => r.jarSizeG == 250),
          isTrue);
    });
  });

  group('Abfüllen bucht genau die angezeigte Liste', () {
    final datenbank = DatabaseService();

    Future<Database> frischeDb({bool mitEtikett = true}) async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 11));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });

      for (final posten in _vollesLager()) {
        if (!mitEtikett && posten.category == StockCategories.labels) continue;
        await db.insert('stock_items', posten.toMap());
      }
      await datenbank.insertHoneyBucket(_eimer());
      await datenbank.replaceBottlingRules(500, _dreiZeilen());
      return db;
    }

    HoneyService dienst() => HoneyService(datenbank, StockService(datenbank));

    test('vier Zeilen in der Liste, vier Buchungen im Lager', () async {
      final db = await frischeDb();
      final honig = dienst();
      final eimer = _eimer();

      final liste = await honig.bookingsFor(bucket: eimer, plan: plan);
      expect(liste, hasLength(4));
      expect(liste.every((b) => b.isBookable), isTrue);

      await honig.bottle(
          bucket: eimer,
          plan: plan,
          bookings: liste,
          date: DateTime(2026, 11, 29));

      final reihen = await db.query('stock_movements');
      expect(reihen, hasLength(4));
      expect(reihen.every((r) => r['reason'] == StockReasons.bottling), isTrue);

      final bestand = await datenbank.getStockBalances();
      expect(bestand['glas-so-500'], 120);
      expect(bestand['leer-500'], -120);
      expect(bestand['et-so-500'], -120,
          reason: 'genau das fehlte bis Build 22');
      expect(bestand['vs-500'], -120);
      // Was nicht in der Liste stand, ist auch nicht gebucht.
      expect(bestand['et-fr-500'], isNull);
      expect(bestand['leer-250'], isNull);
    });

    test('das Abfüll-Ereignis nennt das Glas und die Zahl', () async {
      final honig = dienst();
      final eimer = _eimer();
      await frischeDb();

      final liste = await honig.bookingsFor(bucket: eimer, plan: plan);
      await honig.bottle(bucket: eimer, plan: plan, bookings: liste);

      final ereignisse = await datenbank.getHoneyEvents('b1');
      final abfuellung = ereignisse
          .where((e) => e.kind == HoneyEventKinds.bottling)
          .toList();
      expect(abfuellung, hasLength(1));
      expect(abfuellung.single.jarItemId, 'glas-so-500');
      expect(abfuellung.single.jarCount, 120);
      expect(abfuellung.single.removedKg, 60);
    });

    test('zweimal abfüllen zählt zweimal', () async {
      final db = await frischeDb();
      final honig = dienst();
      final eimer = _eimer();

      for (var i = 0; i < 2; i++) {
        final liste = await honig.bookingsFor(bucket: eimer, plan: plan);
        await honig.bottle(bucket: eimer, plan: plan, bookings: liste);
      }

      expect(await db.query('stock_movements'), hasLength(8),
          reason: 'anders als beim Einkauf ersetzt eine Abfüllung nichts');
      expect((await datenbank.getStockBalances())['glas-so-500'], 240);
    });

    test('ein fehlender Posten wird übersprungen, nicht ersetzt', () async {
      final db = await frischeDb(mitEtikett: false);
      final honig = dienst();
      final eimer = _eimer();

      final liste = await honig.bookingsFor(bucket: eimer, plan: plan);
      final etikett = _zeile(liste, 'r-et');
      expect(etikett.isBookable, isFalse);

      await honig.bottle(bucket: eimer, plan: plan, bookings: liste);

      expect(await db.query('stock_movements'), hasLength(3));
      final bestand = await datenbank.getStockBalances();
      expect(bestand['glas-so-500'], 120);
      expect(bestand.keys.where((k) => k.startsWith('et-')), isEmpty,
          reason: 'kein Etikett darf stellvertretend herhalten');
    });

    test('ist der Eimer leer, wird sein Zustand nachgezogen', () async {
      await frischeDb();
      final honig = dienst();
      final eimer = _eimer(filledKg: 25);

      // Die ganze Einwaage in 500-g-Gläser: 50 Gläser.
      final ganz = HoneyService.planBottling(jarSizeG: 500, kg: 25);
      expect(ganz.jars, 50);

      final liste = await honig.bookingsFor(bucket: eimer, plan: ganz);
      await honig.bottle(bucket: eimer, plan: ganz, bookings: liste);

      final nachher = await datenbank.getHoneyBucket('b1');
      expect(nachher?.state, HoneyStates.empty);
    });

    test('ein halb geleerter Eimer bleibt, wie er war', () async {
      await frischeDb();
      final honig = dienst();
      final eimer = _eimer(filledKg: 60);

      // 30 von 60 kg: der Eimer ist angebrochen, nicht leer.
      final halb = HoneyService.planBottling(jarSizeG: 500, kg: 30);
      final liste = await honig.bookingsFor(bucket: eimer, plan: halb);
      await honig.bottle(bucket: eimer, plan: halb, bookings: liste);

      final nachher = await datenbank.getHoneyBucket('b1');
      expect(nachher?.state, HoneyStates.readyToBottle,
          reason: 'der Zustand wird nur beim letzten Glas nachgezogen');
    });

    test('die Vorgabe wird je Größe gespeichert und ersetzt', () async {
      final db = await frischeDb();

      expect(await datenbank.getBottlingRules(500), hasLength(3));
      expect(await datenbank.getBottlingRules(250), isEmpty,
          reason: 'die Vorgabe hängt an der Größe');

      await datenbank.replaceBottlingRules(250, HoneyService.suggestedRules(250));
      expect(await datenbank.getBottlingRules(250), hasLength(3));
      expect(await datenbank.getBottlingRules(500), hasLength(3),
          reason: 'die andere Größe bleibt unberührt');

      // Ersetzen heißt ersetzen, nicht dazulegen.
      await datenbank.replaceBottlingRules(500, [
        _regel(id: 'r-leer', slot: BottlingSlots.emptyJar, jeGlas: 1),
      ]);
      final jetzt = await datenbank.getBottlingRules(500);
      expect(jetzt, hasLength(1));
      expect(jetzt.single.slot, BottlingSlots.emptyJar);
      expect(await db.query('bottling_rules'), hasLength(4),
          reason: 'drei für 250 g, eine für 500 g');
    });

    test('die Reihenfolge wird beim Speichern neu vergeben', () async {
      await frischeDb();

      await datenbank.replaceBottlingRules(1000, [
        _regel(
            id: 'a',
            slot: BottlingSlots.seal,
            groesse: 250,
            reihenfolge: 99),
        _regel(id: 'b', slot: BottlingSlots.label, reihenfolge: 7),
      ]);

      final gelesen = await datenbank.getBottlingRules(1000);
      expect(gelesen.map((r) => r.id).toList(), ['a', 'b'],
          reason: 'die Reihenfolge der Liste gilt, nicht die mitgegebene Zahl');
      expect(gelesen.map((r) => r.sortOrder).toList(), [0, 1]);
      expect(gelesen.every((r) => r.jarSizeG == 1000), isTrue,
          reason: 'die Größe kommt vom Speichern, nicht aus der Zeile');
    });
  });
}
