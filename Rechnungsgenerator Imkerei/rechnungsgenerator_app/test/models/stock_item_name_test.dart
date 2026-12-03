import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/booking_service.dart';

/// Wie ein Lagerposten heißt – und warum er keinen Namen braucht.
///
/// Der Anlass, in seinen Worten: „Ich muss jedem Lagerposten ja einen Namen
/// geben, aber da ist Glas und 500 g genau der Name sowie Honigglas 500 g
/// auch." Der Name trug also genau das, was die App ohnehin weiß –
/// Warengruppe, Größe, Sorte –, und er musste von Hand damit in Einklang
/// gehalten werden. Wer später die Größe änderte, hatte einen Namen, der
/// log.
///
/// Jetzt ist der Name freiwillig und wird sonst gerechnet. Wichtig ist
/// dabei die eine Quelle: Derselbe Satz benennt einen Posten ohne Namen und
/// einen Posten, den es noch nicht gibt (die Lücke im Abfüll-Dialog).

StockItemModel _posten({
  String name = '',
  String gruppe = StockCategories.jars,
  String? sorte,
  int? groesse,
}) => StockItemModel(
  id: 'p1',
  name: name,
  category: gruppe,
  unit: 'Stk',
  variety: sorte,
  jarSizeG: groesse,
  createdAt: DateTime(2026, 12, 2),
);

void main() {
  group('Der gerechnete Name', () {
    test('Warengruppe, Sorte und Größe – in dieser Reihenfolge', () {
      expect(
          _posten(
                  gruppe: StockCategories.honey,
                  sorte: HoneyVarieties.summer,
                  groesse: 500)
              .displayName,
          'Honig Sommerblüte 500 g');
    });

    test('ohne Sorte bleibt die Sorte weg', () {
      // Seine Bedingung: „Sorte ist kein Pflichtfeld".
      expect(_posten(gruppe: StockCategories.labels, groesse: 500).displayName,
          'Etiketten 500 g');
      expect(_posten(gruppe: StockCategories.jars, groesse: 500).displayName,
          'Gläser (Leergut) 500 g');
    });

    test('ohne Größe bleibt die Größe weg', () {
      expect(_posten(gruppe: StockCategories.feed).displayName, 'Futter');
    });

    test('Glas und Honigglas sind auseinanderzuhalten', () {
      // Genau der gemeldete Fall: zwei Posten, die er beide „500 g" nennen
      // würde, heißen von sich aus verschieden.
      final leer = _posten(gruppe: StockCategories.jars, groesse: 500);
      final voll = _posten(
          gruppe: StockCategories.honey,
          sorte: HoneyVarieties.summer,
          groesse: 500);

      expect(leer.displayName, isNot(voll.displayName));
      expect(leer.displayName, contains('Leergut'));
      expect(voll.displayName, contains('Sommerblüte'));
    });

    test('1500 g sind nicht ein Kilo', () {
      // Der Name hängt an JarSizes.labelOf – der Fehler von dort darf hier
      // nicht wieder auftauchen.
      expect(_posten(groesse: 1500).displayName, 'Gläser (Leergut) 1500 g');
      expect(_posten(groesse: 1000).displayName, 'Gläser (Leergut) 1 kg');
    });
  });

  group('Der getippte Name', () {
    test('schlägt den gerechneten', () {
      final posten = _posten(name: 'Deutsches Einheitsglas TO82', groesse: 500);
      expect(posten.displayName, 'Deutsches Einheitsglas TO82');
      expect(posten.hasCustomName, isTrue);
      // Die Mutation, die das fangen soll: immer rechnen. Dann wäre der
      // eingetippte Name ohne Wirkung und verschwände beim nächsten Blick.
      expect(posten.displayName, isNot(contains('Leergut')));
    });

    test('Leerzeichen sind kein Name', () {
      expect(_posten(name: '   ', groesse: 500).hasCustomName, isFalse);
      expect(_posten(name: '   ', groesse: 500).displayName,
          'Gläser (Leergut) 500 g');
      // Und ein getippter Name wird an den Rändern gesäubert.
      expect(_posten(name: '  Karton  ').displayName, 'Karton');
    });

    test('der gerechnete Name steht unabhängig davon bereit', () {
      // Die Vorschau im Formular zeigt ihn, auch während ein eigener Name
      // im Feld steht – sonst könnte sie nicht sagen, was beim Leeren
      // passiert.
      final posten = _posten(name: 'Karton 12er', groesse: 500);
      expect(posten.derivedName, 'Gläser (Leergut) 500 g');
      expect(posten.displayName, 'Karton 12er');
    });
  });

  group('Die Zeile unter dem Namen', () {
    test('beim gerechneten Namen nur die Warengruppe', () {
      // Größe und Sorte stehen schon im Namen. Zweimal dasselbe wäre kein
      // Hinweis, sondern Lärm.
      final posten = _posten(
          gruppe: StockCategories.honey,
          sorte: HoneyVarieties.summer,
          groesse: 500);
      expect(posten.subtitleLabel(), 'Honig');
    });

    test('beim eigenen Namen kommen Größe und Sorte dazu', () {
      // Dort steckt sie niemand hinein – und sonst stünden sie nirgends.
      final posten = _posten(
          name: 'Mein Lieblingsglas',
          gruppe: StockCategories.honey,
          sorte: HoneyVarieties.summer,
          groesse: 500);
      expect(posten.subtitleLabel(), 'Honig · 500 g · Sommerblüte');
    });

    test('was nicht gesetzt ist, steht nicht da', () {
      expect(_posten(name: 'Karton', gruppe: StockCategories.other)
          .subtitleLabel(),
          'Sonstiges');
      expect(_posten(name: 'Karton', gruppe: StockCategories.other,
              groesse: 500)
          .subtitleLabel(),
          'Sonstiges · 500 g');
    });
  });

  group('Gefunden wird ein Posten auch ohne Namen', () {
    test('die Suche greift auf den gerechneten Namen zu', () {
      final posten = _posten(gruppe: StockCategories.labels, groesse: 500);
      expect(posten.matchKey,
          StockItemModel.normalizeName('Etiketten 500 g'));
      // Die Mutation, die das fangen soll: matchKey weiter über `name`.
      // Dann wäre ein namenloser Posten unsuchbar und in keiner Packliste
      // wiederzufinden.
      expect(posten.matchKey, isNotEmpty);
    });

    test('ein getippter Name wird wie bisher verglichen', () {
      expect(_posten(name: 'Mittelwände').matchKey, 'mittelwaende');
    });
  });

  group('Eine Quelle für Posten und Lücke', () {
    test('der gesuchte Posten heißt so, wie er angelegt wird', () {
      // Der Zusammenhang, den der Imker braucht: Im Abfüll-Dialog steht
      // „Etiketten 500 g fehlt im Lager". Legt er den Posten über „anlegen"
      // an und tippt keinen Namen, heißt er genau so. Wären das zwei
      // Schreibweisen, suchte die App etwas anderes, als sie anlegt.
      final zeile = BookingRuleModel(
        id: 'r-et',
        action: BookingActions.bottling,
        scopeSizeG: 500,
        targetKind: BookingTargets.category,
        category: StockCategories.labels,
        matchSize: true,
        createdAt: DateTime(2026, 12, 2),
      );

      final buchung = BookingService.plan(
        action: BookingActions.bottling,
        units: 10,
        rules: [zeile],
        items: const [],
        sizeG: 500,
        variety: HoneyVarieties.summer,
      ).single;

      final angelegt =
          _posten(gruppe: StockCategories.labels, groesse: 500);

      expect(buchung.label, angelegt.displayName);
      expect(buchung.gap!.message, contains(angelegt.displayName));
    });

    test('mit Sortenhaken heißen beide mit Sorte', () {
      final zeile = BookingRuleModel(
        id: 'r-et',
        action: BookingActions.bottling,
        scopeSizeG: 500,
        targetKind: BookingTargets.category,
        category: StockCategories.labels,
        matchSize: true,
        matchVariety: true,
        createdAt: DateTime(2026, 12, 2),
      );

      final buchung = BookingService.plan(
        action: BookingActions.bottling,
        units: 10,
        rules: [zeile],
        items: const [],
        sizeG: 500,
        variety: HoneyVarieties.summer,
      ).single;

      expect(
          buchung.label,
          _posten(
                  gruppe: StockCategories.labels,
                  sorte: HoneyVarieties.summer,
                  groesse: 500)
              .displayName);
    });
  });
}
