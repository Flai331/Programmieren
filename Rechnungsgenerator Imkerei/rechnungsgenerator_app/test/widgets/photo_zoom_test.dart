import 'dart:convert';
import 'dart:io';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/hive_action_edit_screen.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/screens/purchase_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/photo_storage.dart';
import 'package:beebrain/widgets/photo_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die drei letzten Stellen, an denen ein Bild nur als Daumennagel stand:
/// das Etikett am Eimer, die Bilder an einer Maßnahme und der Beleg am
/// Einkauf.
///
/// Ein Etikett, das man auf 160 Punkten Höhe nicht lesen kann, ist kein
/// Beleg – und am Eimer war das Antippen bis Build 115 mit *Ersetzen*
/// belegt: Wer hinsehen wollte, bekam die Kamera.
///
/// Der Bildbetrachter selbst steht in `photo_viewer_test`. Hier steht nur,
/// dass man von diesen drei Stellen aus hinkommt – und dass das Ersetzen
/// und das Wegnehmen dabei erreichbar bleiben.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();
  late Directory tempOrdner;

  /// Ein gültiges PNG von 1 × 1 Punkt. `Image.file` liest wirklich, was
  /// dasteht: Eine erfundene Datei gäbe nur den Fehlerbaustein.
  final einPunkt = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGP4DwAB'
    'AQEAX+ymjgAAAABJRU5ErkJggg==',
  );

  setUp(() async {
    tempOrdner = await Directory.systemTemp.createTemp('beebrain_fotos');
    PhotoStorage.baseForTests = tempOrdner;
  });

  tearDown(() async {
    PhotoStorage.baseForTests = null;
    if (await tempOrdner.exists()) {
      await tempOrdner.delete(recursive: true);
    }
  });

  /// Legt ein Bild in der Foto-Ablage ab und liefert seinen Dateinamen –
  /// genau das, was in der Datenbank steht.
  Future<String> einBildAblegen(String name) async {
    final ordner = Directory(p.join(tempOrdner.path, 'hive_photos'));
    await ordner.create(recursive: true);
    await File(p.join(ordner.path, name)).writeAsBytes(einPunkt);
    return name;
  }

  Future<Database> grundaufbau(int version) async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: version),
    );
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
    return db;
  }

  /// Wartet, bis etwas da ist – und lässt danach die Animation auslaufen.
  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Antippen und der Seite Zeit lassen, sich aufzubauen.
  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.tap(was);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> aufDieSeite(WidgetTester tester, Widget seite) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 2400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Vorher')),
      ),
    );
    schluessel.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => seite),
    );
  }

  group('Das Etikett am Eimer', () {
    Future<void> eimerMitEtikett(WidgetTester tester) async {
      await tester.runAsync(() async {
        await grundaufbau(44);
        final name = await einBildAblegen('etikett.png');
        await datenbank.insertHoneyBucket(
          HoneyBucketModel(
            id: 'b1',
            code: 'SO-26-042',
            number: 42,
            variety: HoneyVarieties.summer,
            harvestDate: DateTime(2026, 7, 14),
            bucketSizeKg: 25,
            filledKg: 25,
            state: HoneyStates.readyToBottle,
            labelPhoto: name,
            createdAt: DateTime(2026, 7, 14, 18),
          ),
        );
      });
      await aufDieSeite(tester, const HoneyBucketScreen(bucketId: 'b1'));
      // Gewartet wird auf das Bild selbst und nicht auf die Überschrift:
      // Die steht schon da, während die Datei noch gesucht wird, und an
      // ihrer Stelle dreht sich dann ein Rädchen.
      await wartenAuf(
        tester,
        find.byType(Image),
        warum: 'das Etikett',
      );
    }

    testWidgets('antippen macht es groß auf', (tester) async {
      await eimerMitEtikett(tester);

      await tippen(tester, find.byType(Image).first);
      await wartenAuf(
        tester,
        find.byType(PhotoViewer),
        warum: 'der Bildbetrachter',
      );

      expect(
        find.widgetWithText(AppBar, 'Etikett'),
        findsOneWidget,
        reason: 'oben steht, was man ansieht',
      );
    });

    testWidgets('das Ersetzen steht als eigener Knopf darunter', (
      tester,
    ) async {
      await eimerMitEtikett(tester);

      expect(
        find.widgetWithText(TextButton, 'Anderes Foto'),
        findsOneWidget,
        reason: 'sonst käme man nach dem Umstellen nie mehr an die Kamera',
      );
      expect(
        find.text('Etikett fotografieren'),
        findsNothing,
        reason: 'der Knopf steht nur, solange gar kein Bild da ist',
      );
    });

    testWidgets('ohne Bild steht nur der Weg zur Kamera', (tester) async {
      await tester.runAsync(() async {
        await grundaufbau(44);
        await datenbank.insertHoneyBucket(
          HoneyBucketModel(
            id: 'b2',
            code: 'RA-26-041',
            number: 41,
            variety: HoneyVarieties.rape,
            harvestDate: DateTime(2026, 5, 2),
            filledKg: 25,
            state: HoneyStates.readyToBottle,
            createdAt: DateTime(2026, 5, 2),
          ),
        );
      });
      await aufDieSeite(tester, const HoneyBucketScreen(bucketId: 'b2'));
      await wartenAuf(tester, find.text('Etikett fotografieren'));

      expect(
        find.widgetWithText(TextButton, 'Anderes Foto'),
        findsNothing,
        reason: 'ein anderes Foto als welches?',
      );
    });
  });

  group('Die Bilder an einer Maßnahme', () {
    Future<void> massnahmeMitBildern(WidgetTester tester) async {
      await tester.runAsync(() async {
        await grundaufbau(44);
        await datenbank.insertHive(
          HiveModel(
            id: 'volk-1',
            number: 1,
            name: 'Volk 1',
            qrId: 'qr-volk-1',
            location: 'Hausstand',
            createdAt: DateTime(2026, 3, 1),
          ),
        );
        final eins = await einBildAblegen('wabe1.png');
        final zwei = await einBildAblegen('wabe2.png');
        await datenbank.insertHiveAction(
          HiveActionModel(
            id: 'm1',
            hiveId: 'volk-1',
            type: HiveActionTypes.inspection,
            date: DateTime(2026, 5, 20),
            photoPaths: [eins, zwei],
            createdAt: DateTime(2026, 5, 20),
          ),
        );
      });
      await aufDieSeite(
        tester,
        const HiveActionEditScreen(
          hiveId: 'volk-1',
          hiveLabel: 'Volk 1',
          actionId: 'm1',
        ),
      );
      await wartenAuf(
        tester,
        find.byType(Image),
        warum: 'die zwei Daumennägel',
      );
    }

    testWidgets('antippen macht das angetippte groß auf', (tester) async {
      await massnahmeMitBildern(tester);

      await tippen(tester, find.byType(Image).last);
      await wartenAuf(
        tester,
        find.byType(PhotoViewer),
        warum: 'der Bildbetrachter',
      );

      expect(
        find.text('Bild 2 von 2'),
        findsOneWidget,
        reason: 'aufgemacht wird das angetippte, nicht immer das erste',
      );
    });

    testWidgets('das Kreuz nimmt weiterhin weg', (tester) async {
      await massnahmeMitBildern(tester);

      await tippen(tester, find.byIcon(Icons.close).first);

      expect(
        find.byType(PhotoViewer),
        findsNothing,
        reason: 'das Kreuz liegt über dem Bild und greift zuerst',
      );
      await wartenAuf(
        tester,
        find.byType(Image),
        warum: 'das verbliebene Bild',
      );
      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('Der Beleg am Einkauf', () {
    testWidgets('antippen macht ihn groß auf', (tester) async {
      await tester.runAsync(() async {
        await grundaufbau(44);
        final name = await einBildAblegen('beleg.png');
        await datenbank.insertPurchase(
          PurchaseModel(
            id: 'e1',
            supplier: 'Imkershop Nord',
            date: DateTime(2026, 3, 2),
            totalGross: 99.45,
            receiptPhoto: name,
            createdAt: DateTime(2026, 3, 2, 9),
          ),
        );
      });
      await aufDieSeite(tester, const PurchaseEditScreen(purchaseId: 'e1'));
      await wartenAuf(
        tester,
        find.byType(Image),
        warum: 'der Beleg',
      );

      await tippen(tester, find.byType(Image).first);
      await wartenAuf(
        tester,
        find.byType(PhotoViewer),
        warum: 'der Bildbetrachter',
      );

      expect(
        find.widgetWithText(AppBar, 'Beleg'),
        findsOneWidget,
        reason: 'oben steht, was man ansieht',
      );
    });
  });
}
