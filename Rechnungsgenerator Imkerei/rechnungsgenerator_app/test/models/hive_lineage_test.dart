import 'package:beebrain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

HiveModel _volk({required String id, required int nummer, String? motherId}) =>
    HiveModel(
      id: id,
      number: nummer,
      qrId: 'qr-$id',
      motherId: motherId,
      createdAt: DateTime(2026, 5, 1),
    );

HiveActionModel _a({
  String type = HiveActionTypes.inspection,
  String? queenStep,
  int? framesTaken,
}) => HiveActionModel(
  id: 'a1',
  hiveId: 'h1',
  date: DateTime(2026, 5, 12),
  type: type,
  queenStep: queenStep,
  framesTaken: framesTaken,
  createdAt: DateTime(2026, 5, 12),
);

void main() {
  group('HiveLineage.motherOf', () {
    test('findet die Mutter in der Liste', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final ableger = _volk(id: 'k', nummer: 2, motherId: 'm');

      final gefunden = HiveLineage.motherOf(ableger, [mutter, ableger]);

      expect(gefunden?.id, 'm');
    });

    test('gibt null, wenn das Volk kein motherId hat', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final zugekauft = _volk(id: 'z', nummer: 2);

      expect(HiveLineage.motherOf(zugekauft, [mutter, zugekauft]), isNull);
    });

    test('gibt null, wenn die Mutter nicht (mehr) in der Liste steht', () {
      final ableger = _volk(id: 'k', nummer: 2, motherId: 'geloescht');

      expect(HiveLineage.motherOf(ableger, [ableger]), isNull);
    });
  });

  group('HiveLineage.childrenOf', () {
    test('findet alle Ableger eines Volkes', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final ableger1 = _volk(id: 'a1', nummer: 2, motherId: 'm');
      final ableger2 = _volk(id: 'a2', nummer: 3, motherId: 'm');
      final fremd = _volk(id: 'f', nummer: 4);

      final kinder = HiveLineage.childrenOf(mutter, [
        mutter,
        ableger1,
        ableger2,
        fremd,
      ]);

      expect(kinder.map((k) => k.id), ['a1', 'a2']);
    });

    test('gibt eine leere Liste, wenn keines darauf zeigt', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final fremd = _volk(id: 'f', nummer: 2);

      expect(HiveLineage.childrenOf(mutter, [mutter, fremd]), isEmpty);
    });

    test('zählt Enkel NICHT mit (nur die direkte Nachkommenschaft)', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final kind = _volk(id: 'k', nummer: 2, motherId: 'm');
      final enkel = _volk(id: 'e', nummer: 3, motherId: 'k');

      final kinder = HiveLineage.childrenOf(mutter, [mutter, kind, enkel]);

      expect(kinder.map((k) => k.id), ['k']);
    });
  });

  group('HiveLineage.possibleMothers', () {
    test('ohne Volk (null) kommen alle in Frage', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final kind = _volk(id: 'k', nummer: 2, motherId: 'm');

      final moeglich = HiveLineage.possibleMothers(null, [mutter, kind]);

      expect(moeglich.map((v) => v.id), ['m', 'k']);
    });

    test('das Volk selbst steht nicht drin', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final fremd = _volk(id: 'f', nummer: 2);

      final moeglich = HiveLineage.possibleMothers(mutter, [mutter, fremd]);

      expect(moeglich.map((v) => v.id), isNot(contains('m')));
    });

    test('ein eigener Ableger steht nicht drin', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final kind = _volk(id: 'k', nummer: 2, motherId: 'm');

      final moeglich = HiveLineage.possibleMothers(mutter, [mutter, kind]);

      expect(moeglich.map((v) => v.id), isNot(contains('k')));
    });

    test('ein Enkel steht nicht drin (Kette Mutter → Kind → Enkel)', () {
      // Die Liste ist absichtlich so sortiert, dass der Enkel vor seinem
      // Muttervolk steht: Die Sperre muss auch dann greifen, wenn die
      // Kette erst beim zweiten Durchgang sichtbar wird.
      final mutter = _volk(id: 'm', nummer: 1);
      final enkel = _volk(id: 'e', nummer: 2, motherId: 'k');
      final kind = _volk(id: 'k', nummer: 3, motherId: 'm');

      final moeglich = HiveLineage.possibleMothers(mutter, [
        mutter,
        enkel,
        kind,
      ]);

      expect(moeglich.map((v) => v.id), isNot(contains('k')));
      expect(moeglich.map((v) => v.id), isNot(contains('e')));
    });

    test('ein fremdes Volk steht drin', () {
      final mutter = _volk(id: 'm', nummer: 1);
      final fremd = _volk(id: 'f', nummer: 2);

      final moeglich = HiveLineage.possibleMothers(mutter, [mutter, fremd]);

      expect(moeglich.map((v) => v.id), contains('f'));
    });
  });

  group('QueenSteps', () {
    test('jeder Schritt hat eine Beschriftung', () {
      // `labelOf` fällt ohne Beschriftung auf den Schlüssel zurück. Ein
      // Wort wie „begattet" ist aber selbst die richtige Beschriftung, darum
      // prüft der Test die Beschriftungstabelle und nicht den Vergleich mit
      // dem Schlüssel.
      for (final schritt in QueenSteps.all) {
        expect(QueenSteps.defaultLabels, contains(schritt), reason: schritt);
        expect(QueenSteps.labelOf(schritt), isNotEmpty, reason: schritt);
      }
    });

    test('bringsNewQueen ist wahr für zugesetzt und umgeweiselt', () {
      expect(QueenSteps.bringsNewQueen(QueenSteps.introduced), isTrue);
      expect(QueenSteps.bringsNewQueen(QueenSteps.replaced), isTrue);
    });

    test('bringsNewQueen ist falsch für alle anderen Schritte und null', () {
      for (final schritt in QueenSteps.all) {
        if (schritt == QueenSteps.introduced ||
            schritt == QueenSteps.replaced) {
          continue;
        }
        expect(QueenSteps.bringsNewQueen(schritt), isFalse, reason: schritt);
      }
      expect(QueenSteps.bringsNewQueen(null), isFalse);
    });
  });

  group('HiveActionTypes', () {
    test('hasQueenStep nur für HiveActionTypes.queen', () {
      expect(HiveActionTypes.hasQueenStep(HiveActionTypes.queen), isTrue);
      for (final typ in HiveActionTypes.all) {
        if (typ == HiveActionTypes.queen) continue;
        expect(HiveActionTypes.hasQueenStep(typ), isFalse, reason: typ);
      }
    });

    test('hasFramesTaken nur für HiveActionTypes.nucleus', () {
      expect(HiveActionTypes.hasFramesTaken(HiveActionTypes.nucleus), isTrue);
      for (final typ in HiveActionTypes.all) {
        if (typ == HiveActionTypes.nucleus) continue;
        expect(HiveActionTypes.hasFramesTaken(typ), isFalse, reason: typ);
      }
    });
  });

  group('HiveKinds', () {
    test('HiveKinds.swarm steht in HiveKinds.suggestions', () {
      expect(HiveKinds.suggestions, contains(HiveKinds.swarm));
    });
  });

  group('HiveActionModel', () {
    test('queenStep und framesTaken kommen durch toMap/fromMap zurück', () {
      final original = _a(
        type: HiveActionTypes.queen,
        queenStep: QueenSteps.introduced,
        framesTaken: 3,
      );

      final zurueck = HiveActionModel.fromMap(original.toMap());

      expect(zurueck.queenStep, QueenSteps.introduced);
      expect(zurueck.framesTaken, 3);
    });

    test('summary nennt die Beschriftung des Königin-Schritts', () {
      final s = _a(
        type: HiveActionTypes.queen,
        queenStep: QueenSteps.introduced,
      ).summary;

      expect(s, contains(QueenSteps.labelOf(QueenSteps.introduced)));
    });

    test('summary nennt „3 Waben abgegeben" bei framesTaken 3', () {
      final s = _a(type: HiveActionTypes.nucleus, framesTaken: 3).summary;

      expect(s, contains('3 Waben abgegeben'));
    });

    test(
      'copyWith behält queenStep und framesTaken, wenn sie nicht angegeben werden',
      () {
        final original = _a(
          type: HiveActionTypes.queen,
          queenStep: QueenSteps.replaced,
          framesTaken: 2,
        );

        final kopie = original.copyWith(note: 'Notiz');

        expect(kopie.queenStep, QueenSteps.replaced);
        expect(kopie.framesTaken, 2);
      },
    );
  });
}
