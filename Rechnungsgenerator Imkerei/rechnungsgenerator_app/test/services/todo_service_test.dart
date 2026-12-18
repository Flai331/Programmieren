import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/todo_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// „Was ist zu tun" – gerechnet, nicht gespeichert.
///
/// Die Liste darf nur zeigen, was sich aus den Einträgen ableiten lässt, und
/// sie darf **nicht** doppeln, was „Jetzt im Bienenjahr" schon nennt: Dort
/// stehen die Völker, an denen eine Saisonaufgabe noch gar nicht gemacht
/// wurde. Hier die, an denen sie gemacht wurde und wieder dran ist.
HiveModel _volk(
  String id, {
  String? art,
  int? queenYear,
  String status = 'aktiv',
  DateTime? angelegt,
}) =>
    HiveModel(
      id: id,
      number: 1,
      qrId: 'qr-$id',
      kind: art,
      queenYear: queenYear,
      status: status,
      createdAt: angelegt ?? DateTime(2026, 1, 10),
    );

HiveActionModel _tat(
  String hiveId,
  DateTime wann,
  String art, {
  String? queenStep,
}) =>
    HiveActionModel(
      id: '$hiveId-${wann.millisecondsSinceEpoch}-$art',
      hiveId: hiveId,
      date: wann,
      type: art,
      queenStep: queenStep,
      createdAt: wann,
    );

List<TodoItem> _nur(List<TodoItem> alle, TodoKind art) =>
    alle.where((p) => p.kind == art).toList(growable: false);

void main() {
  // Mitte Mai: Schwarmkontrolle (Mai–Juni, Takt 9 Tage) läuft, die
  // Frühjahrsdurchsicht ist vorbei.
  final mai = DateTime(2026, 5, 20);

  group('Takt abgelaufen', () {
    test('die Schwarmkontrolle ist nach mehr als neun Tagen wieder dran', () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [_tat('v1', DateTime(2026, 5, 5), HiveActionTypes.swarm)],
        reference: mai,
      );
      final faellig = _nur(posten, TodoKind.overdue);
      expect(faellig, hasLength(1));
      expect(faellig.first.task?.id, 'schwarmkontrolle');
      expect(faellig.first.daysAgo, 15);
    });

    test('innerhalb des Takts steht nichts da', () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [_tat('v1', DateTime(2026, 5, 15), HiveActionTypes.swarm)],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.overdue), isEmpty);
    });

    test('genau am neunten Tag ist sie fällig, nicht erst am zehnten', () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [_tat('v1', DateTime(2026, 5, 11), HiveActionTypes.swarm)],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.overdue), hasLength(1));
    });

    test('am achten Tag noch nicht – der Takt ist neun, nicht acht', () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [_tat('v1', DateTime(2026, 5, 12), HiveActionTypes.swarm)],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.overdue), isEmpty);
    });

    test('noch gar nichts gemacht steht hier nicht – das sagt der Saisonplan',
        () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: const [],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.overdue), isEmpty);
    });

    test('außerhalb des Monatsfensters ist nichts überfällig', () {
      // Oktober: die Schwarmzeit ist vorbei, nicht versäumt.
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [_tat('v1', DateTime(2026, 6, 1), HiveActionTypes.swarm)],
        reference: DateTime(2026, 10, 10),
      );
      expect(_nur(posten, TodoKind.overdue), isEmpty);
    });

    test('nur Aufgaben mit Takt – die Honigernte wird nicht überfällig', () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [_tat('v1', DateTime(2026, 6, 1), HiveActionTypes.harvest)],
        reference: DateTime(2026, 7, 20),
      );
      expect(
        _nur(posten, TodoKind.overdue).map((p) => p.task?.id),
        isNot(contains('honigernte')),
      );
    });

    test('abgegebene Völker stehen nicht auf der Liste', () {
      final posten = TodoService.build(
        hives: [_volk('v1', status: 'abgegeben')],
        actions: [_tat('v1', DateTime(2026, 5, 5), HiveActionTypes.swarm)],
        reference: mai,
      );
      expect(posten, isEmpty);
    });

    test('die jüngste Maßnahme zählt, nicht die erste', () {
      final posten = TodoService.build(
        hives: [_volk('v1')],
        actions: [
          _tat('v1', DateTime(2026, 5, 2), HiveActionTypes.swarm),
          _tat('v1', DateTime(2026, 5, 18), HiveActionTypes.swarm),
        ],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.overdue), isEmpty);
    });
  });

  group('Ableger ohne Königin-Eintrag', () {
    test('steht da, sobald er nicht mehr aus diesem Monat ist', () {
      final posten = TodoService.build(
        hives: [
          _volk('a1',
              art: HiveKinds.nucleus, angelegt: DateTime(2026, 4, 10)),
        ],
        actions: const [],
        reference: mai,
      );
      final offen = _nur(posten, TodoKind.nucleusWithoutQueen);
      expect(offen, hasLength(1));
      expect(offen.first.daysAgo, 40);
    });

    test('ein Ableger aus diesem Monat ist noch kein Posten', () {
      final posten = TodoService.build(
        hives: [
          _volk('a1', art: HiveKinds.nucleus, angelegt: DateTime(2026, 5, 2)),
        ],
        actions: const [],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.nucleusWithoutQueen), isEmpty);
    });

    test('mit Königinnenjahr steht nichts offen', () {
      final posten = TodoService.build(
        hives: [
          _volk('a1',
              art: HiveKinds.nucleus,
              queenYear: 2026,
              angelegt: DateTime(2026, 4, 10)),
        ],
        actions: const [],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.nucleusWithoutQueen), isEmpty);
    });

    test('eine Königin-Maßnahme reicht auch ohne Jahr', () {
      final posten = TodoService.build(
        hives: [
          _volk('a1',
              art: HiveKinds.nucleus, angelegt: DateTime(2026, 4, 10)),
        ],
        actions: [_tat('a1', DateTime(2026, 5, 2), HiveActionTypes.queen)],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.nucleusWithoutQueen), isEmpty);
    });

    test('ein Königin-Schritt an einer anderen Maßnahme reicht ebenfalls',
        () {
      final posten = TodoService.build(
        hives: [
          _volk('a1',
              art: HiveKinds.nucleus, angelegt: DateTime(2026, 4, 10)),
        ],
        actions: [
          _tat('a1', DateTime(2026, 5, 2), HiveActionTypes.inspection,
              queenStep: 'begattet'),
        ],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.nucleusWithoutQueen), isEmpty);
    });

    test('ein Wirtschaftsvolk ohne Königinnenjahr ist kein Ableger-Posten',
        () {
      final posten = TodoService.build(
        hives: [
          _volk('w1',
              art: HiveKinds.production, angelegt: DateTime(2026, 4, 10)),
        ],
        actions: const [],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.nucleusWithoutQueen), isEmpty);
    });
  });

  group('Ohne Durchsicht in diesem Jahr', () {
    test('ab Mai steht es da', () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2025, 6, 1))],
        actions: const [],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.noInspection), hasLength(1));
    });

    test('vor Mai nicht – da steht die Frühjahrsdurchsicht im Saisonplan',
        () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2025, 6, 1))],
        actions: const [],
        reference: DateTime(2026, 4, 20),
      );
      expect(_nur(posten, TodoKind.noInspection), isEmpty);
    });

    test('eine Durchsicht aus diesem Jahr genügt', () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2025, 6, 1))],
        actions: [
          _tat('v1', DateTime(2026, 3, 20), HiveActionTypes.inspection),
        ],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.noInspection), isEmpty);
    });

    test('eine Durchsicht aus dem Vorjahr genügt nicht', () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2025, 6, 1))],
        actions: [
          _tat('v1', DateTime(2025, 4, 20), HiveActionTypes.inspection),
        ],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.noInspection), hasLength(1));
    });

    test('eine Fütterung ist keine Durchsicht', () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2025, 6, 1))],
        actions: [
          _tat('v1', DateTime(2026, 4, 20), HiveActionTypes.feeding),
        ],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.noInspection), hasLength(1));
    });

    test('ein Volk aus diesem Monat wird nicht gemahnt', () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2026, 5, 2))],
        actions: const [],
        reference: mai,
      );
      expect(_nur(posten, TodoKind.noInspection), isEmpty);
    });
  });

  group('Reihenfolge und Sätze', () {
    test('abgelaufene Takte stehen oben, der längste zuerst', () {
      final posten = TodoService.build(
        hives: [
          _volk('v1', angelegt: DateTime(2025, 6, 1)),
          _volk('v2', angelegt: DateTime(2025, 6, 1)),
        ],
        actions: [
          _tat('v1', DateTime(2026, 5, 9), HiveActionTypes.swarm),
          _tat('v2', DateTime(2026, 5, 1), HiveActionTypes.swarm),
          _tat('v1', DateTime(2026, 2, 1), HiveActionTypes.inspection),
          _tat('v2', DateTime(2026, 2, 1), HiveActionTypes.inspection),
        ],
        reference: mai,
      );
      expect(posten.first.kind, TodoKind.overdue);
      expect(posten.first.hive.id, 'v2');
      expect(posten[1].hive.id, 'v1');
    });

    test('ohne Völker bleibt die Liste leer', () {
      expect(
        TodoService.build(hives: const [], actions: const [], reference: mai),
        isEmpty,
      );
    });

    test('jeder Posten sagt, was zu tun ist und woran man es sieht', () {
      final posten = TodoService.build(
        hives: [_volk('v1', angelegt: DateTime(2025, 6, 1))],
        actions: [_tat('v1', DateTime(2026, 5, 5), HiveActionTypes.swarm)],
        reference: mai,
      );
      for (final p in posten) {
        expect(p.title, isNotEmpty);
        expect(p.detail, isNotEmpty);
      }
    });
  });
}
