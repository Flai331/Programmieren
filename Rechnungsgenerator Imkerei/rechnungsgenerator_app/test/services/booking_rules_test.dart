import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/booking_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/stock_service.dart';

/// Was bei einer Handlung aus dem Lager geht und hineinkommt.
///
/// Der Anlass: bis Build 22 buchte das Abfüllen nur die gefüllten Gläser zu
/// und das Leergut ab. Etiketten und Gewährverschlüsse kamen nicht vor,
/// obwohl sie bei jedem Glas mit draufgehen – der Bestand war damit immer
/// falsch.
///
/// Der zweite Anlass, dieser Umbau: die vier Rollen und das fest eingebaute
/// Honigglas waren Entscheidungen des Codes über eine Imkerei, die er nicht
/// kennt. Wer Etiketten nach Größe und nicht nach Sorte führt, konnte das
/// nicht einstellen. Jetzt ist jede Zeile eine Zeile wie jede andere.
///
/// Geprüft wird beides an einer Stelle: die Rechnung ohne Datenbank
/// ([BookingService.plan]) und dass [HoneyService.bottle] genau das bucht,
/// was die Rechnung ausgibt.

StockItemModel _posten({
  required String id,
  required String name,
  required String gruppe,
  String? sorte,
  int? groesse,
}) => StockItemModel(
  id: id,
  name: name,
  category: gruppe,
  unit: 'Stk',
  variety: sorte,
  jarSizeG: groesse,
  createdAt: DateTime(2026, 3, 1),
);

/// Eine Regel-Zeile. Ohne [postenId] zielt sie auf eine Warengruppe, mit
/// [postenId] auf genau diesen Posten.
BookingRuleModel _regel({
  required String id,
  String handlung = BookingActions.bottling,
  int? groesse = 500,
  String gruppe = StockCategories.jars,
  String? postenId,
  bool mitGroesse = true,
  bool mitSorte = false,
  double jeStueck = 1,
  bool zugang = false,
  bool ziel = false,
  String? grund,
  int reihenfolge = 0,
}) => BookingRuleModel(
  id: id,
  action: handlung,
  scopeSizeG: groesse,
  targetKind:
      postenId == null ? BookingTargets.category : BookingTargets.item,
  itemId: postenId,
  category: postenId == null ? gruppe : null,
  matchSize: postenId == null && mitGroesse,
  matchVariety: postenId == null && mitSorte,
  quantity: jeStueck,
  isInbound: zugang,
  isTarget: ziel,
  reason: grund,
  sortOrder: reihenfolge,
  createdAt: DateTime(2026, 11, 29),
);

/// Die Zeile, die das gefüllte Glas bucht – ohne Größe, gilt also für jede.
BookingRuleModel _zielZeile() => _regel(
  id: 'r-glas',
  groesse: null,
  gruppe: StockCategories.honey,
  mitGroesse: true,
  mitSorte: true,
  zugang: true,
  ziel: true,
  reihenfolge: 0,
);

HoneyBucketModel _eimer({
  String variety = HoneyVarieties.summer,
  String? varietyName,
  double filledKg = 60,
  String state = HoneyStates.readyToBottle,
}) => HoneyBucketModel(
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

/// Die vier Zeilen einer eingerichteten 500-g-Abfüllung: das gefüllte Glas,
/// Leergut, Etikett, Verschluss.
///
/// Das Etikett hier **mit** Sortenhaken – so stellt es ein, wer
/// Sortenetiketten bedruckt. Dass es ohne den Haken auch geht, und was dann
/// passiert, steht weiter unten in eigenen Tests.
List<BookingRuleModel> _vierZeilen() => [
  _zielZeile(),
  _regel(id: 'r-leer', gruppe: StockCategories.jars, reihenfolge: 1),
  _regel(
      id: 'r-et',
      gruppe: StockCategories.labels,
      mitSorte: true,
      reihenfolge: 2),
  _regel(id: 'r-vs', gruppe: StockCategories.seals, reihenfolge: 3),
];

/// Die Zeile zu einer Regel-Kennung.
PlannedBooking _zeile(List<PlannedBooking> liste, String key) =>
    liste.firstWhere((b) => b.key == key,
        orElse: () => throw StateError('keine Zeile $key in $liste'));

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const plan = BottlingPlan(kg: 60, jars: 120, jarSizeG: 500);

  group('Eine Regel-Zeile als Datensatz', () {
    test('eine fehlende Menge liest sich als eine je Stück', () {
      final zeile = BookingRuleModel.fromMap({
        'id': 'r-1',
        'action': BookingActions.bottling,
        'scope_size_g': 500,
        'target_kind': BookingTargets.category,
        'category': StockCategories.labels,
        'created_at': DateTime(2026, 11, 29).toIso8601String(),
      });

      expect(zeile.quantity, 1);
      // Die Mutation, die das fangen soll: fehlende Menge als 0 lesen. Die
      // Zeile stünde dann in der Vorgabe und wäre stillschweigend
      // wirkungslos – ein Etikett, das nie abgebucht wird.
      expect(zeile.quantity, isNot(0));
      expect(zeile.quantityFor(120), 120);
      expect(zeile.isComplete, isTrue);
    });

    test('eine Zeile ohne Menge taugt nicht zum Buchen', () {
      expect(_regel(id: 'r', jeStueck: 0).isComplete, isFalse);
      expect(_regel(id: 'r', jeStueck: -1).isComplete, isFalse);
    });

    test('ein fester Posten ohne Posten taugt auch nicht', () {
      expect(
          BookingRuleModel(
            id: 'r',
            action: BookingActions.bottling,
            targetKind: BookingTargets.item,
            createdAt: DateTime(2026, 11, 29),
          ).isComplete,
          isFalse,
          reason: 'so eine Zeile entsteht, wenn der Posten gelöscht wurde');
      expect(_regel(id: 'r', postenId: 'karton').isComplete, isTrue);
    });

    test('eine Warengruppe ohne Gruppe taugt nicht', () {
      expect(
          BookingRuleModel(
            id: 'r',
            action: BookingActions.bottling,
            targetKind: BookingTargets.category,
            createdAt: DateTime(2026, 11, 29),
          ).isComplete,
          isFalse);
    });

    test('was entsteht, kann kein Abgang sein', () {
      // Ein Widerspruch, den die Oberfläche nicht zulässt – aber eine
      // Datenbank von einem anderen Gerät kann ihn tragen.
      expect(_regel(id: 'r', zugang: false, ziel: true).isComplete, isFalse);
      expect(_regel(id: 'r', zugang: true, ziel: true).isComplete, isTrue);
    });

    test('eine Zeile ohne Größe gilt für jede', () {
      final ohne = _regel(id: 'r', groesse: null);
      expect(ohne.appliesTo(500), isTrue);
      expect(ohne.appliesTo(250), isTrue);
      expect(ohne.appliesTo(null), isTrue);

      final mit = _regel(id: 'r', groesse: 500);
      expect(mit.appliesTo(500), isTrue);
      // Die Mutation, die das fangen soll: `appliesTo` gibt immer true. Dann
      // ginge beim 250-g-Abfüllen das 500-g-Leergut ab.
      expect(mit.appliesTo(250), isFalse);
      expect(mit.appliesTo(null), isFalse);
    });

    test('speichern und wieder lesen, Wert für Wert', () {
      final zeile = _regel(
          id: 'r-7',
          groesse: 1000,
          postenId: 'karton',
          jeStueck: 1 / 12,
          grund: StockReasons.loss,
          reihenfolge: 3);

      final gelesen = BookingRuleModel.fromMap(zeile.toMap());

      expect(gelesen.id, 'r-7');
      expect(gelesen.action, BookingActions.bottling);
      expect(gelesen.scopeSizeG, 1000);
      expect(gelesen.isItem, isTrue);
      expect(gelesen.itemId, 'karton');
      expect(gelesen.quantity, closeTo(1 / 12, 0.000001));
      expect(gelesen.reason, StockReasons.loss);
      expect(gelesen.sortOrder, 3);
    });

    test('die Haken und die Richtung überleben das Speichern', () {
      final gelesen = BookingRuleModel.fromMap(_zielZeile().toMap());

      expect(gelesen.scopeSizeG, isNull);
      expect(gelesen.matchSize, isTrue);
      expect(gelesen.matchVariety, isTrue);
      expect(gelesen.isInbound, isTrue);
      expect(gelesen.isTarget, isTrue);
      expect(gelesen.category, StockCategories.honey);
    });

    test('den festen Posten wieder loswerden', () {
      final zeile = _regel(id: 'r', postenId: 'karton');

      final gruppe = zeile.copyWith(
        targetKind: BookingTargets.category,
        category: StockCategories.labels,
        clearItemId: true,
      );

      expect(gruppe.itemId, isNull,
          reason: 'ohne das bliebe die Posten-Id an der Gruppe hängen');
      expect(gruppe.isItem, isFalse);
    });

    test('die Größe wieder loswerden', () {
      final ohne = _regel(id: 'r', groesse: 500).copyWith(
        clearScopeSizeG: true,
      );
      expect(ohne.scopeSizeG, isNull);
      expect(ohne.appliesTo(250), isTrue);
    });
  });

  group('Welche Zeile auf welchen Posten passt', () {
    final lager = _vollesLager();
    StockItemModel posten(String id) => lager.firstWhere((p) => p.id == id);

    test('die Gruppe muss stimmen', () {
      final leergut = _regel(id: 'r', gruppe: StockCategories.jars);
      expect(leergut.matches(posten('leer-500'), sizeG: 500), isTrue);
      expect(leergut.matches(posten('et-so-500'), sizeG: 500), isFalse);
    });

    test('mit Größenhaken zählt die Größe des Vorgangs', () {
      final leergut = _regel(id: 'r', gruppe: StockCategories.jars);
      expect(leergut.matches(posten('leer-500'), sizeG: 500), isTrue);
      expect(leergut.matches(posten('leer-250'), sizeG: 500), isFalse);
    });

    test('ohne Größenhaken zählt sie nicht', () {
      final egal =
          _regel(id: 'r', gruppe: StockCategories.jars, mitGroesse: false);
      expect(egal.matches(posten('leer-500'), sizeG: 500), isTrue);
      expect(egal.matches(posten('leer-250'), sizeG: 500), isTrue,
          reason: 'ohne Haken gilt die Zeile für jede Größe');
    });

    test('fehlt die Größe, die der Haken verlangt, passt nichts', () {
      final leergut = _regel(id: 'r', gruppe: StockCategories.jars);
      expect(leergut.matches(posten('leer-500')), isFalse,
          reason: 'lieber eine Zeile, die „fehlt" sagt, als eine, die '
              'irgendeinen Posten trifft');
    });

    test('mit Sortenhaken zählt die Sorte des Vorgangs', () {
      final etikett = _regel(
          id: 'r', gruppe: StockCategories.labels, mitSorte: true);
      expect(
          etikett.matches(posten('et-so-500'),
              sizeG: 500, variety: HoneyVarieties.summer),
          isTrue);
      expect(
          etikett.matches(posten('et-fr-500'),
              sizeG: 500, variety: HoneyVarieties.summer),
          isFalse);
    });

    test('ein fester Posten fragt nur nach der Kennung', () {
      final karton = _regel(id: 'r', postenId: 'leer-500');
      expect(karton.matches(posten('leer-500')), isTrue,
          reason: 'ohne Größe und ohne Sorte: die Zeile nennt den Posten');
      expect(karton.matches(posten('leer-250')), isFalse);
    });
  });

  group('Was eine Handlung mitbringen muss', () {
    test('eine Handlung mit Größenhaken braucht eine Größe', () {
      expect(BookingService.needsSize([_zielZeile()]), isTrue);
    });

    test('eine Zeile, die nur für eine Größe gilt, auch', () {
      expect(
          BookingService.needsSize(
              [_regel(id: 'r', groesse: 500, mitGroesse: false)]),
          isTrue,
          reason: 'ohne Größe wüsste niemand, ob diese Zeile gilt');
    });

    test('eine Handlung ohne beides braucht keine', () {
      final kerzen = [
        _regel(
            id: 'r-wachs',
            handlung: 'kerzen',
            groesse: null,
            gruppe: StockCategories.other,
            mitGroesse: false),
      ];
      expect(BookingService.needsSize(kerzen), isFalse);
      expect(BookingService.needsVariety(kerzen), isFalse);
    });

    test('der Sortenhaken verlangt eine Sorte', () {
      expect(BookingService.needsVariety([_zielZeile()]), isTrue);
      expect(
          BookingService.needsVariety(
              [_regel(id: 'r', gruppe: StockCategories.jars)]),
          isFalse);
    });
  });

  group('Die Regeln werden je Handlung und Größe aufgelöst', () {
    List<PlannedBooking> rechnen({
      List<BookingRuleModel>? zeilen,
      List<StockItemModel>? lager,
      String sorte = HoneyVarieties.summer,
      String? sortenName,
      int groesse = 500,
      Map<String, String> gewaehlt = const {},
    }) => BookingService.plan(
      action: BookingActions.bottling,
      units: plan.jars,
      rules: zeilen ?? _vierZeilen(),
      items: lager ?? _vollesLager(),
      sizeG: groesse,
      variety: sorte,
      varietyLabel: sortenName,
      chosen: gewaehlt,
    );

    test('das gefüllte Glas kommt zu, der Rest geht ab', () {
      final buchungen = rechnen();

      expect(buchungen, hasLength(4));

      final glas = _zeile(buchungen, 'r-glas');
      expect(buchungen.first.isTarget, isTrue,
          reason: 'das Glas steht zuerst, es ist der Zweck der Handlung');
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

    test('mit Sortenhaken wird das Etikett über Sorte UND Größe gefunden', () {
      final etikett = _zeile(rechnen(), 'r-et');

      expect(etikett.item?.id, 'et-so-500');
      // Die beiden Mutationen, die das fangen soll: nur über die Größe
      // aufgelöst (dann wäre auch das Frühblüten-Etikett ein Treffer), oder
      // nur über die Sorte (dann käme das 250-g-Etikett in Frage).
      expect(etikett.item?.id, isNot('et-fr-500'));
      expect(etikett.item?.id, isNot('et-so-250'));
      expect(etikett.candidates, isEmpty,
          reason: 'genau einer passt, da gibt es nichts zu fragen');
    });

    test('ohne Sortenhaken hängt das Etikett nur an der Größe', () {
      // Die Werkseinstellung seit dem Umbau. Im Lager stehen zwei
      // 500-g-Etiketten – also passen beide, und dann wird gefragt. Das ist
      // der Kern: *weniger* Filter heißt *mehr* Treffer, und mehrere
      // Treffer heißen fragen. Falsch buchen kann das nicht.
      final zeilen = [
        _zielZeile(),
        _regel(id: 'r-et', gruppe: StockCategories.labels, reihenfolge: 1),
      ];

      final etikett = _zeile(rechnen(zeilen: zeilen), 'r-et');
      expect(etikett.item, isNull);
      expect(etikett.isAmbiguous, isTrue);
      expect(etikett.candidates.map((i) => i.id),
          containsAll(['et-so-500', 'et-fr-500']));
      expect(etikett.candidates.map((i) => i.id), isNot(contains('et-so-250')),
          reason: 'die Größe zählt weiter');
    });

    test('ein Etikett je Größe wird ohne Sortenhaken gebucht', () {
      // Die Imkerei, für die der Umbau gemacht ist: ein 500-g-Etikett, egal
      // welcher Honig hineinkommt.
      final lager = [
        ..._vollesLager().where((i) => i.category != StockCategories.labels),
        _posten(
            id: 'et-500',
            name: 'Etikett 500 g',
            gruppe: StockCategories.labels,
            groesse: 500),
      ];
      final zeilen = [
        _zielZeile(),
        _regel(id: 'r-et', gruppe: StockCategories.labels, reihenfolge: 1),
      ];

      final etikett = _zeile(rechnen(zeilen: zeilen, lager: lager), 'r-et');
      expect(etikett.item?.id, 'et-500');
      expect(etikett.isBookable, isTrue);
      expect(etikett.quantity, 120);
    });

    test('der Verschluss hängt nur an der Größe, nicht an der Sorte', () {
      final frueh = rechnen(sorte: HoneyVarieties.spring);

      expect(_zeile(frueh, 'r-vs').item?.id, 'vs-500');
      expect(_zeile(frueh, 'r-et').item?.id, 'et-fr-500');
      expect(_zeile(frueh, 'r-glas').item?.id, 'glas-fr-500');
    });

    test('eine andere Größe nimmt die Zeilen dieser Größe', () {
      final zeilen = [
        _zielZeile(),
        _regel(id: 'r-leer-500', groesse: 500, reihenfolge: 1),
        _regel(id: 'r-leer-250', groesse: 250, reihenfolge: 1),
      ];

      final klein = rechnen(zeilen: zeilen, groesse: 250);
      expect(klein.map((b) => b.key), ['r-glas', 'r-leer-250']);
      expect(_zeile(klein, 'r-leer-250').item?.id, 'leer-250');
      expect(_zeile(klein, 'r-glas').item?.id, 'glas-so-250',
          reason: 'die Zeile ohne Größe nimmt die Größe des Vorgangs');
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
      final gewaehlt = _zeile(
          rechnen(lager: lager, gewaehlt: {'r-vs': 'vs-500-alt'}), 'r-vs');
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
      final zeile =
          _zeile(rechnen(lager: lager, gewaehlt: {'r-vs': 'weg'}), 'r-vs');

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
      expect(zeile.label, contains(StockCategories.labelOf(
          StockCategories.labels)),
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

    test('der Hinweis nennt nur, wonach die Zeile wirklich sucht', () {
      final ohneVerschluss = _vollesLager()
          .where((i) => i.category != StockCategories.seals)
          .toList();

      final zeile = _zeile(rechnen(lager: ohneVerschluss), 'r-vs');

      expect(zeile.gap!.jarSizeG, 500);
      expect(zeile.gap!.variety, isNull,
          reason: 'ohne Sortenhaken wäre ein Posten mit Sorte eine Falle: '
              'er würde beim nächsten Honig nicht mehr passen');
    });

    test('auch das gefüllte Glas kann fehlen – nichts wird verschwiegen', () {
      final ohneGlas = _vollesLager()
          .where((i) => i.category != StockCategories.honey)
          .toList();

      final glas = _zeile(rechnen(lager: ohneGlas), 'r-glas');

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
          'r-glas');

      expect(glas.label, contains('Methonig'),
          reason: 'bei „Sonstiges" hilft der Schlüssel XX niemandem');
    });

    test('Menge je Stück: zwei Etiketten, ein Karton je zwölf', () {
      final lager = _vollesLager()
        ..add(_posten(
            id: 'karton', name: 'Karton 12er', gruppe: StockCategories.other));

      final buchungen = rechnen(
        lager: lager,
        zeilen: [
          _regel(
              id: 'r-et',
              gruppe: StockCategories.labels,
              mitSorte: true,
              jeStueck: 2),
          _regel(
              id: 'r-karton',
              postenId: 'karton',
              jeStueck: 1 / 12,
              reihenfolge: 1),
        ],
      );

      expect(_zeile(buchungen, 'r-et').quantity, 240);
      // Die Mutation, die das fangen soll: die Menge ignorieren und immer
      // ein Stück je Glas buchen.
      expect(_zeile(buchungen, 'r-et').quantity, isNot(120));
      expect(_zeile(buchungen, 'r-karton').quantity, closeTo(10, 0.0001));
      expect(_zeile(buchungen, 'r-karton').item?.id, 'karton');
      expect(_zeile(buchungen, 'r-karton').label, 'Karton 12er');
    });

    test('ein gelöschter Posten macht die Zeile sichtbar kaputt', () {
      final buchungen = rechnen(zeilen: [
        _regel(id: 'r-weg', postenId: 'gibt-es-nicht'),
      ]);

      final zeile = _zeile(buchungen, 'r-weg');
      expect(zeile.item, isNull);
      expect(zeile.isBookable, isFalse);
      expect(zeile.gap, isNotNull,
          reason: 'still verschwinden darf die Zeile nicht');
      expect(zeile.gap!.canCreate, isFalse,
          reason: 'anlegen hilft nicht, die Regel muss geändert werden');
    });

    test('eine widersprüchliche Zeile wird nicht gebucht', () {
      final zeile = _zeile(
          rechnen(zeilen: [
            _regel(
                id: 'r-krumm',
                gruppe: StockCategories.jars,
                zugang: false,
                ziel: true),
          ]),
          'r-krumm');

      expect(zeile.isBookable, isFalse);
      expect(zeile.gap, isNotNull);
      expect(zeile.gap!.canCreate, isFalse);
    });

    test('ohne Regeln wird nichts gebucht', () {
      expect(rechnen(zeilen: const []), isEmpty,
          reason: 'das gefüllte Glas ist jetzt selbst eine Zeile – wer sie '
              'löscht, bucht nichts mehr zu');
    });

    test('die Zeilen einer anderen Handlung bleiben außen vor', () {
      final buchungen = rechnen(zeilen: [
        _zielZeile(),
        _regel(id: 'r-fremd', handlung: 'kerzen', reihenfolge: 1),
      ]);

      expect(buchungen.map((b) => b.key), ['r-glas']);
    });

    test('die Zeilen stehen in ihrer Reihenfolge, das Ziel zuerst', () {
      final buchungen = rechnen(zeilen: [
        _regel(id: 'r-vs', gruppe: StockCategories.seals, reihenfolge: 3),
        _regel(id: 'r-leer', reihenfolge: 1),
        _regel(
            id: 'r-et',
            gruppe: StockCategories.labels,
            mitSorte: true,
            reihenfolge: 2),
        _zielZeile(),
      ]);

      expect(buchungen.map((b) => b.key).toList(),
          ['r-glas', 'r-leer', 'r-et', 'r-vs']);
    });

    test('das Ziel steht auch vorn, wenn seine Zahl höher ist', () {
      // Zwei Abschnitte zählen getrennt von null an: die Zeile ohne Größe
      // und die der 500 g. Die Zahlen können sich also überkreuzen, und
      // dann entscheidet nicht die Zahl, sondern der Zweck der Handlung.
      final buchungen = rechnen(zeilen: [
        _regel(id: 'a-leer', reihenfolge: 0),
        _zielZeile().copyWith(id: 'z-glas', sortOrder: 9),
      ]);

      expect(buchungen.map((b) => b.key).toList(), ['z-glas', 'a-leer'],
          reason: 'oben soll stehen, worum es geht – auch wenn die Zeile '
              'in ihrem Abschnitt weiter unten steht und ihre Kennung '
              'später kommt');
    });

    test('ohne Gläser wird nichts gebucht', () {
      // 0,3 kg in 500-g-Gläser sind null Gläser: die Entnahme wird am Eimer
      // vermerkt, aber im Lager gibt es nichts zu buchen.
      final buchungen = BookingService.plan(
        action: BookingActions.bottling,
        units: 0,
        rules: _vierZeilen(),
        items: _vollesLager(),
        sizeG: 500,
        variety: HoneyVarieties.summer,
      );

      expect(buchungen.every((b) => b.isBookable), isFalse);
      expect(buchungen.every((b) => b.quantity == 0), isTrue);
    });
  });

  group('Der Buchungsgrund jeder Zeile', () {
    test('ohne eigenen Grund bucht das Abfüllen als Abfüllung', () {
      final buchungen = BookingService.plan(
        action: BookingActions.bottling,
        units: 10,
        rules: _vierZeilen(),
        items: _vollesLager(),
        sizeG: 500,
        variety: HoneyVarieties.summer,
      );

      expect(buchungen.every((b) => b.reason == StockReasons.bottling), isTrue);
    });

    test('ein eigener Grund an der Zeile schlägt den der Handlung', () {
      final buchungen = BookingService.plan(
        action: BookingActions.bottling,
        units: 10,
        rules: [
          _regel(
              id: 'r-leer',
              gruppe: StockCategories.jars,
              grund: StockReasons.loss),
        ],
        items: _vollesLager(),
        sizeG: 500,
        variety: HoneyVarieties.summer,
      );

      expect(buchungen.single.reason, StockReasons.loss,
          reason: 'wer den Schwund beim Abfüllen getrennt sehen will, soll '
              'ihn im Lager wiederfinden');
    });

    test('eine eigene Handlung bucht nach ihrer Richtung', () {
      expect(
          BookingActions.defaultReason('kerzen', isInbound: true),
          StockReasons.purchase,
          reason: 'was entsteht, ist Herstellung');
      expect(
          BookingActions.defaultReason('kerzen', isInbound: false),
          StockReasons.consumption,
          reason: 'was draufgeht, ist Verbrauch');
      // Und das Abfüllen bleibt das Abfüllen, in beide Richtungen.
      expect(
          BookingActions.defaultReason(BookingActions.bottling,
              isInbound: true),
          StockReasons.bottling);
      expect(
          BookingActions.defaultReason(BookingActions.bottling,
              isInbound: false),
          StockReasons.bottling);
    });
  });

  group('Der Vorschlag für einen leeren Größen-Abschnitt', () {
    test('Leergut, Etikett und Verschluss, je eines pro Glas', () {
      final vorschlag = HoneyService.suggestedRules(500);

      expect(
          vorschlag.map((r) => r.category).toList(),
          [StockCategories.jars, StockCategories.labels,
            StockCategories.seals]);
      expect(vorschlag.every((r) => r.quantity == 1), isTrue);
      expect(vorschlag.every((r) => r.scopeSizeG == 500), isTrue);
      expect(vorschlag.every((r) => r.matchSize), isTrue);
      expect(vorschlag.every((r) => !r.matchVariety), isTrue,
          reason: 'ein Etikett hängt in den meisten Imkereien an der Größe');
      expect(vorschlag.every((r) => !r.isInbound), isTrue);
      expect(vorschlag.map((r) => r.sortOrder).toList(), [1, 2, 3],
          reason: 'die Null bleibt dem gefüllten Glas');
      expect(vorschlag.every((r) => r.isComplete), isTrue,
          reason: 'der Vorschlag muss ohne Nacharbeit buchbar sein');
      expect(vorschlag.map((r) => r.id).toSet(), hasLength(3),
          reason: 'gleiche Kennungen würden sich beim Speichern überschreiben');
    });

    test('vorgeschlagen heißt nicht angewandt – die Größe kommt mit', () {
      expect(HoneyService.suggestedRules(250).every((r) => r.scopeSizeG == 250),
          isTrue);
    });

    test('die Zeile für das gefüllte Glas gilt für jede Größe', () {
      final ziel = BookingDefaults.target();

      expect(ziel.scopeSizeG, isNull);
      expect(ziel.isTarget, isTrue);
      expect(ziel.isInbound, isTrue);
      expect(ziel.matchSize, isTrue);
      expect(ziel.matchVariety, isTrue);
      expect(ziel.sortOrder, 0);
      expect(ziel.isComplete, isTrue);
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
      // Die Werkseinstellung legt die Ziel-Zeile schon an; hier werden
      // beide Abschnitte ausdrücklich gesetzt, damit der Test nicht von
      // der Aussaat abhängt.
      await datenbank.replaceBookingRules(
          BookingActions.bottling, null, [_zielZeile()]);
      await datenbank.replaceBookingRules(
          BookingActions.bottling,
          500,
          _vierZeilen().where((r) => r.scopeSizeG == 500).toList());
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

    test('ein eigener Grund an der Zeile landet im Lager', () async {
      final db = await frischeDb();
      final honig = dienst();
      final eimer = _eimer();

      await datenbank.replaceBookingRules(BookingActions.bottling, 500, [
        _regel(
            id: 'r-leer',
            gruppe: StockCategories.jars,
            grund: StockReasons.loss),
      ]);

      final liste = await honig.bookingsFor(bucket: eimer, plan: plan);
      await honig.bottle(bucket: eimer, plan: plan, bookings: liste);

      final leergut = (await db.query('stock_movements',
              where: 'item_id = ?', whereArgs: ['leer-500']))
          .single;
      expect(leergut['reason'], StockReasons.loss);
      // Die Mutation, die das fangen soll: wieder pauschal mit „Abfüllung"
      // buchen. Dann stünde die Einstellung da und täte nichts.
      expect(leergut['reason'], isNot(StockReasons.bottling));
    });

    test('das Abfüll-Ereignis nennt das Glas und die Zahl', () async {
      final honig = dienst();
      final eimer = _eimer();
      await frischeDb();

      final liste = await honig.bookingsFor(bucket: eimer, plan: plan);
      await honig.bottle(bucket: eimer, plan: plan, bookings: liste);

      final ereignisse = await datenbank.getHoneyEvents('b1');
      final abfuellung =
          ereignisse.where((e) => e.kind == HoneyEventKinds.bottling).toList();
      expect(abfuellung, hasLength(1));
      expect(abfuellung.single.jarItemId, 'glas-so-500',
          reason: 'der Haken „das entsteht hier" sagt, welche Zeile gemeint '
              'ist');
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
  });

  group('Die Regeln werden je Abschnitt gespeichert und ersetzt', () {
    final datenbank = DatabaseService();

    Future<Database> frischeDb() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 11));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await db.delete('booking_rules');
      return db;
    }

    test('ein Abschnitt je Größe, dazu einer ohne', () async {
      await frischeDb();

      await datenbank.replaceBookingRules(
          BookingActions.bottling, null, [_zielZeile()]);
      await datenbank.replaceBookingRules(
          BookingActions.bottling, 500, HoneyService.suggestedRules(500));

      expect(await datenbank.getBookingRules(BookingActions.bottling),
          hasLength(4));
      expect(
          await datenbank.getBookingRules(BookingActions.bottling, sizeG: 500),
          hasLength(4),
          reason: 'die Zeile ohne Größe gilt für 500 g mit');
      expect(
          await datenbank.getBookingRules(BookingActions.bottling, sizeG: 250),
          hasLength(1),
          reason: 'für 250 g gilt nur die Zeile ohne Größe');
    });

    test('die Zeile ohne Größe wird nicht von einer Größe überschrieben',
        () async {
      final db = await frischeDb();

      await datenbank.replaceBookingRules(
          BookingActions.bottling, null, [_zielZeile()]);
      await datenbank.replaceBookingRules(
          BookingActions.bottling, 500, HoneyService.suggestedRules(500));
      await datenbank.replaceBookingRules(
          BookingActions.bottling, 250, HoneyService.suggestedRules(250));

      expect(await db.query('booking_rules'), hasLength(7));
      expect(
          await db.query('booking_rules', where: 'scope_size_g IS NULL'),
          hasLength(1),
          reason: 'der Abschnitt ohne Größe ist ein Abschnitt wie die anderen');
    });

    test('ersetzen heißt ersetzen, nicht dazulegen', () async {
      final db = await frischeDb();

      await datenbank.replaceBookingRules(
          BookingActions.bottling, 500, HoneyService.suggestedRules(500));
      await datenbank.replaceBookingRules(BookingActions.bottling, 500, [
        _regel(id: 'r-leer', gruppe: StockCategories.jars),
      ]);

      final jetzt =
          await datenbank.getBookingRules(BookingActions.bottling, sizeG: 500);
      expect(jetzt, hasLength(1));
      expect(jetzt.single.category, StockCategories.jars);
      expect(await db.query('booking_rules'), hasLength(1));
    });

    test('den Abschnitt ohne Größe leeren räumt genau ihn', () async {
      final db = await frischeDb();

      await datenbank.replaceBookingRules(
          BookingActions.bottling, null, [_zielZeile()]);
      await datenbank.replaceBookingRules(
          BookingActions.bottling, 500, HoneyService.suggestedRules(500));

      await datenbank
          .replaceBookingRules(BookingActions.bottling, null, const []);

      // Die Mutation, die das fangen soll: mit `scope_size_g = ?` und null
      // löschen. SQLite trifft damit keine Zeile – die alte stünde neben
      // den neuen, und jedes Glas käme zweimal ins Lager.
      expect(await db.query('booking_rules', where: 'scope_size_g IS NULL'),
          isEmpty);
      expect(await db.query('booking_rules'), hasLength(3),
          reason: 'die 500-g-Zeilen bleiben unberührt');
    });

    test('eine andere Handlung bleibt unberührt', () async {
      final db = await frischeDb();

      await datenbank.replaceBookingRules(BookingActions.bottling, 500,
          HoneyService.suggestedRules(500));
      await datenbank.replaceBookingRules('kerzen', 500, [
        _regel(id: 'k-1', handlung: 'kerzen', gruppe: StockCategories.other),
      ]);

      expect(
          await datenbank.getBookingRules(BookingActions.bottling, sizeG: 500),
          hasLength(3));
      expect(await datenbank.getBookingRules('kerzen'), hasLength(1));
      expect(await db.query('booking_rules'), hasLength(4));
    });

    test('die Reihenfolge und die Handlung kommen vom Speichern', () async {
      await frischeDb();

      await datenbank.replaceBookingRules(BookingActions.bottling, 1000, [
        _regel(
            id: 'a',
            handlung: 'kerzen',
            gruppe: StockCategories.seals,
            groesse: 250,
            reihenfolge: 99),
        _regel(
            id: 'b', gruppe: StockCategories.labels, reihenfolge: 7),
      ]);

      final gelesen =
          await datenbank.getBookingRules(BookingActions.bottling, sizeG: 1000);
      expect(gelesen.map((r) => r.id).toList(), ['a', 'b'],
          reason: 'die Reihenfolge der Liste gilt, nicht die mitgegebene Zahl');
      expect(gelesen.map((r) => r.sortOrder).toList(), [0, 1]);
      expect(gelesen.every((r) => r.scopeSizeG == 1000), isTrue,
          reason: 'die Größe kommt vom Speichern, nicht aus der Zeile');
      expect(gelesen.every((r) => r.action == BookingActions.bottling), isTrue,
          reason: 'und die Handlung auch');
    });
  });

  group('Eine eigene Handlung ausführen', () {
    final datenbank = DatabaseService();

    Future<Database> frischeDb() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 11));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await db.delete('booking_rules');

      await db.insert(
          'stock_items',
          _posten(
                  id: 'wachs',
                  name: 'Wachs',
                  gruppe: StockCategories.other)
              .toMap());
      await db.insert(
          'stock_items',
          _posten(
                  id: 'kerzen',
                  name: 'Kerzen',
                  gruppe: StockCategories.other)
              .toMap());
      return db;
    }

    test('Wachs geht ab, Kerzen kommen zu – mit den Gründen der Richtung',
        () async {
      final db = await frischeDb();
      final dienst = BookingService(datenbank, StockService(datenbank));

      await datenbank.replaceBookingRules('kerzen', null, [
        _regel(
            id: 'k-ziel',
            handlung: 'kerzen',
            groesse: null,
            postenId: 'kerzen',
            zugang: true,
            ziel: true,
            reihenfolge: 0),
        _regel(
            id: 'k-wachs',
            handlung: 'kerzen',
            groesse: null,
            postenId: 'wachs',
            jeStueck: 0.08,
            reihenfolge: 1),
      ]);

      final liste = await dienst.bookingsFor(action: 'kerzen', units: 50);
      expect(liste, hasLength(2));
      expect(liste.first.isTarget, isTrue);
      expect(liste.first.reason, StockReasons.purchase);
      expect(liste.last.reason, StockReasons.consumption);

      final gebucht = await dienst.run(
          action: 'kerzen',
          units: 50,
          bookings: liste,
          date: DateTime(2026, 11, 29));

      expect(gebucht, 2);
      expect(await db.query('stock_movements'), hasLength(2));
      final bestand = await datenbank.getStockBalances();
      expect(bestand['kerzen'], 50);
      expect(bestand['wachs'], closeTo(-4, 0.0001),
          reason: '50 Kerzen × 0,08 kg Wachs');
    });

    test('eine Handlung ohne Größe fragt nach keiner', () async {
      await frischeDb();
      await datenbank.replaceBookingRules('kerzen', null, [
        _regel(
            id: 'k-wachs',
            handlung: 'kerzen',
            groesse: null,
            postenId: 'wachs'),
      ]);

      final zeilen = await datenbank.getBookingRules('kerzen');
      expect(BookingService.needsSize(zeilen), isFalse);
      expect(BookingService.needsVariety(zeilen), isFalse);
    });

    test('was nicht gefunden ist, wird nicht gebucht', () async {
      final db = await frischeDb();
      final dienst = BookingService(datenbank, StockService(datenbank));

      await datenbank.replaceBookingRules('kerzen', null, [
        _regel(
            id: 'k-weg',
            handlung: 'kerzen',
            groesse: null,
            postenId: 'gibt-es-nicht'),
        _regel(
            id: 'k-wachs',
            handlung: 'kerzen',
            groesse: null,
            postenId: 'wachs'),
      ]);

      final liste = await dienst.bookingsFor(action: 'kerzen', units: 10);
      final gebucht =
          await dienst.run(action: 'kerzen', units: 10, bookings: liste);

      expect(gebucht, 1, reason: 'die kaputte Zeile wird übersprungen');
      expect(await db.query('stock_movements'), hasLength(1));
    });
  });
}
