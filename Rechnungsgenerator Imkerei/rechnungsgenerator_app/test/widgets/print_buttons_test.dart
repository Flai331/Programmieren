
import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/screens/letter_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/pdf_label_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:beebrain/utils/label_sharing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Drucken, wo bis Build 41 nur „Teilen" stand.
///
/// Das Etikett am Eimer hatte einen Knopf, der „Etikett drucken" hieß und
/// den Teilen-Dialog aufmachte: Wer drucken wollte, musste den Bogen erst
/// in eine andere App geben. Hier steht, dass der Weg zum Drucker jetzt
/// wirklich zum Drucker geht — und dass der Weg zum Teilen daneben
/// bleibt.
///
/// Gedruckt wird unter Android über den Druck-Dialog des Systems. Den gibt
/// es im Test nicht, also antwortet hier ein gefälschter Kanal
/// (`net.nfet.printing`) an seiner Stelle und schreibt mit, was ihm
/// aufgetragen wurde. Dass er antworten **muss**, ist kein Beiwerk:
/// `Printing.layoutPdf` wartet auf die Rückmeldung „fertig" des Systems
/// und kommt ohne sie nie zurück.
void main() {
  // Vor allem anderen: Der gefälschte Kanal hängt am Messenger der
  // Bindung, und den gibt es erst, wenn sie steht.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const kanal = 'net.nfet.printing';
  const codec = StandardMethodCodec();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Die Namen der Druckaufträge, in der Reihenfolge, in der sie kamen.
  late List<String> auftraege;

  /// Was der Drucker zu sehen bekäme, wenn er nach dem Bogen fragt.
  Future<Uint8List> bogenAbholen(int job) async {
    final antwort = await messenger.handlePlatformMessage(
        kanal,
        codec.encodeMethodCall(MethodCall('onLayout', {
          'job': job,
          'width': 595.0,
          'height': 842.0,
          'marginLeft': 0.0,
          'marginTop': 0.0,
          'marginRight': 0.0,
          'marginBottom': 0.0,
        })),
        null);
    return codec.decodeEnvelope(antwort!) as Uint8List;
  }

  setUp(() {
    auftraege = [];
    messenger.setMockMethodCallHandler(const MethodChannel(kanal),
        (call) async {
      if (call.method != 'printPdf') return null;
      final args = call.arguments as Map;
      auftraege.add(args['name'] as String);
      // Das System meldet „fertig" zurück. Ohne diese Zeile hängt jeder
      // Test an layoutPdf, und zwar ohne Fehlermeldung.
      await messenger.handlePlatformMessage(
          kanal,
          codec.encodeMethodCall(MethodCall('onCompleted', {
            'job': args['job'],
            'completed': true,
          })),
          null);
      return 1;
    });
  });

  tearDown(() =>
      messenger.setMockMethodCallHandler(const MethodChannel(kanal), null));

  test('printLabels gibt dem Drucker einen Etikettenbogen', () async {
    Uint8List? bogen;
    messenger.setMockMethodCallHandler(const MethodChannel(kanal),
        (call) async {
      if (call.method != 'printPdf') return null;
      final args = call.arguments as Map;
      auftraege.add(args['name'] as String);
      bogen = await bogenAbholen(args['job'] as int);
      await messenger.handlePlatformMessage(
          kanal,
          codec.encodeMethodCall(MethodCall('onCompleted', {
            'job': args['job'],
            'completed': true,
          })),
          null);
      return 1;
    });

    await printLabels(
      [LabelSpec.forPlace('Keller', 'ORT-1')],
      dateiname: 'Etiketten_Test',
    );

    expect(auftraege, ['Etiketten_Test'],
        reason: 'der Name steht im Druck-Dialog und an der Datei, wenn der '
            'Imker dort „Als PDF speichern" wählt');
    expect(String.fromCharCodes(bogen!.take(5)), '%PDF-');
  });

  group('Am Eimer', () {
    final datenbank = DatabaseService();
    final einstellungen = PersonalizationService();
    final schluessel = GlobalKey<NavigatorState>();

    Future<void> seede() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 20));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        einstellungen.databaseOverride = null;
        einstellungen.resetForTests();
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      einstellungen.databaseOverride = db;
      await einstellungen.load();

      await datenbank.insertHoneyBucket(HoneyBucketModel(
        id: 'b1',
        code: 'SO-26-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14, 18),
      ));
    }

    Future<void> wartenAuf(WidgetTester tester, Finder finder,
        {String? warum}) async {
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
        if (finder.evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 400));
          return;
        }
      }
      fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
    }

    Future<void> oeffne(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 3000);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Honiglager')),
      ));
      schluessel.currentState!.push(MaterialPageRoute(
        builder: (_) => const HoneyBucketScreen(bucketId: 'b1'),
      ));
      await wartenAuf(tester, find.text('Etikett drucken'),
          warum: 'der Knopf am QR-Code');
    }

    testWidgets('stehen beide Wege: drucken und teilen', (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      expect(find.text('Etikett drucken'), findsOneWidget);
      expect(find.text('Teilen'), findsOneWidget,
          reason: 'der Weg in eine andere App bleibt daneben');
      expect(find.byIcon(Icons.print_outlined), findsOneWidget);
    });

    testWidgets('„Etikett drucken" geht zum Drucker, nicht in den '
        'Teilen-Dialog', (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      expect(auftraege, isEmpty, reason: 'ungefragt wird nichts gedruckt');

      await tester.ensureVisible(find.text('Etikett drucken'));
      await tester.pump();
      await tester.tap(find.text('Etikett drucken'));
      for (var i = 0; i < 60 && auftraege.isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(auftraege, ['Etikett_SO-26-042'],
          reason: 'der Code des Eimers steht im Namen des Auftrags');
    });
  });

  group('Im Brief', () {
    final datenbank = DatabaseService();
    final schluessel = GlobalKey<NavigatorState>();

    /// Eine Firma, mehr braucht ein neuer Brief nicht.
    ///
    /// Ein **gespeicherter** Brief wäre hier der naheliegende Fall, geht
    /// aber nicht: `LetterModel.toMap` legt `show_fold_marks` als
    /// Dart-`bool` in die Datenbank, und das nimmt sqflite nicht an. Das
    /// ist ein eigener Fehler an einer eigenen Stelle; zum Drucken-Knopf
    /// gehört er nicht, und er wird hier nicht mitgeflickt.
    Future<Database> seede() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 20));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;

      await db.insert('companies', {
        'id': 'firma-1',
        'name': 'Imkerei Otte',
        'email': 'post@example.org',
        'street': 'Dorfstraße 1',
        'city': 'Beispieldorf',
        'zipcode': '12345',
        'phone': '0123 456',
        'created_at': DateTime(2026, 1, 1).toIso8601String(),
      });
      return db;
    }

    testWidgets('steht „Drucken" neben „PDF & Senden" — und der Ausdruck '
        'speichert nichts', (tester) async {
      await tester.runAsync(seede);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1200, 3000);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Briefe')),
      ));
      schluessel.currentState!.push(MaterialPageRoute(
        builder: (_) => const LetterEditScreen(),
      ));
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byTooltip('Drucken').evaluate().isNotEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byTooltip('Drucken'), findsOneWidget);
      expect(find.text('PDF & Senden'), findsOneWidget,
          reason: 'der Weg in eine andere App bleibt daneben');

      await tester.tap(find.byTooltip('Drucken'));
      for (var i = 0; i < 80 && auftraege.isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
      }

      final heute =
          AppUtils.formatDate(DateTime.now()).replaceAll('.', '-');
      expect(auftraege, ['Brief_$heute'],
          reason: 'das Datum des Briefs steht im Namen des Auftrags');
      // Drucken ist nicht speichern: Wer einen Entwurf zum Gegenlesen
      // ausdruckt, legt damit noch keinen Brief ab.
      final briefe =
          await tester.runAsync(() => datenbank.getAllLetters());
      expect(briefe, isEmpty);
    });
  });
}
