import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/dunning_service.dart';
import 'package:beebrain/widgets/dunning_prompt.dart';

/// Mahnen: der Bogen, in dem der Text steht, bevor er hinausgeht.
///
/// Eine Mahnung ist ein Brief an einen Kunden, den der Imker kennt. Darum
/// steht der Text hier zum Ändern da, und darum muss stimmen, was der Bogen
/// zusagt: Was unter dem Weg-Umschalter steht, ist eine Zusage darüber, was
/// gleich passiert — eine Mail an eine Adresse, die beim Kunden gar nicht
/// steht, wäre ein falsches Versprechen.
///
/// Der zweite Bogen ist der Verlauf: Nach der 2. Mahnung öffnet sich der
/// Mahn-Bogen nicht mehr, und dann ist der Verlauf die einzige Stelle, an der
/// die Notiz („am Telefon zugesagt für Freitag") noch zu lesen ist.
void main() {
  setUp(() {
    DunningSchedule.useDefaults();
    DunningTemplates.useDefaults();
  });

  final gestellt = DateTime(2026, 11, 1);

  InvoiceModel rechnung({String nummer = '2026-014'}) => InvoiceModel(
    id: 'r1',
    invoiceNumber: nummer,
    companyId: 'firma-1',
    customerId: 'kunde-1',
    date: gestellt,
    paymentTerms: 14,
    taxRate: 7,
    subtotal: 100,
    vat: 7,
    total: 107,
    status: 'sent',
    documentType: 'invoice',
    createdAt: gestellt,
  );

  PaymentReminderModel stufe(
    DunningStage welche, {
    required DateTime verschickt,
    DunningRoute weg = DunningRoute.mail,
    String notiz = '',
  }) => PaymentReminderModel(
    id: 'm-${welche.level}',
    invoiceId: 'r1',
    stage: welche,
    sentAt: verschickt,
    route: weg,
    note: notiz,
    createdAt: verschickt,
  );

  DunningCase fall({
    int tage = 12,
    List<PaymentReminderModel> verschickt = const [],
  }) => DunningCase(invoice: rechnung(), daysOverdue: tage, sent: verschickt);

  /// Platz für einen Bogen mit zwei Textfeldern und zwölf Zeilen Mahntext.
  void grosserSchirm(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 2200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('Der Mahn-Bogen', () {
    /// Was der Bogen am Ende zurückgibt, liegt hinterher in `zurueck`.
    late DunningChoice? zurueck;
    var geschlossen = false;

    Future<void> oeffne(
      WidgetTester tester, {
      DunningCase? welcher,
      DunningStage stufe = DunningStage.first,
      String kunde = 'Hofladen Meyer',
      String? email,
    }) async {
      zurueck = null;
      geschlossen = false;
      grosserSchirm(tester);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () async {
                  zurueck = await showDunningPrompt(
                    ctx,
                    fall: welcher ?? fall(),
                    stage: stufe,
                    customer: kunde,
                    email: email,
                  );
                  geschlossen = true;
                },
                child: const Text('mahnen'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('mahnen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    Finder textfeld() => find.byType(TextField).first;
    Finder notizfeld() => find.byType(TextField).last;
    FilledButton knopf(WidgetTester tester) =>
        tester.widget<FilledButton>(find.byType(FilledButton));

    testWidgets('steht unter der Stufe, um die es geht', (tester) async {
      await oeffne(tester, stufe: DunningStage.second);

      expect(find.text('2. Mahnung'), findsOneWidget);
    });

    testWidgets('nennt Rechnung, Kunde und wie lange sie schon offen ist', (
      tester,
    ) async {
      await oeffne(tester, welcher: fall(tage: 12));

      expect(
        find.textContaining(
          'Rechnung 2026-014 an Hofladen Meyer – überfällig seit 12 Tagen',
        ),
        findsOneWidget,
      );
    });

    testWidgets('der Text steht schon fertig da', (tester) async {
      final welcher = fall();
      await oeffne(tester, welcher: welcher, stufe: DunningStage.first);

      // Derselbe Text, den auch die Mail bekommt: eine zweite Fassung hier
      // hieße, irgendwann zwei verschiedene Briefe zu haben.
      expect(
        tester.widget<TextField>(textfeld()).controller!.text,
        DunningService.textFor(
          welcher,
          DunningStage.first,
          customer: 'Hofladen Meyer',
        ),
      );
    });

    testWidgets('Abbrechen gibt nichts zurück', (tester) async {
      await oeffne(tester);

      await tester.tap(find.text('Abbrechen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(geschlossen, isTrue);
      expect(zurueck, isNull);
    });

    testWidgets('Verschicken gibt Stufe, Text und den Weg zurück', (
      tester,
    ) async {
      await oeffne(tester, stufe: DunningStage.second);

      await tester.tap(find.text('Verschicken').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(zurueck, isNotNull);
      expect(zurueck!.stage, DunningStage.second);
      expect(zurueck!.send, isTrue);
      expect(zurueck!.text, contains('2026-014'));
    });

    testWidgets('ein geänderter Text kommt so zurück, wie er dasteht', (
      tester,
    ) async {
      await oeffne(tester);
      await tester.enterText(
        textfeld(),
        '  Ich hatte es dir am Stand schon gesagt.  ',
      );
      await tester.pump();

      await tester.tap(find.text('Verschicken').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(zurueck!.text, 'Ich hatte es dir am Stand schon gesagt.');
    });

    testWidgets('ohne Text geht nichts hinaus', (tester) async {
      await oeffne(tester);
      await tester.enterText(textfeld(), '');
      await tester.pump();

      expect(
        knopf(tester).onPressed,
        isNull,
        reason: 'eine leere Mahnung ist eine leere Mail',
      );
    });

    testWidgets('ein Text aus Leerzeichen zählt als keiner', (tester) async {
      await oeffne(tester);
      await tester.enterText(textfeld(), '    ');
      await tester.pump();

      expect(knopf(tester).onPressed, isNull);
    });

    testWidgets('wer den Text wieder hinschreibt, kann wieder verschicken', (
      tester,
    ) async {
      await oeffne(tester);
      await tester.enterText(textfeld(), '');
      await tester.pump();
      await tester.enterText(textfeld(), 'Bitte überweisen.');
      await tester.pump();

      expect(knopf(tester).onPressed, isNotNull);
    });

    testWidgets('die Notiz kommt mit und bleibt getrimmt', (tester) async {
      await oeffne(tester);
      await tester.enterText(notizfeld(), '  am Telefon zugesagt für Freitag ');
      await tester.pump();

      await tester.tap(find.text('Verschicken').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(zurueck!.note, 'am Telefon zugesagt für Freitag');
    });

    testWidgets('ohne Notiz steht dort nichts', (tester) async {
      await oeffne(tester);

      await tester.tap(find.text('Verschicken').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(zurueck!.note, isEmpty);
    });

    testWidgets('mit Adresse sagt der Bogen, wohin die Mail geht', (
      tester,
    ) async {
      await oeffne(tester, email: 'meyer@example.org');

      expect(
        find.textContaining('Als Mail an meyer@example.org'),
        findsOneWidget,
      );
    });

    testWidgets('ohne Adresse verspricht er keine Mail', (tester) async {
      await oeffne(tester);

      expect(find.textContaining('keine E-Mail-Adresse'), findsOneWidget);
      expect(
        find.textContaining('Als Mail an'),
        findsNothing,
        reason: 'eine Mail ohne Adresse ist ein falsches Versprechen',
      );
    });

    testWidgets('eine Adresse aus Leerzeichen ist keine', (tester) async {
      await oeffne(tester, email: '   ');

      expect(find.textContaining('keine E-Mail-Adresse'), findsOneWidget);
    });

    testWidgets('„Von Hand“ vermerkt nur und schickt nichts', (tester) async {
      await oeffne(tester, email: 'meyer@example.org');
      await tester.tap(find.text('Von Hand'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.widgetWithText(FilledButton, 'Vermerken'), findsOneWidget);
      expect(find.textContaining('es geht nichts hinaus'), findsOneWidget);
      expect(find.textContaining('Als Mail an'), findsNothing);

      await tester.tap(find.text('Vermerken'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(zurueck!.send, isFalse);
    });
  });

  group('Der Verlauf', () {
    late PaymentReminderModel? zurueck;

    Future<void> oeffne(WidgetTester tester, DunningCase welcher) async {
      zurueck = null;
      grosserSchirm(tester);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () async {
                  zurueck = await showDunningHistory(ctx, fall: welcher);
                },
                child: const Text('verlauf'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('verlauf'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('sagt, wann die Rechnung fällig war', (tester) async {
      await oeffne(tester, fall(tage: 12));

      expect(
        find.textContaining(
          'Fällig war sie am 15.11.2026 – '
          'überfällig seit 12 Tagen.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ohne Stufen steht da, dass noch nichts hinausging', (
      tester,
    ) async {
      await oeffne(tester, fall());

      expect(find.text('Noch nichts verschickt.'), findsOneWidget);
    });

    testWidgets('jede Stufe steht mit Tag und Weg da', (tester) async {
      await oeffne(
        tester,
        fall(
          tage: 20,
          verschickt: [
            stufe(
              DunningStage.reminder,
              verschickt: DateTime(2026, 11, 22),
              weg: DunningRoute.mail,
            ),
          ],
        ),
      );

      expect(
        find.text('Zahlungserinnerung · 22.11.2026 · per Mail'),
        findsOneWidget,
      );
    });

    testWidgets('die Notiz einer Stufe steht darunter', (tester) async {
      await oeffne(
        tester,
        fall(
          verschickt: [
            stufe(
              DunningStage.reminder,
              verschickt: DateTime(2026, 11, 22),
              weg: DunningRoute.byHand,
              notiz: 'am Telefon zugesagt für Freitag',
            ),
          ],
        ),
      );

      expect(find.text('am Telefon zugesagt für Freitag'), findsOneWidget);
    });

    testWidgets('eine Stufe lässt sich zurücknehmen', (tester) async {
      final irrtum = stufe(
        DunningStage.first,
        verschickt: DateTime(2026, 11, 25),
      );
      await oeffne(tester, fall(verschickt: [irrtum]));

      await tester.tap(find.byTooltip('Zurücknehmen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        zurueck,
        same(irrtum),
        reason: 'ein Fehlgriff stünde sonst für immer da',
      );
    });

    testWidgets('Schließen nimmt nichts zurück', (tester) async {
      await oeffne(
        tester,
        fall(
          verschickt: [
            stufe(DunningStage.first, verschickt: DateTime(2026, 11, 25)),
          ],
        ),
      );

      await tester.tap(find.text('Schließen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(zurueck, isNull);
    });

    testWidgets('sagt, welche Stufe wann ansteht', (tester) async {
      // Zehn Tage nach der verschickten Erinnerung: siehe DunningSchedule.
      await oeffne(
        tester,
        fall(
          verschickt: [
            stufe(DunningStage.reminder, verschickt: DateTime(2026, 11, 22)),
          ],
        ),
      );

      expect(find.text('1. Mahnung steht ab 02.12.2026 an.'), findsOneWidget);
    });

    testWidgets('nach der 2. Mahnung ist in der App Schluss', (tester) async {
      await oeffne(
        tester,
        fall(
          verschickt: [
            stufe(DunningStage.second, verschickt: DateTime(2026, 12, 10)),
          ],
        ),
      );

      expect(find.textContaining('ist ein Mahnverfahren'), findsOneWidget);
      expect(find.textContaining('steht ab'), findsNothing);
    });
  });
}
