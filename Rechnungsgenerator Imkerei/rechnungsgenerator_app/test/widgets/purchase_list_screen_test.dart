import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/purchase_list_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

/// Der Bildschirm „Einkäufe“ – was dasteht, wenn man Jahr und Filter wählt.
///
/// Gerechnet wird in [PurchaseService]; die Regeln dort prüft ihr eigener
/// Test. Hier geht es um die Oberfläche auf den Zahlen, die sie liefert.
///
/// Die Beträge unten sind von Hand nachgerechnet, nicht aus dem Code
/// übernommen. Brutto 119 € bei 19 % sind 100 € netto und 19 € Vorsteuer;
/// 107 € bei 7 % sind 100 € netto und 7 € Vorsteuer; 50 € ohne Satz tragen
/// keine Vorsteuer.
///
/// Das laufende Jahr ist die Vorgabe des Bildschirms. Die Fälle rechnen
/// darum mit [jahr] und [jahr] – 1, damit der Test an jedem Tag gleich läuft.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  const uuid = Uuid();
  final jahr = DateTime.now().year;

  /// Ein frisches Schema in einer Datenbank im Speicher.
  Future<void> schema() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  /// Eine Lieferung eintragen.
  Future<void> einkauf({
    String? lieferant,
    String? rechnung,
    required DateTime tag,
    required double brutto,
    double? satz,
    bool bezahlt = false,
  }) => datenbank.insertPurchase(
    PurchaseModel(
      id: uuid.v4(),
      supplier: lieferant,
      invoiceNumber: rechnung,
      date: tag,
      totalGross: brutto,
      vatRate: satz,
      paid: bezahlt,
      createdAt: tag,
    ),
  );

  /// Der Hauptfall: drei Lieferungen im laufenden Jahr, zwei im Jahr davor.
  ///
  /// Laufendes Jahr – Eingekauft 276,00 €, Vorsteuer 26,00 €, Offen 157,00 €.
  /// Das Jahr davor – Eingekauft 345,00 €, Vorsteuer 45,00 €, Offen 0,00 €.
  Future<void> hauptfall() async {
    await einkauf(
      lieferant: 'Glashütte Müller',
      rechnung: 'R-1',
      tag: DateTime(jahr, 3, 10),
      brutto: 119,
      satz: 19,
      bezahlt: true,
    );
    await einkauf(
      lieferant: 'Zuckerhandel',
      tag: DateTime(jahr, 5, 2),
      brutto: 107,
      satz: 7,
    );
    await einkauf(tag: DateTime(jahr, 6, 1), brutto: 50);
    await einkauf(
      lieferant: 'Alt-Händler',
      rechnung: 'A-9',
      tag: DateTime(jahr - 1, 4, 1),
      brutto: 238,
      satz: 19,
      bezahlt: true,
    );
    await einkauf(
      lieferant: 'Imkerbedarf Brand',
      tag: DateTime(jahr - 1, 9, 20),
      brutto: 107,
      satz: 7,
      bezahlt: true,
    );
  }

  /// Polling statt fester Wartezeit: jede Runde gibt der echten Datenbank
  /// – die in einem eigenen Isolate läuft – einen Schritt.
  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() bedingung, {
    required String warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      if (bedingung()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('nicht eingetreten: $warum');
  }

  /// Den Bildschirm aufbauen, ohne auf die Daten zu warten.
  Future<void> aufbauen(
    WidgetTester tester,
    Future<void> Function() fuellen,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await schema();
      await fuellen();
    });
    await tester.pumpWidget(const MaterialApp(home: PurchaseListScreen()));
  }

  /// Den Bildschirm aufmachen und abwarten, bis der Fortschrittskreis weg ist.
  Future<void> bereit(
    WidgetTester tester,
    Future<void> Function() fuellen,
  ) async {
    await aufbauen(tester, fuellen);
    await wartenBis(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      warum: 'der Fortschrittskreis verschwindet nach dem Laden',
    );
  }

  /// Antippen und die Animation abwarten – für Chips und Popups.
  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Ein Jahres- oder Filter-Chip.
  Finder chip(String beschriftung) =>
      find.widgetWithText(ChoiceChip, beschriftung);

  /// Die Karte, in der [text] steht.
  Finder karte(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(Card));

  /// Datum, wie es dasteht: TT.MM.JJJJ.
  String datum(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')}.${d.year}';

  testWidgets(
    'zeigt beim Laden einen Fortschrittskreis, bis die Einkäufe da sind',
    (tester) async {
      await aufbauen(
        tester,
        () => einkauf(tag: DateTime(jahr, 1, 5), brutto: 10),
      );

      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
        reason:
            'Solange die Datenbank liest, muss der Kreis stehen – '
            'sonst sieht der Imker eine leere Liste und glaubt, es gäbe nichts.',
      );

      await wartenBis(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
        warum: 'der Fortschrittskreis verschwindet nach dem Laden',
      );
    },
  );

  testWidgets('hat das laufende Jahr als Chip, auch wenn die App leer ist', (
    tester,
  ) async {
    await bereit(tester, () async {});

    expect(
      chip('$jahr'),
      findsOneWidget,
      reason:
          'Ohne den Chip des laufenden Jahres gäbe es in einer leeren App '
          'keine Jahreszahl, unter der die erste Lieferung landen kann.',
    );
    expect(
      tester.widget<ChoiceChip>(chip('$jahr')).selected,
      isTrue,
      reason: 'Das laufende Jahr muss beim Öffnen auch ausgewählt sein.',
    );
  });

  testWidgets(
    'hat das laufende Jahr auch dann, wenn nur ältere Lieferungen da sind',
    (tester) async {
      await bereit(
        tester,
        () => einkauf(tag: DateTime(jahr - 1, 5, 1), brutto: 30),
      );

      expect(
        chip('$jahr'),
        findsOneWidget,
        reason:
            'Das laufende Jahr gehört dazu, auch wenn nur ein älteres Jahr '
            'Lieferungen hat – sonst fehlt die Zahl, unter der man die neue '
            'einträgt.',
      );
      expect(chip('${jahr - 1}'), findsOneWidget);
    },
  );

  testWidgets('zeigt alle Jahre, das neueste zuerst', (tester) async {
    await bereit(tester, () async {
      await einkauf(tag: DateTime(jahr - 1, 4, 1), brutto: 10);
      await einkauf(tag: DateTime(jahr - 2, 4, 1), brutto: 10);
      await einkauf(tag: DateTime(jahr, 4, 1), brutto: 10);
    });

    final links = [
      jahr,
      jahr - 1,
      jahr - 2,
    ].map((j) => tester.getTopLeft(chip('$j'))).toList();

    expect(
      links[0].dx < links[1].dx && links[1].dx < links[2].dx,
      isTrue,
      reason:
          'Die Jahre müssen von links nach rechts absteigen – das '
          'neueste zuerst. Sonst sucht man ältere Lieferungen an der falschen Stelle.',
    );
    expect(
      links[0].dy == links[1].dy && links[1].dy == links[2].dy,
      isTrue,
      reason: 'Bei genug Platz stehen alle Jahre in einer Reihe.',
    );
  });

  testWidgets(
    'die drei Summen rechnen nur das gewählte Jahr – ein anderes Jahr wählen ändert alle drei',
    (tester) async {
      await bereit(tester, hauptfall);

      expect(
        find.text('276,00\u00a0€'),
        findsOneWidget,
        reason: 'Eingekauft im laufenden Jahr: 119 + 107 + 50 = 276 €.',
      );
      expect(
        find.text('26,00\u00a0€'),
        findsOneWidget,
        reason: 'Vorsteuer im laufenden Jahr: 19 + 7 + 0 = 26 €.',
      );
      expect(
        find.text('157,00\u00a0€'),
        findsOneWidget,
        reason:
            'Offen im laufenden Jahr: nur 107 + 50 = 157 €, '
            'die bezahlten 119 € gehören nicht dazu.',
      );

      await tippe(tester, chip('${jahr - 1}'));

      expect(
        find.text('345,00\u00a0€'),
        findsOneWidget,
        reason:
            'Eingekauft im Vorjahr: 238 + 107 = 345 €. Die Summe muss mit '
            'dem Jahr wechseln, nicht die aller Jahre zeigen.',
      );
      expect(
        find.text('45,00\u00a0€'),
        findsOneWidget,
        reason: 'Vorsteuer im Vorjahr: 38 + 7 = 45 €.',
      );
      expect(
        find.text('0,00\u00a0€'),
        findsOneWidget,
        reason: 'Im Vorjahr ist alles bezahlt, also Offen 0 €.',
      );
      expect(
        find.text('276,00\u00a0€'),
        findsNothing,
        reason:
            'Die Summe des laufenden Jahres darf nach dem Wechsel '
            'nicht mehr stehen.',
      );
      expect(
        find.text('157,00\u00a0€'),
        findsNothing,
        reason:
            'Das offene Geld des laufenden Jahres darf nach dem Wechsel '
            'nicht mehr stehen.',
      );
    },
  );

  testWidgets(
    'die Zeile zeigt Lieferant, Datum · Rechnungsnummer · Satz und die Summe',
    (tester) async {
      await bereit(tester, hauptfall);

      expect(
        find.descendant(
          of: karte('Glashütte Müller'),
          matching: find.text('${datum(DateTime(jahr, 3, 10))} · R-1 · 19 %'),
        ),
        findsOneWidget,
        reason:
            'Darunter stehen Datum, Rechnungsnummer und Steuersatz in dieser '
            'Reihenfolge, mit Mittelpunkt getrennt.',
      );
      expect(
        find.descendant(
          of: karte('Glashütte Müller'),
          matching: find.text('119,00\u00a0€'),
        ),
        findsOneWidget,
        reason: 'Rechts in der Zeile steht die Bruttosumme der Rechnung.',
      );
      expect(
        find.descendant(
          of: karte('Glashütte Müller'),
          matching: find.text('offen'),
        ),
        findsNothing,
        reason:
            'Eine bezahlte Lieferung trägt kein „offen“ – sonst liest man '
            'eine Schuld, wo keine ist.',
      );
      expect(
        find.descendant(
          of: karte('Zuckerhandel'),
          matching: find.text('offen'),
        ),
        findsOneWidget,
        reason: 'Eine unbezahlte Lieferung zeigt unter der Summe „offen“.',
      );
    },
  );

  testWidgets('fehlt die Rechnungsnummer, steht kein leerer Trenner dafür da', (
    tester,
  ) async {
    await bereit(tester, hauptfall);

    expect(
      find.text('${datum(DateTime(jahr, 5, 2))} · 7 %'),
      findsOneWidget,
      reason:
          'Ohne Rechnungsnummer muss die Zeile genau „Datum · 7 %“ '
          'sagen – nicht „Datum ·  · 7 %“ mit einer leeren Stelle.',
    );
  });

  testWidgets(
    'fehlen Rechnungsnummer und Satz, bleibt nur das Datum – ohne Trenner',
    (tester) async {
      await bereit(tester, hauptfall);

      expect(
        find.text(datum(DateTime(jahr, 6, 1))),
        findsOneWidget,
        reason:
            'Ohne Nummer und ohne Satz steht allein das Datum da. Ein '
            'übrig gebliebener Trenner davor oder dahinter wäre sichtbarer Müll.',
      );
    },
  );

  testWidgets('eine Lieferung ohne Lieferant steht als „ohne Lieferant“ da', (
    tester,
  ) async {
    await bereit(tester, hauptfall);

    expect(
      find.text('ohne Lieferant'),
      findsOneWidget,
      reason:
          'Eine Lieferung ohne Namen darf keine leere Zeile sein – '
          'der Imker muss sehen, dass hier noch der Lieferant fehlt.',
    );
  });

  testWidgets('der Filter „Offen“ zeigt nur die unbezahlten Lieferungen', (
    tester,
  ) async {
    await bereit(tester, hauptfall);

    expect(
      karte('Glashütte Müller'),
      findsOneWidget,
      reason: 'Vor dem Filter steht die bezahlte Lieferung noch da.',
    );

    await tippe(tester, chip('Offen'));

    expect(
      karte('Glashütte Müller'),
      findsNothing,
      reason: 'Mit „Offen“ muss die bezahlte Lieferung verschwinden.',
    );
    expect(
      karte('Zuckerhandel'),
      findsOneWidget,
      reason: 'Die unbezahlte Lieferung bleibt mit „Offen“ stehen.',
    );
    expect(
      karte('ohne Lieferant'),
      findsOneWidget,
      reason: 'Die unbezahlte Lieferung ohne Lieferant bleibt ebenfalls.',
    );

    await tippe(tester, chip('Alle'));

    expect(
      karte('Glashütte Müller'),
      findsOneWidget,
      reason: 'Mit „Alle“ kommt die bezahlte Lieferung wieder.',
    );
  });

  testWidgets(
    'der Punkt vor der Zeile ist grün bei bezahlt und rot bei offen',
    (tester) async {
      await bereit(tester, hauptfall);

      // Die beiden Farben stehen im Bildschirm als private Konstanten;
      // hier stehen ihre Werte, damit der Test merkt, wenn sie vertauscht
      // werden. Der Punkt ist das Einzige, was man beim Überfliegen der
      // Liste sieht – vertauscht er die Farben, liest man jede bezahlte
      // Lieferung als offen und umgekehrt.
      const gruen = Color(0xFF4ade80);
      const rot = Color(0xFFff6b6b);

      Color? punkt(String lieferant) {
        final behaelter = tester.widgetList<Container>(
          find.descendant(
            of: karte(lieferant),
            matching: find.byType(Container),
          ),
        );
        for (final b in behaelter) {
          final schmuck = b.decoration;
          if (schmuck is BoxDecoration && schmuck.shape == BoxShape.circle) {
            return schmuck.color;
          }
        }
        return null;
      }

      expect(
        punkt('Glashütte Müller'),
        gruen,
        reason: 'Eine bezahlte Lieferung trägt einen grünen Punkt.',
      );
      expect(
        punkt('Zuckerhandel'),
        rot,
        reason:
            'Eine unbezahlte Lieferung trägt einen roten Punkt – die beiden '
            'Farben dürfen sich nicht vertauschen.',
      );
    },
  );

  testWidgets(
    'fällt das gewählte Jahr weg, springt die Auswahl auf das neueste',
    (tester) async {
      // Der Fall, den es wirklich gibt: Ein älteres Jahr ist gewählt, und
      // dann wird die letzte Lieferung dieses Jahres gelöscht – im Editor,
      // zu dem der Bildschirm sich danach neu lädt. Ohne den Rückfall bliebe
      // eine Jahreszahl gewählt, die es nicht mehr gibt: Die Liste stünde
      // leer, ohne dass ein Chip das Jahr noch anzeigte.
      await bereit(tester, () async {
        // Zwei alte Jahre, damit nach dem Löschen noch zwei Jahre
        // übrigbleiben: Sonst wären das neueste und das älteste dasselbe,
        // und der Test sähe nicht, ob die Auswahl auf dem **neuesten**
        // landet oder irgendwo.
        await einkauf(
          lieferant: 'Vorjahr',
          tag: DateTime(jahr - 1, 4, 1),
          brutto: 90,
        );
        await einkauf(
          lieferant: 'Alt-Händler',
          tag: DateTime(jahr - 2, 4, 1),
          brutto: 60,
        );
      });

      await tippe(tester, chip('${jahr - 2}'));
      expect(
        tester.widget<ChoiceChip>(chip('${jahr - 2}')).selected,
        isTrue,
        reason: 'Das ältere Jahr ist vor dem Löschen gewählt.',
      );

      // Die einzige Lieferung dieses Jahres fällt weg – so, wie sie im
      // Editor wegfällt –, dann wird die Liste neu geladen.
      await tester.runAsync(() async {
        final alle = await datenbank.getAllPurchases();
        for (final e in alle) {
          if (e.date.year == jahr - 2) await datenbank.deletePurchase(e.id);
        }
      });

      // Das Neuladen wird über den [RefreshIndicator] angestoßen, nicht
      // durch eine Wischbewegung: Herunterziehen greift erst, wenn die Liste
      // lang genug zum Scrollen ist, und der Fall hier hat gerade eine
      // Lieferung. Derselbe Aufruf läuft auch, wenn man aus dem Editor
      // zurückkommt – der Weg, auf dem die Lieferung in Wahrheit wegfällt.
      final ziehen = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await tester.runAsync(ziehen.onRefresh);
      await tester.pump();
      await wartenBis(
        tester,
        () => chip('${jahr - 2}').evaluate().isEmpty,
        warum: 'das leere Jahr verschwindet aus der Leiste',
      );

      expect(
        tester.widget<ChoiceChip>(chip('$jahr')).selected,
        isTrue,
        reason:
            'Fällt das gewählte Jahr weg, muss das neueste gewählt sein – '
            'sonst ist gar kein Jahr mehr ausgewählt und die Liste steht '
            'ohne Grund leer.',
      );
      expect(
        tester.widget<ChoiceChip>(chip('${jahr - 1}')).selected,
        isFalse,
        reason:
            'Das älteste übrige Jahr darf es nicht sein – gemeint ist das '
            'neueste, also das laufende.',
      );
      expect(
        find.text('In $jahr steht noch keine Lieferung.'),
        findsOneWidget,
        reason: 'Der leere Hinweis muss das neue Jahr nennen.',
      );
      expect(
        karte('Vorjahr'),
        findsNothing,
        reason:
            'Die Lieferung aus dem Vorjahr gehört nicht in das laufende Jahr.',
      );
    },
  );

  testWidgets(
    'ist im Jahr alles bezahlt, sagt „Offen“ das – ohne den Knopf für eine neue Lieferung',
    (tester) async {
      await bereit(
        tester,
        () => einkauf(
          lieferant: 'Glashütte Müller',
          tag: DateTime(jahr, 3, 10),
          brutto: 119,
          satz: 19,
          bezahlt: true,
        ),
      );

      await tippe(tester, chip('Offen'));

      expect(
        find.text('In $jahr ist alles bezahlt.'),
        findsOneWidget,
        reason:
            'Mit dem Filter „Offen“ und nichts Offenem sagt der Satz, dass '
            'alles bezahlt ist – nicht, dass noch keine Lieferung da ist.',
      );
      expect(
        find.text('Erste Lieferung eintragen'),
        findsNothing,
        reason:
            'Eine neue Lieferung ist hier nicht die Antwort. Der Knopf '
            'gehört nur zur leeren Liste ohne Filter.',
      );
    },
  );

  testWidgets(
    'ist nichts da, steht „noch keine Lieferung“ mit dem Knopf zum Eintragen',
    (tester) async {
      await bereit(tester, () async {});

      expect(
        find.text('In $jahr steht noch keine Lieferung.'),
        findsOneWidget,
        reason:
            'In der leeren Liste sagt der Satz, dass im Jahr noch nichts steht.',
      );
      expect(
        find.text('Erste Lieferung eintragen'),
        findsOneWidget,
        reason:
            'In der leeren Liste muss der Knopf stehen, damit man '
            'die erste Lieferung direkt eintragen kann.',
      );
    },
  );
}
