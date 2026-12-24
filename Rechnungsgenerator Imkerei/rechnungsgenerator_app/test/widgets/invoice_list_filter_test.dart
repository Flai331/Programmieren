import 'package:beebrain/models/payment_reminder_model.dart';
import 'package:beebrain/screens/invoice_list_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../support/invoice_rows.dart';

/// Die Belegliste von der Bedienseite: die Filterleiste, die leeren
/// Zustände, der Stand zum Antippen, das Löschen mit Rückfrage und die
/// Mahnzeile.
///
/// Was an der Karte **steht** – „Abgerechnet“, der Liefertermin, der Weg zur
/// Rechnung – prüft `document_list_screen_test.dart`. Hier steht, was
/// passiert, wenn man etwas antippt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late sql.Database db;

  /// Die Liste mit diesen Belegen aufmachen.
  Future<void> zeigeListe(
    WidgetTester tester,
    List<Map<String, Object?>> dokumente, {
    String typ = 'invoice',
    String filter = 'all',
    List<PaymentReminderModel> mahnungen = const [],
  }) async {
    await tester.runAsync(() async {
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 44),
      );
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      for (final d in dokumente) {
        await db.insert('invoices', d);
      }
      for (final m in mahnungen) {
        await datenbank.insertReminder(m);
      }
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InvoiceListScreen(initialDocType: typ, initialFilter: filter),
        ),
      ),
    );
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Wartet, bis etwas weg ist – fürs Löschen.
  Future<void> wartenBis(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (finder.evaluate().isEmpty) return;
    }
    fail('nicht verschwunden: ${warum ?? finder.toString()}');
  }

  /// Antippen und der Datenbank hinterherlaufen lassen.
  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.tap(was);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Der Stand, wie er wirklich in der Tabelle steht.
  Future<String> standInDerTabelle(WidgetTester tester, String id) async {
    late String stand;
    await tester.runAsync(() async {
      final zeilen = await db.query(
        'invoices',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [id],
      );
      stand = zeilen.first['status'] as String;
    });
    return stand;
  }

  Map<String, Object?> rechnung(
    String nummer, {
    String stand = 'draft',
    String id = '',
    double summe = 119.0,
  }) => dokumentZeile(
    id: id.isEmpty ? 're-$nummer' : id,
    nummer: nummer,
    typ: 'invoice',
    stand: stand,
    summe: summe,
  );

  PaymentReminderModel verschickt(String rechnungId, DunningStage stufe) =>
      PaymentReminderModel(
        id: const Uuid().v4(),
        invoiceId: rechnungId,
        stage: stufe,
        sentAt: DateTime(2026, 12, 8),
        route: DunningRoute.mail,
        note: '',
        createdAt: DateTime(2026, 12, 8),
      );

  group('Die Filterleiste', () {
    testWidgets('jeder Chip zählt seinen Stand', (tester) async {
      await zeigeListe(tester, [
        rechnung('RE-001'),
        rechnung('RE-002', stand: 'sent'),
        rechnung('RE-003', stand: 'sent'),
        rechnung('RE-004', stand: 'paid'),
      ]);
      await wartenAuf(tester, find.text('RE-001'));

      expect(find.text('Alle (4)'), findsOneWidget);
      expect(find.text('Entwurf (1)'), findsOneWidget);
      expect(find.text('Gestellt (2)'), findsOneWidget);
      expect(find.text('Bezahlt (1)'), findsOneWidget);
    });

    testWidgets('ein Chip zeigt nur seinen Stand', (tester) async {
      await zeigeListe(tester, [
        rechnung('RE-001'),
        rechnung('RE-002', stand: 'paid'),
      ]);
      await wartenAuf(tester, find.text('RE-001'));

      await tippen(tester, find.text('Bezahlt (1)'));

      expect(find.text('RE-002'), findsOneWidget);
      expect(
        find.text('RE-001'),
        findsNothing,
        reason: 'der Entwurf gehört nicht zu den bezahlten',
      );
      expect(
        find.text('Alle (2)'),
        findsOneWidget,
        reason: 'die Chips zählen weiter ihren Stand und nicht das, was '
            'gerade zu sehen ist – sonst stünde dort „Alle (1)“',
      );
    });

    testWidgets('steht in einem Stand nichts, sagt die Liste welcher', (
      tester,
    ) async {
      await zeigeListe(tester, [rechnung('RE-001')]);
      await wartenAuf(tester, find.text('RE-001'));

      await tippen(tester, find.text('Bezahlt (0)'));

      expect(find.text('Keine Bezahlt-Rechnungen'), findsOneWidget);
      expect(find.text('RE-001'), findsNothing);
    });

    testWidgets('der Umschalter nimmt den Filter zurück', (tester) async {
      // Sonst stünde bei den Angeboten der Filter „Bezahlt“ – ein Stand, den
      // ein Angebot nicht kennt – und die Liste wäre leer, obwohl Angebote
      // da sind.
      await zeigeListe(tester, [
        rechnung('RE-001', stand: 'paid'),
        dokumentZeile(
          id: 'ang-1',
          nummer: 'AN-001',
          typ: 'quote',
          stand: 'sent',
          summe: 53.5,
        ),
      ]);
      await wartenAuf(tester, find.text('RE-001'));
      await tippen(tester, find.text('Bezahlt (1)'));

      await tippen(tester, find.text('Angebote'));

      expect(find.text('AN-001'), findsOneWidget);
      expect(find.text('Alle (1)'), findsOneWidget);
    });

    testWidgets('der Start-Bildschirm reicht seinen Filter herein', (
      tester,
    ) async {
      // Die Kachel „Bezahlt“ zählt vier und öffnet die Liste: dann müssen
      // dort dieselben vier stehen und nicht alle.
      await zeigeListe(tester, [
        rechnung('RE-001'),
        rechnung('RE-002', stand: 'paid'),
      ], filter: 'paid');
      await wartenAuf(tester, find.text('RE-002'));

      expect(find.text('RE-001'), findsNothing);
    });

    testWidgets('Angebote haben ihre eigenen Stände', (tester) async {
      await zeigeListe(tester, [
        dokumentZeile(
          id: 'ang-1',
          nummer: 'AN-001',
          typ: 'quote',
          stand: 'accepted',
          summe: 53.5,
        ),
      ], typ: 'quote');
      await wartenAuf(tester, find.text('AN-001'));

      expect(find.text('Angenommen (1)'), findsOneWidget);
      expect(find.text('Abgelehnt (0)'), findsOneWidget);
      expect(
        find.text('Versendet (0)'),
        findsOneWidget,
        reason: 'ein Angebot wird versendet, eine Rechnung gestellt',
      );
      expect(
        find.textContaining('Bezahlt'),
        findsNothing,
        reason: 'ein Angebot wird nicht bezahlt',
      );
    });
  });

  group('Wenn nichts da ist', () {
    testWidgets('ohne Rechnung steht der Weg zur ersten da', (tester) async {
      await zeigeListe(tester, []);
      await wartenAuf(tester, find.text('Keine Rechnungen vorhanden'));

      expect(find.text('Erste Rechnung erstellen'), findsOneWidget);
    });

    testWidgets('ohne Angebot heißt es „Erstes Angebot“', (tester) async {
      await zeigeListe(tester, [], typ: 'quote');
      await wartenAuf(tester, find.text('Keine Angebote vorhanden'));

      expect(
        find.text('Erstes Angebot erstellen'),
        findsOneWidget,
        reason: '„Erste Angebot“ wäre falsch',
      );
    });
  });

  group('Was man an der Karte tun kann', () {
    testWidgets('der Stand schaltet beim Antippen weiter', (tester) async {
      await zeigeListe(tester, [rechnung('RE-001')]);
      await wartenAuf(tester, find.text('RE-001'));

      await tippen(tester, find.text('Entwurf'));

      expect(
        await standInDerTabelle(tester, 're-RE-001'),
        'sent',
        reason: 'angetippt heißt geschrieben, nicht nur angezeigt',
      );
      expect(find.text('Gestellt (1)'), findsOneWidget);
    });

    testWidgets('nach dem letzten Stand fängt er wieder vorn an', (
      tester,
    ) async {
      await zeigeListe(tester, [rechnung('RE-001', stand: 'paid')]);
      await wartenAuf(tester, find.text('RE-001'));

      await tippen(tester, find.text('Bezahlt').last);

      expect(await standInDerTabelle(tester, 're-RE-001'), 'draft');
    });

    testWidgets('Abbrechen lässt die Rechnung stehen', (tester) async {
      await zeigeListe(tester, [rechnung('RE-001')]);
      await wartenAuf(tester, find.text('RE-001'));

      await tippen(tester, find.text('Löschen'));
      expect(find.text('Rechnung löschen'), findsOneWidget);
      expect(find.text('Rechnung RE-001 wirklich löschen?'), findsOneWidget);

      await tippen(tester, find.text('Abbrechen'));

      expect(find.text('RE-001'), findsOneWidget);
    });

    testWidgets('gelöscht wird erst nach der Rückfrage', (tester) async {
      await zeigeListe(tester, [rechnung('RE-001')]);
      await wartenAuf(tester, find.text('RE-001'));

      await tippen(tester, find.text('Löschen'));
      await tippen(tester, find.text('Löschen').last);
      await wartenBis(tester, find.text('RE-001'));

      expect(find.text('Rechnung gelöscht'), findsOneWidget);
      late int uebrig;
      await tester.runAsync(() async {
        uebrig = (await db.query('invoices')).length;
      });
      expect(uebrig, 0, reason: 'sie ist wirklich weg, nicht nur ausgeblendet');
    });

    testWidgets('beim Angebot fragt die Rückfrage nach dem Angebot', (
      tester,
    ) async {
      await zeigeListe(tester, [
        dokumentZeile(
          id: 'ang-1',
          nummer: 'AN-001',
          typ: 'quote',
          stand: 'draft',
          summe: 53.5,
        ),
      ], typ: 'quote');
      await wartenAuf(tester, find.text('AN-001'));

      await tippen(tester, find.text('Löschen'));

      expect(find.text('Angebot löschen'), findsOneWidget);
      expect(find.text('Angebot AN-001 wirklich löschen?'), findsOneWidget);
    });
  });

  group('Die Mahnzeile', () {
    testWidgets('eine überfällige Rechnung trägt sie', (tester) async {
      await zeigeListe(tester, [rechnung('RE-001', stand: 'sent')]);
      await wartenAuf(tester, find.text('RE-001'));

      expect(find.textContaining('überfällig seit'), findsOneWidget);
      expect(find.textContaining('noch nichts verschickt'), findsOneWidget);
      expect(
        find.text('Zahlungserinnerung'),
        findsOneWidget,
        reason: 'der nächste Schritt steht als Knopf da',
      );
    });

    testWidgets('eine bezahlte Rechnung trägt sie nicht', (tester) async {
      await zeigeListe(tester, [rechnung('RE-001', stand: 'paid')]);
      await wartenAuf(tester, find.text('RE-001'));

      expect(
        find.textContaining('überfällig'),
        findsNothing,
        reason: 'bezahlt ist erledigt',
      );
    });

    testWidgets('ein Entwurf trägt sie nicht', (tester) async {
      await zeigeListe(tester, [rechnung('RE-001')]);
      await wartenAuf(tester, find.text('RE-001'));

      expect(
        find.textContaining('überfällig'),
        findsNothing,
        reason: 'ein Entwurf ist nie hinausgegangen',
      );
    });

    testWidgets('nach der Zahlungserinnerung steht die 1. Mahnung an', (
      tester,
    ) async {
      await zeigeListe(
        tester,
        [rechnung('RE-001', stand: 'sent')],
        mahnungen: [verschickt('re-RE-001', DunningStage.reminder)],
      );
      await wartenAuf(
        tester,
        find.text('1. Mahnung'),
        warum: 'der Knopf für den nächsten Schritt',
      );

      expect(
        find.textContaining('Zahlungserinnerung verschickt'),
        findsOneWidget,
      );
      expect(
        find.text('Zahlungserinnerung'),
        findsNothing,
        reason: 'die ist hinaus – zweimal dieselbe Stufe gibt es nicht',
      );
    });

    testWidgets('nach der 2. Mahnung ist kein Knopf mehr da', (tester) async {
      await zeigeListe(
        tester,
        [rechnung('RE-001', stand: 'sent')],
        mahnungen: [
          verschickt('re-RE-001', DunningStage.reminder),
          verschickt('re-RE-001', DunningStage.first),
          verschickt('re-RE-001', DunningStage.second),
        ],
      );
      await wartenAuf(tester, find.textContaining('2. Mahnung verschickt'));

      expect(find.widgetWithText(TextButton, '1. Mahnung'), findsNothing);
      expect(
        find.widgetWithText(TextButton, '2. Mahnung'),
        findsNothing,
        reason: 'ein Knopf, der nichts täte, wäre schlimmer als keiner',
      );
    });

    testWidgets('ohne Kunde sagt die App, warum nicht gemahnt wird', (
      tester,
    ) async {
      await zeigeListe(tester, [rechnung('RE-001', stand: 'sent')]);
      await wartenAuf(tester, find.text('Zahlungserinnerung'));

      await tippen(tester, find.text('Zahlungserinnerung'));

      expect(
        find.textContaining('kein Kunde'),
        findsOneWidget,
        reason: 'ein Mahnbogen ohne Empfänger wäre ein leeres Versprechen',
      );
    });
  });
}
