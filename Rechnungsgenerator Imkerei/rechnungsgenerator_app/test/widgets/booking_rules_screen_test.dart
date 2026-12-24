// Dieser Test braucht die Testhaken der Datenbank.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/booking_rules_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Buchungsregeln-Bildschirm: Handlungen wählen, Karten je Größe, Zeilen
/// anlegen, ändern, entfernen und die Größen-Auswahl.
///
/// Der Bildschirm ist lang und hatte bisher keinen Test, der ihn anfasst. Geprüft
/// wird darum, was der Imker sieht und tippt – und was davon in der Datenbank
/// landet. Was er nicht anfasst, steht nicht hier.
///
/// Dazu gehören die Regeln, die man leicht bricht: Eine Größe, die nur im
/// Verlauf dazugenommen wurde, verschwindet beim Handlungswechsel wieder; der
/// Vorschlag steht nur an einer Größen-Karte der Werkseinstellung; und eine
/// Zeile, die nicht buchbar ist, wird gekennzeichnet statt verschwiegen.
///
/// **Alles, was die Platte anfasst, läuft in [WidgetTester.runAsync].** Im
/// Testkörper steht die Uhr still. Gewartet wird mit Polling, nie mit festen
/// Wartezeiten – die sind auf dem CI-Läufer zu kurz.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // Die Handlungen stehen im Verzeichnis und werden nach jedem Test auf die
  // Werkseinstellung zurückgesetzt.
  tearDown(() => BookingActions.catalog.useDefaults());

  final datenbank = DatabaseService();

  /// Eine selbst angelegte Handlung. Das Abfüllen ist die einzige, die die App
  /// mitliefert, und sie steht hier mit Absicht als Standard.
  const kerzen = 'kerzen';

  /// Das Verzeichnis der Handlungen: das Abfüllen und – optional – „Kerzen
  /// ziehen“. Ohne [mitKerzen] gibt es nur eine Handlung.
  void handlungen({bool mitKerzen = false}) {
    BookingActions.catalog.apply([
      const CatalogEntry(
        catalog: Catalogs.bookingAction,
        key: BookingActions.bottling,
        label: 'Abfüllen',
        sortOrder: 0,
        builtIn: true,
      ),
      if (mitKerzen)
        const CatalogEntry(
          catalog: Catalogs.bookingAction,
          key: kerzen,
          label: 'Kerzen ziehen',
          sortOrder: 1,
        ),
    ]);
  }

  /// Eine gespeicherte Regel-Zeile, direkt in die Tabelle geschrieben.
  Future<void> regel(
    Database db,
    String id, {
    required String handlung,
    int? groesse,
    String? gruppe,
    String? postenId,
    double menge = 1,
    bool zugang = false,
    bool entsteht = false,
    bool mitGroesse = false,
    int reihe = 0,
  }) async {
    await db.insert(
      'booking_rules',
      BookingRuleModel(
        id: id,
        action: handlung,
        scopeSizeG: groesse,
        targetKind: postenId == null
            ? BookingTargets.category
            : BookingTargets.item,
        itemId: postenId,
        category: postenId == null ? gruppe : null,
        matchSize: mitGroesse,
        quantity: menge,
        isInbound: zugang,
        isTarget: zugang && entsteht,
        sortOrder: reihe,
        createdAt: DateTime(2026, 3, 1),
      ).toMap(),
    );
  }

  /// Pollt, bis [fertig] wahr ist. Nie feste Wartezeiten.
  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() fertig, {
    String? warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (fertig()) {
        await tester.pump(const Duration(milliseconds: 100));
        return;
      }
    }
    fail('nicht erreicht: ${warum ?? 'Bedingung'}');
  }

  Future<void> wartenAuf(WidgetTester tester, Finder finder, {String? warum}) =>
      wartenBis(
        tester,
        () => finder.evaluate().isNotEmpty,
        warum: warum ?? finder.toString(),
      );

  /// Öffnet den Bildschirm. Die Datenbank wird vorher frisch angelegt und mit
  /// [saat] gefüllt; danach wird gewartet, bis der Ladekreis weg ist.
  Future<Database> starten(
    WidgetTester tester, {
    String? handlung,
    int? hervor,
    Future<void> Function(Database db)? saat,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 6000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late Database db;
    await tester.runAsync(() async {
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1),
      );
      await datenbank.createSchemaForTests(db);
      // Das Schema legt die Zeile fürs gefüllte Glas schon an. Sie hat eine
      // Größe, und damit würden alle Standardgrößen angeboten – jeder Test
      // soll mit einer leeren Tabelle anfangen.
      await db.delete('booking_rules');
      datenbank.databaseForTests = db;
      if (saat != null) await saat(db);
    });
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: BookingRulesScreen(action: handlung, highlightSizeG: hervor),
        ),
      );
      await tester.pump();
    });
    await wartenBis(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      warum: 'der Ladekreis verschwindet',
    );
    return db;
  }

  /// Lässt Speicherung und Neuladen zu Ende laufen, bevor die Anzeige geprüft
  /// wird.
  Future<void> ruhig(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  /// Alle Regel-Zeilen aus der Tabelle, roh gelesen.
  Future<List<BookingRuleModel>> alleZeilen(WidgetTester tester) async =>
      (await tester.runAsync(() => datenbank.getAllBookingRules()))!;

  /// Wartet, bis die Zeilen in der Datenbank [fertig] sind, und gibt sie zurück.
  Future<List<BookingRuleModel>> zeilenBis(
    WidgetTester tester,
    bool Function(List<BookingRuleModel>) fertig, {
    required String warum,
  }) async {
    for (var i = 0; i < 150; i++) {
      final alle = await alleZeilen(tester);
      if (fertig(alle)) {
        await ruhig(tester);
        return alle;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('nicht erreicht: $warum');
  }

  /// Die Karte mit dieser Überschrift – die Card, die den Text enthält.
  Finder karte(String titel) =>
      find.ancestor(of: find.text(titel), matching: find.byType(Card));

  /// Eine Größe über den Dialog dazunehmen, indem man den Chip antippt.
  Future<void> groesseDazu(WidgetTester tester, String chip) async {
    await tester.tap(find.text('Für eine Größe getrennt festlegen'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(ActionChip, chip));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Den „+"-Knopf in der Karte mit dieser Überschrift antippen.
  Future<void> zeileHinzu(WidgetTester tester, String titel) async {
    await tester.tap(
      find.descendant(
        of: karte(titel),
        matching: find.byTooltip('Zeile hinzufügen'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Das Mengenfeld im offenen Zeilen-Dialog.
  Finder mengeFeld() => find.widgetWithText(TextField, 'Menge je Stück');

  /// Der „Übernehmen“-Knopf des obersten Dialogs.
  Finder uebernehmen() => find.widgetWithText(FilledButton, 'Übernehmen');

  /// Das Menü einer Zeile antippen und einen Eintrag wählen.
  Future<void> ausMenue(WidgetTester tester, int zeile, String eintrag) async {
    await tester.tap(find.byType(PopupMenuButton<String>).at(zeile));
    await tester.pumpAndSettle();
    await tester.tap(find.text(eintrag));
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('Die Handlungswahl', () {
    testWidgets('bei einer einzigen Handlung steht der Hinweis', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      expect(
        find.textContaining('Handlungen am Lager'),
        findsOneWidget,
        reason:
            'mit nur einer Handlung wird gesagt, wo die anderen angelegt '
            'werden',
      );
    });

    testWidgets('bei zwei Handlungen steht kein Hinweis', (tester) async {
      handlungen(mitKerzen: true);
      await starten(tester);

      expect(
        find.textContaining('Handlungen am Lager'),
        findsNothing,
        reason: 'mit zwei Handlungen steht der Hinweis nur im Weg',
      );
      expect(find.widgetWithText(ChoiceChip, 'Abfüllen'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Kerzen ziehen'), findsOneWidget);
    });

    testWidgets('eine Handlung antippen zeigt deren Zeilen', (tester) async {
      handlungen(mitKerzen: true);
      await starten(
        tester,
        saat: (db) async {
          await regel(
            db,
            'r1',
            handlung: BookingActions.bottling,
            gruppe: StockCategories.labels,
          );
          await regel(
            db,
            'r2',
            handlung: kerzen,
            gruppe: StockCategories.cartons,
          );
        },
      );

      expect(find.text('Etiketten'), findsOneWidget);
      expect(
        find.text('Kartons'),
        findsNothing,
        reason: 'die Zeile von „Kerzen ziehen“ steht bei „Abfüllen“ nicht',
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Kerzen ziehen'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Kartons'), findsOneWidget);
      expect(
        find.text('Etiketten'),
        findsNothing,
        reason: 'bei „Kerzen ziehen“ stehen nur deren Zeilen',
      );
    });

    testWidgets(
      'eine Handlung, die nur in gespeicherten Zeilen vorkommt, steht trotzdem zur Wahl',
      (tester) async {
        handlungen();
        await starten(
          tester,
          saat: (db) async {
            await regel(
              db,
              'r1',
              handlung: 'wachs',
              gruppe: StockCategories.other,
            );
          },
        );

        expect(
          find.widgetWithText(ChoiceChip, 'wachs'),
          findsOneWidget,
          reason:
              'eine Handlung mit gespeicherten Zeilen darf nicht '
              'unerreichbar sein, auch wenn sie nicht im Verzeichnis steht',
        );
      },
    );

    testWidgets('beim Umschalten fällt eine eben dazugenommene Größe weg', (
      tester,
    ) async {
      handlungen(mitKerzen: true);
      await starten(tester);

      await groesseDazu(tester, '500 g');
      expect(
        karte('500 g-Gläser'),
        findsOneWidget,
        reason: 'die dazugenommene Größe steht als Karte da',
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Kerzen ziehen'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Abfüllen'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        karte('500 g-Gläser'),
        findsNothing,
        reason:
            'eine Größe ohne Zeile ist Zustand des Bildschirms und '
            'verschwindet beim Handlungswechsel',
      );
    });
  });

  group('Die Karten', () {
    testWidgets('die Karte „Gilt für jede Größe“ steht immer da', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      expect(
        find.text('Gilt für jede Größe'),
        findsOneWidget,
        reason: 'auch ohne jede Zeile gibt es die Karte für alle Größen',
      );
    });

    testWidgets('ohne Zeile stehen die beiden verschiedenen Sätze', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      expect(find.text('Keine Zeile ohne Größe.'), findsOneWidget);

      await groesseDazu(tester, '500 g');

      expect(
        find.text('Noch keine Zeile für diese Größe.'),
        findsOneWidget,
        reason:
            'eine leere Größen-Karte sagt, dass für diese Größe noch '
            'nichts steht',
      );
    });

    testWidgets('der Vorschlag steht nur an einer Größen-Karte', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      await groesseDazu(tester, '500 g');

      expect(
        find.text('Vorschlag übernehmen'),
        findsOneWidget,
        reason: 'beim Abfüllen gibt es den Vorschlag an der leeren Größe',
      );
      expect(
        find.descendant(
          of: karte('Gilt für jede Größe'),
          matching: find.text('Vorschlag übernehmen'),
        ),
        findsNothing,
        reason: 'der Vorschlag gehört nicht zur Karte für jede Größe',
      );
      expect(
        find.descendant(
          of: karte('500 g-Gläser'),
          matching: find.text('Vorschlag übernehmen'),
        ),
        findsOneWidget,
        reason: 'der Vorschlag gehört zur leeren Größen-Karte',
      );
    });

    testWidgets(
      'bei einer selbst angelegten Handlung gibt es keinen Vorschlag',
      (tester) async {
        handlungen(mitKerzen: true);
        await starten(tester, handlung: kerzen);

        await groesseDazu(tester, '500 g');

        expect(
          karte('500 g-Gläser'),
          findsOneWidget,
          reason: 'die leere Größen-Karte ist da',
        );
        expect(
          find.text('Vorschlag übernehmen'),
          findsNothing,
          reason:
              'was bei „Kerzen ziehen“ abgeht, weiß die App nicht und '
              'rät es nicht',
        );
      },
    );

    testWidgets('die Vorschau rechnet mit 120 Stück', (tester) async {
      handlungen(mitKerzen: true);
      await starten(
        tester,
        handlung: kerzen,
        saat: (db) async {
          await regel(
            db,
            'r1',
            handlung: kerzen,
            gruppe: StockCategories.other,
          );
          await regel(
            db,
            'r2',
            handlung: kerzen,
            gruppe: StockCategories.cartons,
            menge: 1 / 12,
            reihe: 1,
          );
        },
      );

      expect(
        find.text('bei 120 Stück: −120 Sonstiges, −10 Kartons'),
        findsOneWidget,
        reason:
            'die Vorschau rechnet je Zeile mit 120 Stück, ein Zwölftel '
            'ergibt 10',
      );
    });

    testWidgets('eine kaputte Zeile wird gekennzeichnet', (tester) async {
      handlungen(mitKerzen: true);
      await starten(
        tester,
        handlung: kerzen,
        saat: (db) async {
          // Eine Warengruppe ohne Gruppe: so eine Zeile ist nicht buchbar.
          await regel(db, 'r1', handlung: kerzen, gruppe: '');
        },
      );

      expect(
        find.text('Diese Zeile taugt so nicht – ändern oder entfernen'),
        findsOneWidget,
        reason: 'eine Zeile ohne Gruppe wird gesagt, statt still zu fehlen',
      );
    });

    testWidgets('die hervorgehobene Größe bekommt einen Rahmen', (
      tester,
    ) async {
      handlungen();
      await starten(
        tester,
        hervor: 500,
        saat: (db) async {
          await regel(
            db,
            'r1',
            handlung: BookingActions.bottling,
            groesse: 500,
            gruppe: StockCategories.jars,
            mitGroesse: true,
          );
          await regel(
            db,
            'r2',
            handlung: BookingActions.bottling,
            groesse: 250,
            gruppe: StockCategories.jars,
            mitGroesse: true,
            reihe: 1,
          );
        },
      );

      final hervorgehoben = tester.widget<Card>(karte('500 g-Gläser'));
      final rahmen = hervorgehoben.shape as RoundedRectangleBorder;
      expect(
        rahmen.side.width,
        1.5,
        reason: 'die Größe aus dem Abfüll-Dialog bekommt den Rahmen',
      );

      final andere = tester.widget<Card>(karte('250 g-Gläser'));
      final ohne = andere.shape as RoundedRectangleBorder;
      expect(
        ohne.side.width,
        0,
        reason: 'die anderen Größen-Karten haben keinen Rahmen',
      );
    });
  });

  group('Eine Größe dazunehmen', () {
    testWidgets('der Knopf macht den Dialog auf', (tester) async {
      handlungen();
      await starten(tester);

      await tester.tap(find.text('Für eine Größe getrennt festlegen'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Welche Größe?'), findsOneWidget);
    });

    testWidgets('eine angebotene Größe antippen legt die Karte an', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      await groesseDazu(tester, '500 g');

      expect(
        karte('500 g-Gläser'),
        findsOneWidget,
        reason: 'die gewählte Größe bekommt ihre Karte',
      );
    });

    testWidgets(
      'eine Größe, die schon eine Karte hat, steht nicht mehr zur Auswahl',
      (tester) async {
        handlungen();
        await starten(
          tester,
          saat: (db) async {
            await regel(
              db,
              'r1',
              handlung: BookingActions.bottling,
              groesse: 500,
              gruppe: StockCategories.jars,
            );
          },
        );

        await tester.tap(find.text('Für eine Größe getrennt festlegen'));
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.widgetWithText(ActionChip, '500 g'),
          findsNothing,
          reason: 'eine Größe mit Karte wird nicht doppelt angeboten',
        );
        // Sobald eine Zeile eine Größe verlangt, bekommen alle Standardgrößen
        // ihre Karte. Dann bleibt im Dialog nichts zur Auswahl übrig.
        expect(
          find.byType(ActionChip),
          findsNothing,
          reason: 'alle Standardgrößen haben hier schon eine Karte',
        );
        expect(
          karte('250 g-Gläser'),
          findsOneWidget,
          reason: 'die Standardgröße 250 g hat ihre Karte, auch ohne Zeile',
        );
      },
    );

    testWidgets('ohne getippte Größe ist Übernehmen grau', (tester) async {
      handlungen();
      await starten(tester);

      await tester.tap(find.text('Für eine Größe getrennt festlegen'));
      await tester.pump(const Duration(milliseconds: 300));

      final knopf = tester.widget<FilledButton>(uebernehmen());
      expect(
        knopf.onPressed,
        isNull,
        reason: 'ohne Eingabe gibt es nichts zu übernehmen',
      );
    });

    testWidgets('eine eigene Größe eintippen legt die Karte an', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      await tester.tap(find.text('Für eine Größe getrennt festlegen'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.widgetWithText(TextField, 'andere Größe…'),
        '80 g',
      );
      await tester.pump();
      await tester.tap(uebernehmen());
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        karte('80 g-Gläser'),
        findsOneWidget,
        reason: 'das 80-g-Glas kommt ohne Liste im Code als Karte dazu',
      );
    });

    testWidgets('eine Größe außerhalb der Grenzen bleibt grau', (tester) async {
      handlungen();
      await starten(tester);

      await tester.tap(find.text('Für eine Größe getrennt festlegen'));
      await tester.pump(const Duration(milliseconds: 300));

      final feld = find.widgetWithText(TextField, 'andere Größe…');

      await tester.enterText(feld, '${JarSizes.max + 1}');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(uebernehmen()).onPressed,
        isNull,
        reason: 'über ${JarSizes.max} g lässt sich nichts übernehmen',
      );

      await tester.enterText(feld, '${JarSizes.min - 1}');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(uebernehmen()).onPressed,
        isNull,
        reason: 'unter ${JarSizes.min} g lässt sich nichts übernehmen',
      );
    });
  });

  group('Eine Zeile anlegen, ändern, entfernen', () {
    testWidgets('„Zeile hinzufügen“ macht den Dialog auf', (tester) async {
      handlungen();
      await starten(tester);

      await zeileHinzu(tester, 'Gilt für jede Größe');

      expect(
        find.text('Zeile hinzufügen'),
        findsOneWidget,
        reason: 'der Dialog hat den Titel für eine neue Zeile',
      );
      expect(
        find.text('Was wird bei „Abfüllen“ bei jeder Größe gebucht?'),
        findsOneWidget,
        reason: 'der Satz nennt Handlung und Abschnitt',
      );
    });

    testWidgets('ohne Warengruppe ist Übernehmen grau', (tester) async {
      handlungen();
      await starten(tester);

      await zeileHinzu(tester, 'Gilt für jede Größe');

      expect(
        tester.widget<FilledButton>(uebernehmen()).onPressed,
        isNull,
        reason: 'eine Zeile ohne Warengruppe wird nicht angelegt',
      );
    });

    testWidgets('eine Zeile mit Warengruppe und Menge wird gespeichert', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      await zeileHinzu(tester, 'Gilt für jede Größe');

      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(DropdownButtonFormField<String>),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Etiketten').last);
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(mengeFeld(), '2');
      await tester.pump();
      await tester.tap(uebernehmen());
      await tester.pump(const Duration(milliseconds: 300));

      final alle = await zeilenBis(
        tester,
        (alle) => alle.length == 1,
        warum: 'die neue Zeile in der Datenbank',
      );
      expect(
        alle.single.category,
        StockCategories.labels,
        reason: 'die gewählte Warengruppe wird gespeichert',
      );
      expect(
        alle.single.quantity,
        2,
        reason: 'die eingetippte Menge wird gespeichert',
      );
      expect(
        alle.single.scopeSizeG,
        isNull,
        reason: 'die Zeile steht in der Karte für jede Größe',
      );
      await wartenBis(
        tester,
        () => find.byType(AlertDialog).evaluate().isEmpty,
        warum: 'der Dialog geht nach dem Übernehmen zu',
      );
      expect(
        find.text('Etiketten'),
        findsOneWidget,
        reason: 'die Zeile steht auch auf dem Bildschirm',
      );
    });

    testWidgets(
      'in einem Größen-Abschnitt ist „Größe aus dem Vorgang“ von Anfang an gehakt',
      (tester) async {
        handlungen();
        await starten(
          tester,
          saat: (db) async {
            await regel(
              db,
              'r1',
              handlung: BookingActions.bottling,
              groesse: 500,
              gruppe: StockCategories.jars,
              mitGroesse: true,
            );
          },
        );

        await zeileHinzu(tester, '500 g-Gläser');
        final mitGroesse = tester.widget<CheckboxListTile>(
          find.widgetWithText(
            CheckboxListTile,
            'Größe aus dem Vorgang übernehmen',
          ),
        );
        expect(
          mitGroesse.value,
          isTrue,
          reason:
              'in einer Größen-Karte meint eine neue Zeile fast immer die '
              'Größe des Vorgangs',
        );

        await tester.tap(find.widgetWithText(TextButton, 'Abbrechen'));
        await tester.pump(const Duration(milliseconds: 300));

        await zeileHinzu(tester, 'Gilt für jede Größe');
        final ohneGroesse = tester.widget<CheckboxListTile>(
          find.widgetWithText(
            CheckboxListTile,
            'Größe aus dem Vorgang übernehmen',
          ),
        );
        expect(
          ohneGroesse.value,
          isFalse,
          reason:
              'in der Karte für jede Größe gibt es keine Größe des '
              'Vorgangs zu übernehmen',
        );
      },
    );

    testWidgets(
      'bei „Abgang“ gibt es keinen Haken „Das entsteht bei dieser Handlung“',
      (tester) async {
        handlungen();
        await starten(tester);

        await zeileHinzu(tester, 'Gilt für jede Größe');

        expect(
          find.text('Das entsteht bei dieser Handlung'),
          findsNothing,
          reason: 'ein Abgang kann nichts entstehen lassen',
        );
      },
    );

    testWidgets('bei „Zugang“ gibt es ihn', (tester) async {
      handlungen();
      await starten(tester);

      await zeileHinzu(tester, 'Gilt für jede Größe');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Zugang'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Das entsteht bei dieser Handlung'),
        findsOneWidget,
        reason: 'ein Zugang kann das gefüllte Glas sein',
      );
    });

    testWidgets('von Zugang zurück auf Abgang nimmt den Haken wieder weg', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      await zeileHinzu(tester, 'Gilt für jede Größe');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Zugang'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Das entsteht bei dieser Handlung'));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.widgetWithText(ChoiceChip, 'Abgang'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Das entsteht bei dieser Handlung'),
        findsNothing,
        reason: 'bei Abgang gibt es den Haken nicht mehr',
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Zugang'));
      await tester.pump(const Duration(milliseconds: 300));
      final haken = tester.widget<CheckboxListTile>(
        find.widgetWithText(
          CheckboxListTile,
          'Das entsteht bei dieser Handlung',
        ),
      );
      expect(
        haken.value,
        isFalse,
        reason: 'der Haken war beim Abgang zurückgesetzt und bleibt es',
      );
    });

    testWidgets('„Ändern“ trifft dieselbe Zeile und legt keine zweite an', (
      tester,
    ) async {
      handlungen(mitKerzen: true);
      await starten(
        tester,
        handlung: kerzen,
        saat: (db) async {
          await regel(
            db,
            'r1',
            handlung: kerzen,
            gruppe: StockCategories.other,
          );
        },
      );

      await ausMenue(tester, 0, 'Ändern');
      await tester.enterText(mengeFeld(), '3');
      await tester.pump();
      await tester.tap(uebernehmen());
      await tester.pump(const Duration(milliseconds: 300));

      final alle = await zeilenBis(
        tester,
        (alle) => alle.isNotEmpty && alle.single.quantity == 3,
        warum: 'die geänderte Menge 3 in der Datenbank',
      );
      expect(
        alle,
        hasLength(1),
        reason:
            'die geänderte Zeile ersetzt die alte, eine zweite entsteht '
            'nicht',
      );
      expect(
        alle.single.id,
        'r1',
        reason: 'es ist dieselbe Zeile, die geändert wurde',
      );
    });

    // Dass „Ändern“ dieselbe Zeile trifft, hält bei **einer** Zeile auch
    // dann, wenn der Bildschirm die neue Fassung anhängt statt sie an ihrer
    // Stelle zu ersetzen: Die Datenbank räumt den doppelten Schlüssel weg.
    // Sichtbar wird der Unterschied erst bei zweien – dann springt die
    // geänderte Zeile nach unten.
    testWidgets('„Ändern“ lässt die Zeile an ihrer Stelle', (tester) async {
      handlungen(mitKerzen: true);
      await starten(
        tester,
        handlung: kerzen,
        saat: (db) async {
          await regel(
            db,
            'r1',
            handlung: kerzen,
            gruppe: StockCategories.other,
          );
          await regel(
            db,
            'r2',
            handlung: kerzen,
            gruppe: StockCategories.cartons,
            reihe: 1,
          );
        },
      );

      expect(
        tester.getTopLeft(find.text('Sonstiges')).dy,
        lessThan(tester.getTopLeft(find.text('Kartons')).dy),
        reason: 'vorher steht „Sonstiges“ oben',
      );

      await ausMenue(tester, 0, 'Ändern');
      await tester.enterText(mengeFeld(), '3');
      await tester.pump();
      await tester.tap(uebernehmen());
      await tester.pump(const Duration(milliseconds: 300));

      final alle = await zeilenBis(
        tester,
        (alle) => alle.any((z) => z.id == 'r1' && z.quantity == 3),
        warum: 'die geänderte Menge 3 in der Datenbank',
      );
      expect(
        alle,
        hasLength(2),
        reason: 'es bleiben beide Zeilen',
      );
      expect(
        alle.firstWhere((z) => z.id == 'r1').sortOrder,
        lessThan(alle.firstWhere((z) => z.id == 'r2').sortOrder),
        reason: 'wer die obere Zeile ändert, will sie oben behalten – '
            'nicht am Ende wiederfinden',
      );
      expect(
        tester.getTopLeft(find.text('Sonstiges')).dy,
        lessThan(tester.getTopLeft(find.text('Kartons')).dy),
        reason: 'auch auf dem Bildschirm steht sie noch oben',
      );
    });

    testWidgets('„Entfernen“ nimmt die Zeile weg', (tester) async {
      handlungen(mitKerzen: true);
      await starten(
        tester,
        handlung: kerzen,
        saat: (db) async {
          await regel(
            db,
            'r1',
            handlung: kerzen,
            gruppe: StockCategories.other,
          );
          await regel(
            db,
            'r2',
            handlung: kerzen,
            gruppe: StockCategories.cartons,
            reihe: 1,
          );
        },
      );

      await ausMenue(tester, 0, 'Entfernen');

      final alle = await zeilenBis(
        tester,
        (alle) => alle.length == 1,
        warum: 'eine Zeile weniger in der Datenbank',
      );
      expect(alle.single.id, 'r2', reason: 'die andere Zeile bleibt stehen');
      expect(
        find.text('Sonstiges'),
        findsNothing,
        reason: 'die entfernte Zeile steht nicht mehr auf dem Bildschirm',
      );
    });

    testWidgets('„Vorschlag übernehmen“ legt die Zeilen an und sagt es', (
      tester,
    ) async {
      handlungen();
      await starten(tester);

      await groesseDazu(tester, '500 g');
      await tester.tap(find.text('Vorschlag übernehmen'));
      await tester.pump(const Duration(milliseconds: 300));

      final alle = await zeilenBis(
        tester,
        (alle) => alle.length == BookingDefaults.forSize(500).length,
        warum: 'die drei Zeilen des Vorschlags in der Datenbank',
      );
      expect(alle.map((z) => z.category).toList(), [
        for (final z in BookingDefaults.forSize(500)) z.category,
      ], reason: 'die Zeilen kommen in der Reihenfolge des Vorschlags');
      expect(
        alle.every((z) => z.scopeSizeG == 500),
        isTrue,
        reason: 'alle Zeilen gelten für die 500-g-Gläser',
      );

      await wartenAuf(
        tester,
        find.text('Vorschlag übernommen – ändern kannst du ihn jederzeit'),
        warum: 'die Meldung nach dem Übernehmen',
      );
    });
  });
}
