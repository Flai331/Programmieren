import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/design_customizer_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Logo und Kopfbild wieder abnehmen.
///
/// Hochladen ging seit Build 19, abnehmen nicht: Ein falsch zugeschnittenes
/// Logo blieb auf jedem Beleg stehen, bis ein anderes darüber kam. Geprüft
/// wird, dass **nur** das abgenommene Bild verschwindet — das zweite steht
/// weiter da — und dass die Bilddatei selbst bleibt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  late Database db;

  Future<void> saee() async {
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

    await datenbank.insertCompany(
      CompanyModel(
        id: 'firma-1',
        name: 'Imkerei zur Probe',
        email: 'probe@example.org',
        street: 'Musterweg 1',
        city: 'Musterdorf',
        zipcode: '12345',
        phone: '0123 456789',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    await datenbank.insertDesignSettings(
      DesignSettingsModel(
        id: 'design-1',
        companyId: 'firma-1',
        logoUrl: '/bilder/logo.png',
        topHeaderUrl: '/bilder/kopf.png',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(saee);
    await tester.pumpWidget(
      const MaterialApp(home: DesignCustomizerScreen(companyId: 'firma-1')),
    );
  }

  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> durchlaufen(WidgetTester tester, [int runden = 40]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Der Knopf „Abnehmen" neben dem Haken — der im Blatt heißt genauso.
  Finder knopfNeben(String haken) =>
      find.ancestor(of: find.text(haken), matching: find.byType(Row));

  Future<Map<String, Object?>> gespeichert(WidgetTester tester) async {
    late Map<String, Object?> zeile;
    await tester.runAsync(() async {
      zeile = (await db.query('design_settings')).single;
    });
    return zeile;
  }

  testWidgets('das Logo abnehmen lässt das Kopfbild stehen', (tester) async {
    await oeffne(tester);
    await wartenAuf(
      tester,
      find.text('✓ Logo hochgeladen'),
      warum: 'der geladene Design-Bildschirm',
    );

    await tippe(
      tester,
      find.descendant(
        of: knopfNeben('✓ Logo hochgeladen'),
        matching: find.widgetWithText(TextButton, 'Abnehmen'),
      ),
    );

    expect(find.text('Logo abnehmen?'), findsOneWidget);
    expect(
      find.textContaining('Die Bilddatei bleibt auf dem Gerät'),
      findsOneWidget,
      reason:
          'die Datei kann in einer Vorlage stehen – nur der Verweis geht '
          'weg',
    );

    await tippe(tester, find.widgetWithText(TextButton, 'Abnehmen').last);
    await durchlaufen(tester);

    final zeile = await gespeichert(tester);
    expect(zeile['logo_url'], isNull);
    expect(
      zeile['top_header_url'],
      '/bilder/kopf.png',
      reason: 'das Kopfbild war nicht gemeint',
    );
    expect(find.text('✓ Logo hochgeladen'), findsNothing);
    expect(find.text('✓ Header-Bild hochgeladen'), findsOneWidget);
  });

  testWidgets('das Kopfbild abnehmen lässt das Logo stehen', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('✓ Header-Bild hochgeladen'));

    await tippe(
      tester,
      find.descendant(
        of: knopfNeben('✓ Header-Bild hochgeladen'),
        matching: find.widgetWithText(TextButton, 'Abnehmen'),
      ),
    );
    expect(find.text('Header-Bild abnehmen?'), findsOneWidget);

    await tippe(tester, find.widgetWithText(TextButton, 'Abnehmen').last);
    await durchlaufen(tester);

    final zeile = await gespeichert(tester);
    expect(zeile['top_header_url'], isNull);
    expect(zeile['logo_url'], '/bilder/logo.png');
  });

  testWidgets('Abbrechen lässt beide Bilder stehen', (tester) async {
    await oeffne(tester);
    await wartenAuf(tester, find.text('✓ Logo hochgeladen'));

    await tippe(
      tester,
      find.descendant(
        of: knopfNeben('✓ Logo hochgeladen'),
        matching: find.widgetWithText(TextButton, 'Abnehmen'),
      ),
    );
    await tippe(tester, find.widgetWithText(TextButton, 'Abbrechen'));
    await durchlaufen(tester, 10);

    final zeile = await gespeichert(tester);
    expect(zeile['logo_url'], '/bilder/logo.png');
    expect(zeile['top_header_url'], '/bilder/kopf.png');
  });

  testWidgets('ohne Bild steht kein Abnehmen-Knopf da', (tester) async {
    // Ein Knopf, der nichts abnehmen kann, ist ein falsches Versprechen.
    await oeffne(tester);
    await wartenAuf(tester, find.text('✓ Logo hochgeladen'));

    await tippe(
      tester,
      find.descendant(
        of: knopfNeben('✓ Logo hochgeladen'),
        matching: find.widgetWithText(TextButton, 'Abnehmen'),
      ),
    );
    await tippe(tester, find.widgetWithText(TextButton, 'Abnehmen').last);
    await durchlaufen(tester);

    await tippe(
      tester,
      find.descendant(
        of: knopfNeben('✓ Header-Bild hochgeladen'),
        matching: find.widgetWithText(TextButton, 'Abnehmen'),
      ),
    );
    await tippe(tester, find.widgetWithText(TextButton, 'Abnehmen').last);
    await durchlaufen(tester);

    expect(find.text('Abnehmen'), findsNothing);
  });
}
