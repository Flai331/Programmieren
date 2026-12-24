import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/harvest_screen.dart';
import 'package:beebrain/screens/hive_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Erntebilanz am Bildschirm.
///
/// Hier wird nichts eingegeben — und genau darum kann hier auch nichts
/// auffallen: Steht eine Zahl falsch, sieht sie aus wie eine richtige. Die
/// Rechnung selbst steht in `harvest_year_test`; dieser Test prüft, dass
/// das, was gerechnet wurde, auch dasteht — und dass das, was **nirgends**
/// mitzählt, nicht verschwiegen wird.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late Database db;

  Future<void> datenbankAnlegen() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 9),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  Future<void> volkAnlegen(String id, String name, {String? stand}) =>
      datenbank.insertHive(
        HiveModel(
          id: id,
          number: int.parse(id.split('-').last),
          name: name,
          qrId: 'qr-$id',
          location: stand,
          createdAt: DateTime(2024, 3, 1),
        ),
      );

  var ernten = 0;

  Future<void> ernteAnlegen(
    String volk,
    DateTime wann, {
    double? kg = 20,
    String? einheit = 'kg',
  }) => datenbank.insertHiveAction(
    HiveActionModel(
      id: 'ernte-${ernten++}',
      hiveId: volk,
      date: wann,
      type: HiveActionTypes.harvest,
      amount: kg,
      unit: einheit,
      createdAt: wann,
    ),
  );

  /// Baut den Bildschirm auf und lässt die Datenbank zu Wort kommen.
  ///
  /// Gelesen wird wirklich — bei gestellter Uhr käme das Laden nie zurück
  /// und es bliebe beim Ladekringel.
  Future<void> aufbauen(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: HarvestScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    });
    await tester.pump();
  }

  setUp(() async {
    ernten = 0;
    await datenbankAnlegen();
  });

  group('Wenn nichts zu zeigen ist', () {
    testWidgets('sagt der Bildschirm, wo die Zahlen herkommen', (tester) async {
      await tester.runAsync(() => volkAnlegen('v-1', 'Lotte'));
      await aufbauen(tester);

      expect(
        find.textContaining('Noch keine Ernte eingetragen'),
        findsOneWidget,
      );
      // Kein Jahr-Streifen: Ein einziges Jahr zur Wahl wäre keine Wahl.
      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('bleibt der PDF-Knopf aus', (tester) async {
      await tester.runAsync(() => volkAnlegen('v-1', 'Lotte'));
      await aufbauen(tester);

      final knopf = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.picture_as_pdf_outlined),
      );
      expect(
        knopf.onPressed,
        isNull,
        reason: 'ein Knopf, der ein leeres Blatt druckt, verspricht etwas',
      );
    });
  });

  group('Was zusammenkam', () {
    Future<void> zweiVoelkerMitErnte() async {
      await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
      await volkAnlegen('v-2', 'Berta', stand: 'Zuhause');
      await ernteAnlegen('v-1', DateTime(2026, 6, 20), kg: 18);
      await ernteAnlegen('v-1', DateTime(2026, 7, 25), kg: 12);
      await ernteAnlegen('v-2', DateTime(2026, 7, 25), kg: 10);
    }

    testWidgets('steht als Summe oben', (tester) async {
      await tester.runAsync(zweiVoelkerMitErnte);
      await aufbauen(tester);

      // Groß oben steht die Jahressumme; dieselben 40 kg stehen weiter
      // unten noch einmal als Summe des einen Standes.
      expect(
        tester
            .widgetList<Text>(find.text('40 kg'))
            .where((t) => t.style?.fontSize == 26)
            .length,
        1,
      );
      expect(find.text('aus 2 Völkern · 3-mal geschleudert'), findsOneWidget);
      expect(find.text('20 kg'), findsOneWidget, reason: 'der Schnitt');
      expect(find.text('10 – 30 kg'), findsOneWidget, reason: 'von … bis');
    });

    testWidgets('steht je Volk mit der Zahl der Ernten', (tester) async {
      await tester.runAsync(zweiVoelkerMitErnte);
      await aufbauen(tester);

      expect(find.text('#1 · Lotte'), findsOneWidget);
      expect(find.text('30 kg'), findsOneWidget);
      expect(find.text('#2 · Berta'), findsOneWidget);
      expect(find.textContaining('2-mal'), findsOneWidget);
    });

    testWidgets('steht je Stand mit der Zahl der Völker', (tester) async {
      await tester.runAsync(zweiVoelkerMitErnte);
      await aufbauen(tester);

      expect(find.text('Zuhause'), findsOneWidget);
      expect(find.text('2 Völker · 3-mal geschleudert'), findsOneWidget);
    });

    testWidgets('ein Volk ohne Ernte steht trotzdem da', (tester) async {
      await tester.runAsync(() async {
        await zweiVoelkerMitErnte();
        await volkAnlegen('v-3', 'Emma', stand: 'Zuhause');
      });
      await aufbauen(tester);

      expect(find.text('#3 · Emma'), findsOneWidget);
      expect(find.text('nicht geerntet'), findsOneWidget);
      expect(
        find.text('1 Volk brachte in diesem Jahr nichts.'),
        findsOneWidget,
        reason: 'sonst sieht der Schnitt nach allen Völkern aus',
      );
    });

    testWidgets('ein Volk antippen führt zu ihm', (tester) async {
      await tester.runAsync(zweiVoelkerMitErnte);
      await aufbauen(tester);

      await tester.runAsync(() async {
        await tester.tap(find.text('#1 · Lotte'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pump();

      expect(find.byType(HiveEditScreen), findsOneWidget);
    });
  });

  group('Was nirgends mitzählt', () {
    testWidgets('eine Ernte in Eimern wird genannt, nicht umgerechnet', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
        await ernteAnlegen('v-1', DateTime(2026, 6, 20), kg: 20);
        await ernteAnlegen(
          'v-1',
          DateTime(2026, 7, 1),
          kg: 5,
          einheit: 'Eimer',
        );
      });
      await aufbauen(tester);

      expect(
        find.text('20 kg'),
        findsWidgets,
        reason: 'fünf Eimer sind keine fünf Kilo',
      );
      expect(
        find.textContaining('1 Ernte steht in einer anderen Einheit als Kilo'),
        findsOneWidget,
      );
    });

    testWidgets('eine Ernte ohne Menge wird genannt', (tester) async {
      await tester.runAsync(() async {
        await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
        await ernteAnlegen('v-1', DateTime(2026, 6, 20), kg: 20);
        await ernteAnlegen('v-1', DateTime(2026, 7, 1), kg: null);
      });
      await aufbauen(tester);

      expect(find.textContaining('1 Ernte hat keine Menge'), findsOneWidget);
    });

    testWidgets('ein Jahr, in dem nur Unzählbares steht, bleibt erklärt', (
      tester,
    ) async {
      // Der schlimmste Fall: Das Jahr steht in der Leiste, bringt aber
      // keine Zahl. Stünde dann nur „keine Ernte“, wäre der Eintrag am
      // Volk spurlos verschwunden.
      await tester.runAsync(() async {
        await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
        await ernteAnlegen('v-1', DateTime(2026, 7, 1), kg: null);
      });
      await aufbauen(tester);

      expect(find.text('In 2026 ist an keinem Volk geerntet.'), findsOneWidget);
      expect(find.textContaining('1 Ernte hat keine Menge'), findsOneWidget);
      expect(
        find.textContaining('Noch keine Ernte eingetragen'),
        findsNothing,
        reason: 'eingetragen ist etwas — nur nichts Zählbares',
      );
    });

    testWidgets('Kilo ohne ablesbaren Stand zählen mit, aber zu keinem Stand', (
      tester,
    ) async {
      // Ein Umzug aus Build 84 hat keine Herkunft: Wo das Volk vorher
      // stand, weiß niemand mehr.
      await tester.runAsync(() async {
        await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
        await ernteAnlegen('v-1', DateTime(2026, 6, 20), kg: 20);
        await datenbank.insertHiveAction(
          HiveActionModel(
            id: 'umzug-1',
            hiveId: 'v-1',
            date: DateTime(2026, 8, 1),
            type: HiveActionTypes.moved,
            createdAt: DateTime(2026, 8, 1),
          ),
        );
      });
      await aufbauen(tester);

      expect(find.text('20 kg'), findsWidgets);
      expect(
        find.textContaining('20 kg lassen sich keinem Stand zuordnen'),
        findsOneWidget,
      );
      expect(find.text('Zu keiner Ernte steht ein Stand.'), findsOneWidget);
    });
  });

  group('Mehrere Jahre', () {
    Future<void> zweiJahre() async {
      await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
      await ernteAnlegen('v-1', DateTime(2025, 7, 1), kg: 25);
      await ernteAnlegen('v-1', DateTime(2026, 7, 1), kg: 30);
    }

    testWidgets('stehen als Streifen, das jüngste zuerst', (tester) async {
      await tester.runAsync(zweiJahre);
      await aufbauen(tester);

      expect(find.widgetWithText(ChoiceChip, '2026'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '2025'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '2026'))
            .selected,
        isTrue,
      );
    });

    testWidgets('das Vorjahr steht beim Jahr daneben', (tester) async {
      await tester.runAsync(zweiJahre);
      await aufbauen(tester);

      expect(find.text('Vorjahr 25 kg'), findsOneWidget);
      expect(find.text('5 kg mehr'), findsOneWidget);
    });

    testWidgets('gleich viel steht als Auskunft da', (tester) async {
      await tester.runAsync(() async {
        await volkAnlegen('v-1', 'Lotte', stand: 'Zuhause');
        await ernteAnlegen('v-1', DateTime(2025, 7, 1), kg: 30);
        await ernteAnlegen('v-1', DateTime(2026, 7, 1), kg: 30);
      });
      await aufbauen(tester);

      expect(
        find.text('gleich viel'),
        findsOneWidget,
        reason: 'kein Unterschied ist etwas anderes als kein Vorjahr',
      );
    });

    testWidgets('ein anderes Jahr antippen rechnet neu', (tester) async {
      await tester.runAsync(zweiJahre);
      await aufbauen(tester);

      expect(find.text('30 kg'), findsWidgets);

      await tester.tap(find.widgetWithText(ChoiceChip, '2025'));
      await tester.pump();

      expect(find.text('25 kg'), findsWidgets);
      expect(
        find.text('Vorjahr 25 kg'),
        findsNothing,
        reason: '2024 gibt es nicht, also gibt es auch kein Vorjahr',
      );
    });
  });
}
