import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/dunning_alarms.dart';
import 'package:beebrain/services/dunning_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Die Weckzeiten des Mahnwesens, soweit sie ohne Handy prüfbar sind.
///
/// Was hier steht: welche Weckzeit gesetzt wird, unter welcher Art, auf
/// welchem Meldekanal, mit welchem Titel und Text, und welche Aufrufe Dart
/// dabei an die Kotlin-Seite schickt – in welcher Reihenfolge und mit welchen
/// Namen.
///
/// Was hier NICHT steht und nur am Gerät zu sehen ist: ob Android die
/// Weckzeit über Wochen hält und ob die Meldung „Zahlungen" tatsächlich
/// kommt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final alarme = WarmerAlarms();
  final datenbank = DatabaseService();
  final gerufen = <MethodCall>[];

  /// Die Kotlin-Seite gibt es im Test nicht – also einer, der mitschreibt.
  void kanalErsatz() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      return true;
    });
  }

  /// Eine gestellte Rechnung, fällig [zahlungsziel] Tage nach [datum].
  /// Ohne Angabe ist sie gestellt, also offen. Die Belegnummer ist die
  /// Kennung, außer [nummer] sagt etwas anderes.
  InvoiceModel rechnung(
    String id, {
    required DateTime datum,
    String? nummer,
    String status = 'sent',
    String typ = 'invoice',
    int zahlungsziel = 14,
    double total = 119,
  }) =>
      InvoiceModel(
        id: id,
        invoiceNumber: nummer ?? id,
        companyId: 'firma-1',
        customerId: 'kunde-1',
        date: datum,
        paymentTerms: zahlungsziel,
        taxRate: 7,
        subtotal: total,
        vat: 0,
        total: total,
        status: status,
        documentType: typ,
        createdAt: datum,
      );

  /// Eine verschickte Stufe zu der Rechnung [zu].
  PaymentReminderModel mahnung(
    String id, {
    required String zu,
    required DunningStage stufe,
    required DateTime verschickt,
  }) =>
      PaymentReminderModel(
        id: id,
        invoiceId: zu,
        stage: stufe,
        sentAt: verschickt,
        route: DunningRoute.mail,
        createdAt: verschickt,
      );

  /// Ein offener Fall mit festen Tagen – für die Regeln, die nur den Fall
  /// selbst ansehen.
  DunningCase fall(
    InvoiceModel r, {
    int tage = 12,
    List<PaymentReminderModel> sent = const [],
  }) =>
      DunningCase(invoice: r, daysOverdue: tage, sent: sent);

  setUp(() async {
    gerufen.clear();
    // Im Test läuft kein Android; der Dienst hält sich sonst zurück.
    alarme.available = true;
    kanalErsatz();
    DunningSchedule.useDefaults();
    // Die Datenbank im Speicher steht über alle Tests hinweg: Rechnungen und
    // Mahnungen aus dem vorigen Test kämen beim Laden wieder mit.
    for (final alt in await datenbank.getAllInvoices()) {
      await datenbank.deleteInvoice(alt.id);
    }
    for (final alt in await datenbank.getAllReminders()) {
      await datenbank.deleteReminder(alt.id);
    }
    gerufen.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, null);
    alarme.available = false;
  });

  group('Was die Weckzeit einer Mahnung ansetzt', () {
    test('ohne nächste Stufe wird nichts gesetzt', () async {
      // Nach der 2. Mahnung kommt nichts mehr – also auch kein Termin.
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));
      final ausgeschoepft = fall(r,
          sent: [
            mahnung('m1',
                zu: 'r1',
                stufe: DunningStage.second,
                verschickt: DateTime(2026, 12, 1)),
          ]);

      expect(
          await DunningAlarms()
              .scheduleFor(ausgeschoepft, now: DateTime(2026, 11, 20)),
          isFalse);
      expect(gerufen, isEmpty);
    });

    test('mit Stufe und Termin wird genau eine Weckzeit gesetzt', () async {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));

      final gesetzt = await DunningAlarms()
          .scheduleFor(fall(r), now: DateTime(2026, 11, 20));

      expect(gesetzt, isTrue);
      expect(gerufen.single.method, 'schedule');
    });

    test('die Weckzeit hängt unter der Art „mahnung" an der Rechnung',
        () async {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));

      await DunningAlarms().scheduleFor(fall(r), now: DateTime(2026, 11, 20));

      final argumente = gerufen.single.arguments as Map;
      expect(argumente['bucketId'], 'r1',
          reason: 'die Kennung rechnet Kotlin aus Rechnung und Art');
      expect(argumente['kind'], 'mahnung');
      expect(DunningAlarms.kind, 'mahnung');
    });

    test('der Termin ist der Tag der nächsten Stufe, um Mitternacht',
        () async {
      // Fällig am 15.11.; ohne verschickte Stufe kommt die Erinnerung sieben
      // Tage danach, am 22.11.
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));

      await DunningAlarms().scheduleFor(fall(r), now: DateTime(2026, 11, 20));

      final argumente = gerufen.single.arguments as Map;
      expect(argumente['dueAtMillis'],
          DateTime(2026, 11, 22).millisecondsSinceEpoch);
    });

    test('der Meldekanal ist „Zahlungen", nicht der des Wärmeschranks',
        () async {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));

      await DunningAlarms().scheduleFor(fall(r), now: DateTime(2026, 11, 20));

      final argumente = gerufen.single.arguments as Map;
      expect(AlarmChannel.payments.id, 'zahlungen');
      expect(argumente['channel'], 'zahlungen',
          reason: 'sonst stünde über der Zahlungserinnerung „Wärmeschrank"');
      expect(argumente['channel'], isNot('waermeschrank'));
    });

    test('die Überschrift nennt die Belegnummer', () async {
      final r = rechnung('r1',
          datum: DateTime(2026, 11, 1), nummer: '2026-014');

      await DunningAlarms().scheduleFor(fall(r), now: DateTime(2026, 11, 20));

      final argumente = gerufen.single.arguments as Map;
      expect(argumente['title'], 'Rechnung 2026-014 ist überfällig');
    });

    test('der Text nennt das Fälligkeitsdatum und den nächsten Schritt',
        () async {
      final r = rechnung('r1',
          datum: DateTime(2026, 11, 1), nummer: '2026-014');

      await DunningAlarms().scheduleFor(fall(r), now: DateTime(2026, 11, 20));

      final argumente = gerufen.single.arguments as Map;
      expect(argumente['text'],
          'Fällig war sie am 15.11.2026. Nächster Schritt: Zahlungserinnerung.');
    });

    test('der Text nennt den nächsten Schritt nach einer Erinnerung',
        () async {
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));
      final nachErinnerung = fall(r, sent: [
        mahnung('m1',
            zu: 'r1',
            stufe: DunningStage.reminder,
            verschickt: DateTime(2026, 11, 16)),
      ]);

      await DunningAlarms()
          .scheduleFor(nachErinnerung, now: DateTime(2026, 11, 20));

      final argumente = gerufen.single.arguments as Map;
      expect(argumente['text'], contains('Nächster Schritt: 1. Mahnung.'));
    });

    test('der Text sagt keine Tageszahl', () async {
      // Die Meldung kommt ungenau (Doze); „seit 12 Tagen" wäre am nächsten
      // Morgen falsch. Das Datum stimmt dagegen immer.
      final r = rechnung('r1', datum: DateTime(2026, 11, 1));

      await DunningAlarms().scheduleFor(
        fall(r, tage: 12),
        now: DateTime(2026, 11, 20),
      );

      final argumente = gerufen.single.arguments as Map;
      expect(argumente['text'] as String, isNot(contains('Tagen')));
    });
  });

  group('Was beim Abnehmen geschieht', () {
    test('die Weckzeit der Rechnung wird abgenommen, nur die Art „mahnung"',
        () async {
      await DunningAlarms().cancelFor('r1');

      expect(gerufen.single.method, 'cancel');
      final argumente = gerufen.single.arguments as Map;
      expect(argumente['bucketId'], 'r1');
      expect(argumente['kinds'], ['mahnung'],
          reason: 'die Wärmeschrank-Weckzeiten gehen das nichts an');
    });
  });

  group('Beim Start neu anmelden', () {
    test('ohne Rechnungen gibt es 0 und keine Kanalrufe', () async {
      expect(
          await DunningAlarms().reregister(now: DateTime(2026, 11, 20)), 0);
      expect(gerufen, isEmpty);
    });

    test('jede Rechnung wird zuerst abgenommen, nur überfällige neu gesetzt',
        () async {
      await datenbank.insertInvoice(
          rechnung('r_offen', datum: DateTime(2026, 11, 1)));
      await datenbank.insertInvoice(rechnung('r_bezahlt',
          datum: DateTime(2026, 10, 1), status: 'paid'));
      await datenbank.insertInvoice(
          rechnung('r_frisch', datum: DateTime(2026, 11, 15)));

      final gesetzt = await DunningAlarms()
          .reregister(now: DateTime(2026, 11, 20));

      expect(gesetzt, 1);
      final abgenommen = gerufen
          .where((r) => r.method == 'cancel')
          .map((r) => (r.arguments as Map)['bucketId'])
          .toSet();
      expect(abgenommen, {'r_offen', 'r_bezahlt', 'r_frisch'},
          reason: 'auch die nicht überfälligen: sonst stünde eine alte '
              'Weckzeit weiter');
      final gesetzte = gerufen.where((r) => r.method == 'schedule').toList();
      expect(gesetzte.length, 1);
      expect((gesetzte.single.arguments as Map)['bucketId'], 'r_offen');

      final ersteAbnahme = gerufen.indexWhere((r) =>
          r.method == 'cancel' &&
          (r.arguments as Map)['bucketId'] == 'r_offen');
      final setzen = gerufen.indexWhere((r) => r.method == 'schedule');
      expect(ersteAbnahme, lessThan(setzen),
          reason: 'erst abnehmen, dann setzen – sonst stünden zwei');
    });

    test('eine bezahlte Rechnung bekommt keine Weckzeit, ihre alte wird '
        'abgenommen', () async {
      await datenbank.insertInvoice(rechnung('r1',
          datum: DateTime(2026, 11, 1), status: 'paid'));

      expect(
          await DunningAlarms().reregister(now: DateTime(2026, 11, 20)), 0);

      expect(gerufen.map((r) => r.method), ['cancel']);
      expect((gerufen.single.arguments as Map)['bucketId'], 'r1');
    });

    test('ein Angebot wird übergangen – weder abgenommen noch gesetzt',
        () async {
      // Ein Angebot hat kein Zahlungsziel; es darf nie eine Mahnung wecken.
      await datenbank.insertInvoice(rechnung('a1',
          datum: DateTime(2025, 1, 1), typ: 'quote'));

      expect(
          await DunningAlarms().reregister(now: DateTime(2026, 11, 20)), 0);
      expect(gerufen, isEmpty);
    });

    test('die Rückgabe zählt nur die gesetzten Weckzeiten', () async {
      // Beide überfällig. Bei r_alt ist die Erinnerung vom 1.11. schon
      // vorbei (fällig wäre der 11.11.) – dort steht keine Weckzeit mehr.
      await datenbank.insertInvoice(
          rechnung('r_neu', datum: DateTime(2026, 11, 1)));
      await datenbank.insertInvoice(
          rechnung('r_alt', datum: DateTime(2026, 11, 1)));
      await datenbank.insertReminder(mahnung('m1',
          zu: 'r_alt',
          stufe: DunningStage.reminder,
          verschickt: DateTime(2026, 11, 1)));

      final gesetzt = await DunningAlarms()
          .reregister(now: DateTime(2026, 11, 20));

      expect(gesetzt, 1);
      expect(gerufen.where((r) => r.method == 'cancel').length, 2,
          reason: 'jede Rechnung wird abgenommen, auch die ohne Weckzeit');
    });
  });
}
