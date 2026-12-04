import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/melitherm_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Anhäng-Blatt am Melitherm – und woher die Zahlen darin kommen.
///
/// Darauf kommt es an: Beim **ersten** Lauf standen die Felder leer. Wer das
/// Gerät zum ersten Mal mit der App bedient, musste raten, was einzutragen
/// ist. Jetzt steht der übliche Takt (alle 30 min, 7 ×) schon da und lässt
/// sich mit einem Griff ändern. Gab es an einem Eimer dieser Größe schon
/// einen Lauf, zählt der – und nicht der Startwert.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HoneyBucketModel eimer({
    String id = 'eimer-1',
    String code = 'SO-26-001',
    double? groesse = 25,
  }) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: 1,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 20),
        bucketSizeKg: groesse,
        filledKg: 25,
        state: HoneyStates.extracted,
        createdAt: DateTime(2026, 7, 20),
      );

  BucketTimerModel letzterLauf({required int minuten, required int wieOft}) =>
      BucketTimerModel(
        id: 'uhr-1',
        bucketId: 'eimer-1',
        label: BucketTimerModel.melithermLabel,
        startedAt: DateTime(2026, 8, 1, 9),
        intervalMinutes: minuten,
        repeats: wieOft,
        doneAt: DateTime(2026, 8, 1, 14),
        createdAt: DateTime(2026, 8, 1, 9),
      );

  /// Was aus dem Blatt zurückkam – gefüllt, sobald „Anhängen" gedrückt ist.
  ///
  /// Eine Klammer und keine einfache Variable: das Blatt antwortet erst
  /// später, und `null` heißt „noch nichts" genauso wie „abgebrochen".
  final zurueck = <MelithermStartChoice?>[];

  setUp(zurueck.clear);

  /// Das Blatt mit einem Knopf davor, der es öffnet – so läuft es am Gerät
  /// auch, und die Wahl kommt aus `showModalBottomSheet` zurück.
  Future<void> oeffne(
    WidgetTester tester, {
    required List<HoneyBucketModel> buckets,
    required Map<double?, BucketTimerModel?> vorschlaege,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              final wahl = await showModalBottomSheet<MelithermStartChoice>(
                context: context,
                isScrollControlled: true,
                builder: (_) => MelithermStartSheet(
                    buckets: buckets, suggestions: vorschlaege),
              );
              zurueck.add(wahl);
            },
            child: const Text('auf'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('auf'));
    await tester.pumpAndSettle();
  }

  Finder feld(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(TextField),
      );

  /// Was in einem Feld steht, über seine Beschriftung gefunden.
  String feldText(WidgetTester tester, String label) =>
      tester.widget<TextField>(feld(label)).controller?.text ?? '';

  Future<void> anhaengen(WidgetTester tester) async {
    await tester.tap(find.text('Anhängen'));
    await tester.pumpAndSettle();
  }

  group('der erste Lauf', () {
    testWidgets('die Felder stehen auf 30 und 7', (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {25.0: null});

      expect(feldText(tester, 'alle wie viele Minuten?'), '30');
      expect(feldText(tester, 'wie oft'), '7');
    });

    testWidgets('die Zahlen kommen aus dem Modell', (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {25.0: null});

      expect(feldText(tester, 'alle wie viele Minuten?'),
          '${BucketTimerModel.melithermStartMinutes}',
          reason: 'die Zahl darf nicht zweimal dastehen – sie gehört ins '
              'Modell und nicht in den Bildschirm');
      expect(feldText(tester, 'wie oft'),
          '${BucketTimerModel.melithermStartRepeats}');
    });

    testWidgets('dabei steht, dass es der übliche Takt ist', (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {25.0: null});

      expect(find.textContaining('Noch kein Melitherm-Lauf'), findsOneWidget);
      expect(find.textContaining('der übliche Takt'), findsOneWidget,
          reason: 'sonst sieht der Startwert aus wie eine Zahl aus dem '
              'eigenen Betrieb');
      expect(find.textContaining('alle 30 min, 7 ×'), findsOneWidget);
    });

    testWidgets('der Knopf ist nicht grau – nichts einzutippen',
        (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {25.0: null});

      final knopf = tester.widget<ElevatedButton>(find.ancestor(
        of: find.text('Anhängen'),
        matching: find.byType(ElevatedButton),
      ));
      expect(knopf.onPressed, isNotNull);
    });

    testWidgets('angehängt wird mit 30 und 7', (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {25.0: null});
      await anhaengen(tester);

      expect(zurueck.single, isNotNull);
      expect(zurueck.single!.minutes, 30);
      expect(zurueck.single!.repeats, 7);
      expect(zurueck.single!.bucketId, 'eimer-1');
    });

    testWidgets('überschreiben geht – der Startwert ist kein Zwang',
        (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {25.0: null});

      await tester.enterText(feld('alle wie viele Minuten?'), '45');
      await tester.pumpAndSettle();
      await anhaengen(tester);

      expect(zurueck.single!.minutes, 45);
      expect(zurueck.single!.repeats, 7, reason: 'die andere Zahl bleibt');
    });
  });

  group('gab es schon einen Lauf', () {
    testWidgets('dann stehen seine Zahlen da und nicht der Startwert',
        (tester) async {
      await oeffne(tester, buckets: [eimer()], vorschlaege: {
        25.0: letzterLauf(minuten: 20, wieOft: 4),
      });

      expect(feldText(tester, 'alle wie viele Minuten?'), '20');
      expect(feldText(tester, 'wie oft'), '4');
      expect(find.textContaining('Vom letzten Lauf'), findsOneWidget);
      expect(find.textContaining('der übliche Takt'), findsNothing,
          reason: 'der eigene Lauf geht dem Startwert vor');
    });
  });

  group('zwei Eimer', () {
    testWidgets('vorbelegt wird beim Wählen – je Größe eigen', (tester) async {
      final klein = eimer(id: 'eimer-klein', code: 'SO-26-002', groesse: 12.5);
      await oeffne(tester, buckets: [eimer(), klein], vorschlaege: {
        25.0: null,
        12.5: letzterLauf(minuten: 15, wieOft: 3),
      });

      // Zwei Eimer: keiner ist vorgewählt, also stehen die Felder leer.
      expect(feldText(tester, 'alle wie viele Minuten?'), '');
      expect(find.textContaining('Wähle einen Eimer'), findsOneWidget);

      await tester.tap(find.text('SO-26-001 · Sommerblüte'));
      await tester.pumpAndSettle();
      expect(feldText(tester, 'alle wie viele Minuten?'), '30',
          reason: 'der 25er hatte noch keinen Lauf');

      await tester.tap(find.text('SO-26-002 · Sommerblüte'));
      await tester.pumpAndSettle();
      expect(feldText(tester, 'alle wie viele Minuten?'), '15',
          reason: 'der 12,5er hatte einen – der zählt');
      expect(feldText(tester, 'wie oft'), '3');
    });
  });

  group('ohne Größenangabe', () {
    testWidgets('auch dort steht der Startwert', (tester) async {
      await oeffne(tester,
          buckets: [eimer(groesse: null)],
          vorschlaege: <double?, BucketTimerModel?>{null: null});

      expect(feldText(tester, 'alle wie viele Minuten?'), '30');
      expect(find.textContaining('ohne Größenangabe'), findsOneWidget);
    });
  });
}
