// Dieser Test braucht die Testhaken der Datenbank und des Vorlagendienstes.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';

import 'package:beebrain/models/company_model.dart';
import 'package:beebrain/models/design_settings_model.dart';
import 'package:beebrain/models/design_template_model.dart';
import 'package:beebrain/screens/templates_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/design_template_service.dart';
import 'package:beebrain/widgets/invoice_layout_canvas.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Vorlagen-Bildschirm und der Entwurfsbogen (`InvoiceLayoutCanvas`).
///
/// Mit dem Vorlagen-Bildschirm legt der Imker fest, wie seine Rechnungen
/// aussehen: eine eingebaute DIN-5008-Vorlage anwenden, eigene Vorlagen
/// speichern, anwenden und löschen. Geprüft wird, was er sieht und tippt, und
/// was davon in der Datenbank beziehungsweise in der Vorlagen-Datei landet.
/// Am Entwurfsbogen geprüft wird, was beim Tippen, Verschieben und Ändern der
/// Größe eines Elements gilt, und wie ein gespeichertes Layout wieder gelesen
/// wird.
///
/// Was hier **nicht** geprüft wird:
/// * Das Drucken des Belegs (PDF). Das läuft im Prüfumfeld nicht; es gehört
///   an das Gerät.
/// * Der Entwurfsbogen im Gestaltungsbildschirm (`DesignCustomizerScreen`).
///   Er braucht eine ganze Firma mit Logo, Bildern und Schriften; der
///   Sprung dorthin wird nur geprüft, soweit er ohne Firma abbricht.
/// * Das Aussehen der Beschriftung über einem gewählten Element (sie steht
///   18 Punkte über dem Rand und wird vom Bildschirm abgeschnitten, wenn das
///   Element ganz oben liegt). Geprüft wird nur, dass sie erscheint.
/// * Der Dateipfad auf dem Gerät. Die Vorlagen-Datei liegt in einem
///   Testordner (`DesignTemplateService.baseForTests`).
///
/// **Alles, was die Platte oder die Datenbank anfasst, läuft in
/// [WidgetTester.runAsync].** Im Testkörper steht die Uhr still. Gewartet
/// wird mit Polling (`wartenBis`), nie mit festen Wartezeiten.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  const firmaId = 'firma-1';

  /// Pollt, bis [fertig] wahr ist. Nie feste Wartezeiten.
  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() fertig, {
    required String warum,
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
    fail('nicht erreicht: $warum');
  }

  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    required String warum,
  }) => wartenBis(tester, () => finder.evaluate().isNotEmpty, warum: warum);

  Future<void> wartenBisWeg(
    WidgetTester tester,
    Finder finder, {
    required String warum,
  }) => wartenBis(tester, () => finder.evaluate().isEmpty, warum: warum);

  /// Die Bildschirmgröße, die der Vorlagen-Bildschirm braucht, mit Rücksetzung.
  void grosserBildschirm(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1000, 2400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  /// Eine Vorlage mit Testwerten; was nicht angegeben ist, bleibt bei der
  /// Vorgabe des Modells.
  DesignTemplateModel vorlage({
    required String id,
    required String name,
    String tableHeaderColor = '#123456',
    String? logoUrl,
    String? topHeaderUrl,
    String? layoutJson,
  }) => DesignTemplateModel(
    id: id,
    name: name,
    tableHeaderColor: tableHeaderColor,
    headerTextColor: '#ffffff',
    headerTextSize: 14,
    logoUrl: logoUrl,
    topHeaderUrl: topHeaderUrl,
    layoutJson: layoutJson,
    createdAt: DateTime(2026, 5, 1),
  );

  /// Die Einstellungen der Firma, wie sie vor dem Anwenden stehen.
  DesignSettingsModel eigeneEinstellungen() => DesignSettingsModel(
    id: 'design-1',
    companyId: firmaId,
    tableHeaderColor: '#e0a526',
    headerTextColor: '#111111',
    headerTextSize: 14,
    logoUrl: 'logo.png',
    topHeaderUrl: 'kopf.png',
    layoutJson: '{"logo":{"x":1,"y":2,"w":3,"h":4,"fh":false,"fv":false}}',
    createdAt: DateTime(2026, 3, 1),
  );

  /// Öffnet den Vorlagen-Bildschirm mit frischer Datenbank und frischem
  /// Vorlagen-Ordner. [vorlagen] landen in der Datei, [firma] legt die Firma
  /// an, [einstellungen] die Design-Einstellungen dazu.
  Future<Database> starten(
    WidgetTester tester, {
    List<DesignTemplateModel> vorlagen = const [],
    bool firma = true,
    DesignSettingsModel? einstellungen,
  }) async {
    grosserBildschirm(tester);

    final ordner = Directory.systemTemp.createTempSync('vorlagen_bildschirm');
    DesignTemplateService.baseForTests = ordner;
    addTearDown(() {
      DesignTemplateService.baseForTests = null;
      if (ordner.existsSync()) ordner.deleteSync(recursive: true);
    });
    if (vorlagen.isNotEmpty) {
      File('${ordner.path}/design_templates.json')
          .writeAsStringSync(DesignTemplateModel.listToJson(vorlagen));
    }

    late Database db;
    await tester.runAsync(() async {
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1),
      );
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      if (firma) {
        await datenbank.insertCompany(
          CompanyModel(
            id: firmaId,
            name: 'Imkerei Otte',
            email: '',
            street: 'Weg 1',
            city: 'Dorf',
            zipcode: '12345',
            phone: '',
            createdAt: DateTime(2026, 1, 1),
          ),
        );
      }
      if (einstellungen != null) {
        await datenbank.insertDesignSettings(einstellungen);
      }
    });
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: TemplatesScreen()));
      await tester.pump();
    });
    await wartenBisWeg(
      tester,
      find.byType(CircularProgressIndicator),
      warum: 'der Ladekreis verschwindet',
    );
    return db;
  }

  /// Die Design-Einstellungen der Firma, roh aus der Datenbank.
  Future<DesignSettingsModel?> einstellungenAus(WidgetTester tester) =>
      tester.runAsync<DesignSettingsModel?>(() => datenbank.getDesignSettings(firmaId));

  /// Die gespeicherten Vorlagen, roh aus der Datei.
  Future<List<DesignTemplateModel>> vorlagenAus(WidgetTester tester) async =>
      (await tester.runAsync(() => DesignTemplateService().loadAll()))!;

  /// Ein Dialog öffnet sich; die Animation ist danach abgespielt.
  Future<void> dialogBestaetigen(WidgetTester tester, String knopf) async {
    await tester.tap(find.widgetWithText(ElevatedButton, knopf));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> dialogAbbrechen(WidgetTester tester) async {
    await tester.tap(find.text('Abbrechen'));
    await tester.pump(const Duration(milliseconds: 300));
  }

  group('Vorlagen-Bildschirm: Aufbau', () {
    testWidgets(
      'zeigt zuerst den Ladekreis, bevor die Vorlagen gelesen sind',
      (tester) async {
        grosserBildschirm(tester);
        DesignTemplateService.baseForTests = Directory.systemTemp
            .createTempSync('vorlagen_laden');
        addTearDown(() {
          DesignTemplateService.baseForTests = null;
        });

        await tester.pumpWidget(const MaterialApp(home: TemplatesScreen()));

        expect(
          find.byType(CircularProgressIndicator),
          findsOneWidget,
          reason: 'Solange das Lesen läuft, darf der Bildschirm nicht leer '
              'aussehen und keine Karten zeigen, die noch nicht stimmen.',
        );
      },
    );

    testWidgets(
      'zeigt DIN-Karte, eigene Karte und den Speicherknopf ohne gespeicherte Vorlagen',
      (tester) async {
        await starten(tester);

        expect(find.text('DIN 5008 Standard'), findsOneWidget);
        expect(find.text('Eigene Vorlage erstellen'), findsOneWidget);
        expect(find.text('Aktuelles Design speichern'), findsOneWidget);
        expect(
          find.text('Gespeicherte Vorlagen'),
          findsNothing,
          reason: 'Die Überschrift gibt es nur, wenn es Vorlagen gibt; '
              'eine leere Überschrift würde nur verwirren.',
        );
      },
    );

    testWidgets(
      'listet gespeicherte Vorlagen mit Farbe und Hinweisen auf Logo und Kopfbild',
      (tester) async {
        await starten(
          tester,
          vorlagen: [
            vorlage(
              id: 'v1',
              name: 'Sommer',
              tableHeaderColor: '#fda085',
              logoUrl: 'logo.png',
              topHeaderUrl: 'kopf.png',
            ),
            vorlage(id: 'v2', name: 'Winter', tableHeaderColor: '#123456'),
          ],
        );

        expect(find.text('Gespeicherte Vorlagen'), findsOneWidget);
        expect(find.text('Sommer'), findsOneWidget);
        expect(find.text('Winter'), findsOneWidget);
        expect(
          find.textContaining('• Logo'),
          findsOneWidget,
          reason: 'Nur die Vorlage mit Logo nennt das Logo.',
        );
        expect(find.textContaining('• Header-Bild'), findsOneWidget);
        expect(
          find.textContaining('Tabelle: #fda085'),
          findsOneWidget,
          reason: 'Die Tabellenfarbe steht in Hex da, damit man sie erkennt.',
        );
      },
    );

    testWidgets('ungültige Tabellenfarbe wird grau statt zu brechen', (
      tester,
    ) async {
      await starten(
        tester,
        vorlagen: [vorlage(id: 'v1', name: 'Kaputt', tableHeaderColor: 'xyz')],
      );

      final kreis = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(
        kreis.backgroundColor,
        Colors.grey,
        reason: 'Eine Farbe, die sich nicht lesen lässt, darf den Bildschirm '
            'nicht abstürzen lassen; grau zeigt nur, dass die Farbe fehlt.',
      );
    });
  });

  group('DIN-5008-Standard anwenden', () {
    testWidgets('Abbrechen lässt die Einstellungen unverändert', (tester) async {
      await starten(tester, einstellungen: eigeneEinstellungen());

      await tester.tap(find.text('Anwenden').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('DIN 5008 Standard anwenden?'), findsOneWidget);
      await dialogAbbrechen(tester);
      await tester.pump(const Duration(milliseconds: 300));

      final stand = await einstellungenAus(tester);
      expect(stand!.tableHeaderColor, '#e0a526');
      expect(stand.logoUrl, 'logo.png');
    });

    testWidgets(
      'OK setzt Tabellenkopf, Schrift, Logo und Layout auf den Standard zurück',
      (tester) async {
        await starten(tester, einstellungen: eigeneEinstellungen());

        await tester.tap(find.text('Anwenden').first);
        await tester.pump(const Duration(milliseconds: 300));
        await dialogBestaetigen(tester, 'OK');
        await wartenAuf(
          tester,
          find.text('✓ „DIN 5008 Standard“ angewendet'),
          warum: 'die Bestätigung erscheint',
        );

        final stand = await einstellungenAus(tester);
        expect(stand!.tableHeaderColor, '#000000');
        expect(stand.headerTextColor, '#000000');
        expect(stand.headerTextSize, 20);
        expect(
          stand.logoUrl,
          isNull,
          reason: 'Die DIN-Vorlage hat kein Logo, also darf keins übrig bleiben.',
        );
        expect(stand.topHeaderUrl, isNull);
        expect(
          stand.layoutJson,
          isNull,
          reason: 'Ohne gespeichertes Layout nimmt der Entwurf die Standardlage.',
        );
      },
    );

    testWidgets('behält Kennung und Erstelldatum der bestehenden Einstellungen', (
      tester,
    ) async {
      await starten(tester, einstellungen: eigeneEinstellungen());

      await tester.tap(find.text('Anwenden').first);
      await tester.pump(const Duration(milliseconds: 300));
      await dialogBestaetigen(tester, 'OK');
      await wartenAuf(
        tester,
        find.text('✓ „DIN 5008 Standard“ angewendet'),
        warum: 'die Bestätigung erscheint',
      );

      final stand = await einstellungenAus(tester);
      expect(
        stand!.id,
        'design-1',
        reason: 'Die Einstellungen werden ersetzt, nicht neu angelegt; sonst '
            'gäbe es zwei Zeilen für dieselbe Firma.',
      );
      expect(stand.createdAt, DateTime(2026, 3, 1));
      expect(stand.updatedAt, isNotNull);
    });

    testWidgets('legt Einstellungen an, wenn noch keine da sind', (tester) async {
      await starten(tester);

      await tester.tap(find.text('Anwenden').first);
      await tester.pump(const Duration(milliseconds: 300));
      await dialogBestaetigen(tester, 'OK');
      await wartenAuf(
        tester,
        find.text('✓ „DIN 5008 Standard“ angewendet'),
        warum: 'die Bestätigung erscheint',
      );

      final stand = await einstellungenAus(tester);
      expect(stand, isNotNull);
      expect(stand!.companyId, firmaId);
      expect(stand.tableHeaderColor, '#000000');
    });

    testWidgets('ohne Firma gibt es einen Hinweis und keine Änderung', (
      tester,
    ) async {
      await starten(tester, firma: false);

      await tester.tap(find.text('Anwenden').first);
      await tester.pump(const Duration(milliseconds: 300));
      await dialogBestaetigen(tester, 'OK');
      await wartenAuf(
        tester,
        find.text('Kein Unternehmen gefunden.'),
        warum: 'der Hinweis erscheint',
      );

      expect(await einstellungenAus(tester), isNull);
    });
  });

  group('Gespeicherte Vorlage anwenden und löschen', () {
    final sommer = vorlage(
      id: 'v1',
      name: 'Sommer',
      tableHeaderColor: '#fda085',
      logoUrl: 'sommer-logo.png',
      topHeaderUrl: 'sommer-kopf.png',
      layoutJson: '{"logo":{"x":5,"y":6,"w":7,"h":8,"fh":true,"fv":false}}',
    );

    testWidgets('Anwenden fragt mit dem Namen und übernimmt alle Werte', (
      tester,
    ) async {
      await starten(
        tester,
        vorlagen: [sommer],
        einstellungen: eigeneEinstellungen(),
      );

      await tester.tap(find.byTooltip('Anwenden'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('„Sommer“ anwenden?'),
        findsOneWidget,
        reason: 'Der Name steht im Titel, damit man nicht die falsche '
            'Vorlage überschreibt.',
      );
      await dialogBestaetigen(tester, 'OK');
      await wartenAuf(
        tester,
        find.text('✓ „Sommer“ angewendet'),
        warum: 'die Bestätigung erscheint',
      );

      final stand = await einstellungenAus(tester);
      expect(stand!.id, 'design-1');
      expect(stand.tableHeaderColor, '#fda085');
      expect(stand.logoUrl, 'sommer-logo.png');
      expect(stand.topHeaderUrl, 'sommer-kopf.png');
      expect(stand.layoutJson, sommer.layoutJson);
    });

    testWidgets('Abbrechen lässt die Einstellungen unverändert', (tester) async {
      await starten(
        tester,
        vorlagen: [sommer],
        einstellungen: eigeneEinstellungen(),
      );

      await tester.tap(find.byTooltip('Anwenden'));
      await tester.pump(const Duration(milliseconds: 300));
      await dialogAbbrechen(tester);
      await tester.pump(const Duration(milliseconds: 300));

      final stand = await einstellungenAus(tester);
      expect(stand!.tableHeaderColor, '#e0a526');
      expect(stand.logoUrl, 'logo.png');
    });

    testWidgets('Löschen mit Abbrechen behält die Vorlage', (tester) async {
      await starten(tester, vorlagen: [sommer]);

      await tester.tap(find.byTooltip('Löschen'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('„Sommer“ löschen?'), findsOneWidget);
      await dialogAbbrechen(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        (await vorlagenAus(tester)).map((t) => t.id),
        ['v1'],
        reason: 'Abbrechen darf nichts aus der Datei nehmen.',
      );
      expect(find.text('Sommer'), findsOneWidget);
    });

    testWidgets('Löschen entfernt nur die gewählte Vorlage aus Datei und Liste', (
      tester,
    ) async {
      await starten(
        tester,
        vorlagen: [sommer, vorlage(id: 'v2', name: 'Winter')],
      );

      await tester.tap(find.byTooltip('Löschen').first);
      await tester.pump(const Duration(milliseconds: 300));
      await dialogBestaetigen(tester, 'OK');
      await wartenBisWeg(
        tester,
        find.text('Sommer'),
        warum: 'die gelöschte Vorlage verschwindet aus der Liste',
      );

      expect(
        (await vorlagenAus(tester)).map((t) => t.id),
        ['v2'],
        reason: 'Es darf nur die eine Vorlage fehlen, die andere bleibt.',
      );
      expect(find.text('Winter'), findsOneWidget);
    });
  });

  group('Aktuelles Design als Vorlage speichern', () {
    testWidgets('ohne Design-Einstellungen gibt es einen Hinweis statt Dialog', (
      tester,
    ) async {
      await starten(tester);

      await tester.tap(find.text('Aktuelles Design speichern'));
      await tester.pump(const Duration(milliseconds: 300));
      await wartenAuf(
        tester,
        find.text('Noch keine Design-Einstellungen vorhanden.'),
        warum: 'der Hinweis erscheint',
      );

      expect(find.text('Vorlage speichern'), findsNothing);
      expect(await vorlagenAus(tester), isEmpty);
    });

    testWidgets('ohne Firma gibt es einen Hinweis', (tester) async {
      await starten(tester, firma: false);

      await tester.tap(find.text('Aktuelles Design speichern'));
      await tester.pump(const Duration(milliseconds: 300));
      await wartenAuf(
        tester,
        find.text('Kein Unternehmen gefunden.'),
        warum: 'der Hinweis erscheint',
      );

      expect(find.text('Vorlage speichern'), findsNothing);
    });

    testWidgets('Abbrechen im Dialog speichert nichts', (tester) async {
      await starten(tester, einstellungen: eigeneEinstellungen());

      await tester.tap(find.text('Aktuelles Design speichern'));
      await wartenAuf(
        tester,
        find.text('Vorlage speichern'),
        warum: 'der Namensdialog erscheint',
      );
      await tester.enterText(find.byType(TextField), 'Sommer');
      await dialogAbbrechen(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(await vorlagenAus(tester), isEmpty);
      expect(
        find.text('Kein Name eingegeben.'),
        findsNothing,
        reason: 'Abbrechen ist kein Fehler. Wer den Dialog zumacht, hat '
            'nichts falsch gemacht und braucht keinen Hinweis \u2014 der '
            'geh\u00f6rt nur dem, der auf Speichern dr\u00fcckt, ohne etwas '
            'einzugeben.',
      );
    });

    testWidgets('leerer Name speichert nichts und sagt es', (tester) async {
      await starten(tester, einstellungen: eigeneEinstellungen());

      await tester.tap(find.text('Aktuelles Design speichern'));
      await wartenAuf(
        tester,
        find.text('Vorlage speichern'),
        warum: 'der Namensdialog erscheint',
      );
      await tester.enterText(find.byType(TextField), '   ');
      await dialogBestaetigen(tester, 'Speichern');
      await wartenAuf(
        tester,
        find.text('Kein Name eingegeben.'),
        warum: 'der Hinweis erscheint',
      );
      // Dem Speichern echte Zeit lassen. Ohne das Warten stünde die Datei
      // noch leer da, auch wenn der Bildschirm nach dem Hinweis weiter-
      // liefe und doch speicherte.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();

      expect(
        await vorlagenAus(tester),
        isEmpty,
        reason: 'Nach dem Hinweis ist Schluss: Es darf keine Vorlage ohne '
            'Namen in der Datei landen.',
      );
    });

    testWidgets(
      'speichert die aktuellen Werte mit getrimmtem Namen und stellt sie oben an',
      (tester) async {
        await starten(
          tester,
          vorlagen: [vorlage(id: 'alt', name: 'Alt')],
          einstellungen: eigeneEinstellungen(),
        );

        await tester.tap(find.text('Aktuelles Design speichern'));
        await wartenAuf(
          tester,
          find.text('Vorlage speichern'),
          warum: 'der Namensdialog erscheint',
        );
        await tester.enterText(find.byType(TextField), '  Imkerei Sommer  ');
        await dialogBestaetigen(tester, 'Speichern');
        await wartenAuf(
          tester,
          find.text('✓ Vorlage „Imkerei Sommer“ gespeichert'),
          warum: 'die Bestätigung erscheint',
        );

        final alle = await vorlagenAus(tester);
        expect(alle, hasLength(2));
        final neu = alle.first;
        expect(
          neu.name,
          'Imkerei Sommer',
          reason: 'Führende und nachgestellte Leerzeichen gehören nicht zum Namen.',
        );
        expect(neu.tableHeaderColor, '#e0a526');
        expect(neu.headerTextColor, '#111111');
        expect(neu.headerTextSize, 14);
        expect(neu.logoUrl, 'logo.png');
        expect(neu.topHeaderUrl, 'kopf.png');
        expect(neu.layoutJson, eigeneEinstellungen().layoutJson);
        expect(
          alle.last.id,
          'alt',
          reason: 'Neue Vorlagen kommen nach vorn, die alte bleibt unberührt.',
        );
      },
    );

  });

  group('Eigene Vorlage', () {
    testWidgets('„Design anpassen“ ohne Firma sagt, was zuerst fehlt', (
      tester,
    ) async {
      await starten(tester, firma: false);

      await tester.tap(find.text('Design anpassen'));
      await wartenAuf(
        tester,
        find.text('Bitte zuerst Firmendaten anlegen'),
        warum: 'der Hinweis erscheint',
      );
    });
  });

  // ═════════════════════════════════════════════════════════════════
  //  Entwurfsbogen
  // ═════════════════════════════════════════════════════════════════

  /// Ein Bildelement mit erkennbarem Inhalt (Schlüssel `<id>-inhalt`).
  LayoutElement bild(String id) => LayoutElement(
    id: id,
    label: 'Bild $id',
    isImage: true,
    builder: (_) => Container(
      key: ValueKey('$id-inhalt'),
      color: Colors.blue.shade100,
    ),
  );

  /// Ein Textelement ohne Bild (kein Spiegeln).
  LayoutElement block(String id) => LayoutElement(
    id: id,
    label: 'Block $id',
    builder: (_) => Container(
      key: ValueKey('$id-inhalt'),
      color: Colors.green.shade100,
    ),
  );

  /// Den Entwurfsbogen aufbauen. Jede Meldung des Bogens wird als Kopie
  /// festgehalten, weil der Bogen seine Karte beim nächsten Zug weiter
  /// verändert.
  Future<List<Map<String, ElementPos>>> bogen(
    WidgetTester tester, {
    required List<LayoutElement> elemente,
    required Map<String, ElementPos> start,
    double breite = 595,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1000, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final meldungen = <Map<String, ElementPos>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: breite,
              child: InvoiceLayoutCanvas(
                elements: elemente,
                initialLayout: start,
                onLayoutChanged: (l) => meldungen.add(Map.of(l)),
              ),
            ),
          ),
        ),
      ),
    );
    return meldungen;
  }

  /// Das Rechteck eines Elements auf dem Bildschirm, relativ zur Ecke des
  /// Bogens. Gemessen wird am `Transform` um den Inhalt: Der Inhalt selbst
  /// ist um den halben Rand des Elements eingerückt und würde die Lage
  /// verfälschen.
  Rect bildschirm(WidgetTester tester, String id) {
    final bogenRand = tester.getRect(find.byType(InvoiceLayoutCanvas));
    final rahmen = tester.getRect(
      find
          .ancestor(
            of: find.byKey(ValueKey('$id-inhalt')),
            matching: find.byType(Transform),
          )
          .first,
    );
    // Der Bogen hat einen Rand von 1 Punkt; die Lage zählt ab dem Blatt.
    return rahmen.shift(-(bogenRand.topLeft + const Offset(1, 1)));
  }

  /// Das Rechteck eines Elements in Blattpunkten (595 Punkte breit). Der
  /// Bogen rechnet mit diesen Punkten; auf dem Bildschirm sind sie mit der
  /// Breite des Bogens skaliert.
  Rect rechteck(WidgetTester tester, String id) {
    final skala = tester.getRect(find.byType(InvoiceLayoutCanvas)).width / 595;
    final r = bildschirm(tester, id);
    return Rect.fromLTWH(
      r.left / skala,
      r.top / skala,
      r.width / skala,
      r.height / skala,
    );
  }

  /// Was von einem Zug mit der Maus ankommt. Flutter meldet ein Ziehen erst,
  /// wenn die Berührungsschwelle überschritten ist; diese Strecke fällt weg.
  /// Gemessen: 20 Punkte je Achse.
  Offset ankunft(Offset strecke) => Offset(
    strecke.dx - strecke.dx.sign * 20,
    strecke.dy - strecke.dy.sign * 20,
  );

  /// Ruft den Zughandler eines Griffs unmittelbar mit dieser Strecke auf und
  /// meldet das Loslassen.
  ///
  /// **Warum nicht wirklich gezogen wird:** Die Griffe sind schmal. Jeder
  /// Randgriff ist 8 Punkte stark, liegt aber zur Hälfte **außerhalb** des
  /// Elements (`top: -4`), und außerhalb seiner Grenzen wird ein Kind nicht
  /// mehr getroffen — es bleibt ein 4 Punkte schmaler Streifen. Ein Zug in
  /// einem einzigen Sprung geht daran vorbei und verschiebt das Element
  /// oder tut gar nichts.
  ///
  /// Nachgemessen: Mit einem **schrittweisen** Zug, wie ein Finger ihn
  /// macht, greifen alle fünf Griffe (oben, unten, links, rechts und die
  /// Ecke) richtig. Der Test „ein echter Zug am rechten Griff“ weiter
  /// unten hält das fest. Hier wird darum nur noch die **Rechnung** des
  /// Griffs geprüft — genau und ohne die Berührungsschwelle.
  void griffZiehen(WidgetTester tester, Finder griff, Offset strecke) {
    final flaeche = tester.widget<RawGestureDetector>(
      find.ancestor(of: griff, matching: find.byType(RawGestureDetector)).first,
    );
    final fabrik = flaeche.gestures.values.single;
    final erkenner = fabrik.constructor() as PanGestureRecognizer;
    fabrik.initializer(erkenner);
    erkenner.onUpdate?.call(
      DragUpdateDetails(globalPosition: Offset.zero, delta: strecke),
    );
    erkenner.onEnd?.call(DragEndDetails());
    erkenner.dispose();
  }

  /// Die Griffe am gewählten Element nach ihrem Mauszeiger.
  Finder griffe(MouseCursor cursor) => find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is MouseRegion && w.cursor == cursor,
    ),
    matching: find.byType(Container),
  );

  /// Oberer und unterer Griff liegen in dieser Reihenfolge im Baum.
  Finder hoehenGriffe() => griffe(SystemMouseCursors.resizeRow);

  /// Linker und rechter Griff liegen in dieser Reihenfolge im Baum.
  Finder breitenGriffe() => griffe(SystemMouseCursors.resizeColumn);

  group('Entwurfsbogen: Lage und Maß', () {
    testWidgets('setzt jedes Element auf seine gespeicherte Lage und Größe', (
      tester,
    ) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 50, w: 200, h: 80)},
      );

      final r = rechteck(tester, 'kopf');
      expect(r.left, closeTo(100, 0.01));
      expect(r.top, closeTo(50, 0.01));
      expect(r.width, closeTo(200, 0.01));
      expect(r.height, closeTo(80, 0.01));
    });

    testWidgets('skaliert die Lage mit der Breite des Bogens', (tester) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 200, w: 200, h: 80)},
        breite: 297.5,
      );

      final r = bildschirm(tester, 'kopf');
      expect(
        r.left,
        closeTo(50, 0.01),
        reason: 'Der Bogen zeigt A4 halb so breit, also halbiert sich die Lage.',
      );
      expect(r.top, closeTo(100, 0.01));
      expect(r.width, closeTo(100, 0.01));
    });

    testWidgets('fehlende Elemente bekommen ihre Vorgabe, unbekannte 50/50/200/50', (
      tester,
    ) async {
      await bogen(
        tester,
        elemente: [block('footer'), block('unbekannt')],
        start: const {},
      );

      final fuss = rechteck(tester, 'footer');
      expect(fuss.left, closeTo(55, 0.01));
      expect(fuss.top, closeTo(800, 0.01));
      expect(fuss.width, closeTo(520, 0.01));
      expect(fuss.height, closeTo(30, 0.01));

      final unbekannt = rechteck(tester, 'unbekannt');
      expect(unbekannt.left, closeTo(50, 0.01));
      expect(unbekannt.top, closeTo(50, 0.01));
      expect(unbekannt.width, closeTo(200, 0.01));
      expect(unbekannt.height, closeTo(50, 0.01));
    });
  });

  group('Entwurfsbogen: Auswahl', () {
    testWidgets('Antippen wählt aus und zeigt Name und Griffe, Tippen daneben hebt auf', (
      tester,
    ) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );

      expect(find.text('Block kopf'), findsNothing);
      expect(breitenGriffe(), findsNothing);

      await tester.tapAt(const Offset(200, 150));
      await tester.pump();
      expect(find.text('Block kopf'), findsOneWidget);
      expect(breitenGriffe(), findsNWidgets(2));
      expect(hoehenGriffe(), findsNWidgets(2));
      expect(find.byIcon(Icons.open_in_full), findsOneWidget);

      await tester.tapAt(const Offset(500, 700));
      await tester.pump();
      expect(
        find.text('Block kopf'),
        findsNothing,
        reason: 'Ein Tipp auf die leere Fläche hebt die Auswahl wieder auf.',
      );
      expect(breitenGriffe(), findsNothing);
    });

    testWidgets('Spiegelknöpfe erscheinen nur bei Bildern', (tester) async {
      await bogen(
        tester,
        elemente: [bild('logo'), block('kopf')],
        start: {
          'logo': const ElementPos(x: 10, y: 10, w: 100, h: 100),
          'kopf': const ElementPos(x: 200, y: 200, w: 200, h: 100),
        },
      );

      await tester.tapAt(const Offset(60, 60));
      await tester.pump();
      expect(
        find.byIcon(Icons.swap_horiz),
        findsOneWidget,
        reason: 'Ein Bild lässt sich waagerecht spiegeln.',
      );
      expect(find.byIcon(Icons.swap_vert), findsOneWidget);

      await tester.tapAt(const Offset(500, 700));
      await tester.pump();
      await tester.tapAt(const Offset(60, 60));
      await tester.pump();
      expect(
        find.byIcon(Icons.swap_horiz),
        findsOneWidget,
        reason: 'Zurück am Bild stehen die Spiegelknöpfe wieder.',
      );
      await tester.tapAt(const Offset(300, 250));
      await tester.pump();
      expect(
        find.byIcon(Icons.swap_horiz),
        findsNothing,
        reason: 'Ein Textblock spiegelt nichts; ein Knopf dafür wäre ein '
            'Versprechen ohne Wirkung.',
      );
    });
  });

  group('Entwurfsbogen: Verschieben', () {
    /// Waehlt das Feld aus, bevor daran gezogen wird.
    ///
    /// Verschieben laesst sich nur, was ausgewaehlt ist: Der Bogen liegt
    /// im Bildschirm in einer scrollenden Seite, und ein Feld, das jeden
    /// Wischer annaehme, wuerde beim Blaettern verrutschen. Nach dem
    /// Tippen muss die Doppeltipp-Frist ablaufen — das Feld hat ein
    /// [onDoubleTap], darum haelt Flutter das einfache Antippen so lange
    /// zurueck, und `pumpAndSettle` allein wartet darauf nicht.
    Future<void> waehlen(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('kopf-inhalt')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    testWidgets('zieht waagerecht und meldet die Lage einmal am Ende', (
      tester,
    ) async {
      final meldungen = await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );

      await waehlen(tester);
      await tester.drag(
        find.byKey(const ValueKey('kopf-inhalt')),
        const Offset(30, 0),
      );
      await tester.pump();

      final weg = ankunft(const Offset(30, 0));
      expect(rechteck(tester, 'kopf').left, closeTo(100 + weg.dx, 0.01));
      expect(rechteck(tester, 'kopf').top, closeTo(100, 0.01));
      expect(
        meldungen,
        hasLength(1),
        reason: 'Gemeldet wird erst beim Loslassen; während des Ziehens würde '
            'sonst jeder Zentimeter gespeichert.',
      );
      expect(meldungen.single['kopf']!.x, closeTo(100 + weg.dx, 0.01));
    });

    testWidgets('zieht senkrecht nach unten', (tester) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );

      await waehlen(tester);
      await tester.drag(
        find.byKey(const ValueKey('kopf-inhalt')),
        const Offset(0, 50),
      );
      await tester.pump();

      expect(
        rechteck(tester, 'kopf').top,
        closeTo(100 + ankunft(const Offset(0, 50)).dy, 0.01),
      );
      expect(rechteck(tester, 'kopf').left, closeTo(100, 0.01));
    });

    testWidgets('bleibt am oberen und linken Blattrand stehen', (tester) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );

      await waehlen(tester);
      await tester.drag(
        find.byKey(const ValueKey('kopf-inhalt')),
        const Offset(-500, -500),
      );
      await tester.pump();

      expect(rechteck(tester, 'kopf').left, closeTo(0, 0.01));
      expect(rechteck(tester, 'kopf').top, closeTo(0, 0.01));
    });

    testWidgets('bleibt am unteren und rechten Blattrand stehen', (tester) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );

      await waehlen(tester);
      await tester.drag(
        find.byKey(const ValueKey('kopf-inhalt')),
        const Offset(1000, 1000),
      );
      await tester.pump();

      expect(
        rechteck(tester, 'kopf').right,
        closeTo(595, 0.01),
        reason: 'Das Element darf nicht über die Blattbreite hinausragen.',
      );
      expect(rechteck(tester, 'kopf').bottom, closeTo(842, 0.01));
    });

    testWidgets('verschiebt auf dem halb großen Bogen doppelt so weit', (tester) async {
      final meldungen = await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
        breite: 297.5,
      );

      await waehlen(tester);
      await tester.drag(
        find.byKey(const ValueKey('kopf-inhalt')),
        const Offset(60, 0),
      );
      await tester.pump();

      expect(
        meldungen.single['kopf']!.x,
        closeTo(100 + ankunft(const Offset(60, 0)).dx / 0.5, 0.01),
        reason: 'Die angekommenen Bildschirmpunkte sind auf dem halben Bogen '
            'doppelt so viele Blattpunkte.',
      );
    });
  });

  group('Entwurfsbogen: Größe ändern', () {
    testWidgets('Griff rechts macht breiter, Griff unten macht höher', (tester) async {
      final meldungen = await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(tester, breitenGriffe().last, const Offset(50, 0));
      await tester.pump();
      expect(rechteck(tester, 'kopf').width, closeTo(250, 0.01));

      griffZiehen(tester, hoehenGriffe().last, const Offset(0, 40));
      await tester.pump();
      expect(rechteck(tester, 'kopf').height, closeTo(140, 0.01));

      expect(
        meldungen.last['kopf']!.w,
        closeTo(250, 0.01),
        reason: 'Die Größe wird beim Loslassen des Griffs gemeldet.',
      );
      expect(meldungen.last['kopf']!.h, closeTo(140, 0.01));
    });

    testWidgets('ein echter Zug am rechten Griff macht das Element breiter', (
      tester,
    ) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      // Schrittweise, wie ein Finger zieht: Ein einziger Sprung setzt den
      // Zug-Erkenner nicht durch.
      final g = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('griff_rechts_kopf'))),
      );
      for (var i = 0; i < 6; i++) {
        await g.moveBy(const Offset(10, 0));
        await tester.pump();
      }
      await g.up();
      await tester.pump();

      expect(
        rechteck(tester, 'kopf').width,
        greaterThan(200),
        reason: 'Der Griff greift: Ein Zug nach rechts macht das Element '
            'breiter und nicht schmaler.',
      );
    });

    testWidgets('Größe bleibt mindestens 20 und endet am Blattrand', (tester) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(tester, breitenGriffe().last, const Offset(-1000, 0));
      await tester.pump();
      expect(
        rechteck(tester, 'kopf').width,
        closeTo(20, 0.01),
        reason: 'Unter 20 Punkte wird ein Element nicht mehr greifbar.',
      );

      griffZiehen(tester, hoehenGriffe().last, const Offset(0, -1000));
      await tester.pump();
      expect(rechteck(tester, 'kopf').height, closeTo(20, 0.01));

      griffZiehen(tester, breitenGriffe().last, const Offset(1000, 0));
      await tester.pump();
      expect(
        rechteck(tester, 'kopf').right,
        closeTo(595, 0.01),
        reason: 'Die Breite endet am rechten Blattrand, nicht darüber hinaus.',
      );
    });

    testWidgets('Griff oben verschiebt die Oberkante und ändert die Höhe passend', (
      tester,
    ) async {
      final meldungen = await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(tester, hoehenGriffe().first, const Offset(0, -60));
      await tester.pump();

      expect(rechteck(tester, 'kopf').top, closeTo(40, 0.01));
      expect(
        rechteck(tester, 'kopf').bottom,
        closeTo(200, 0.01),
        reason: 'Die Unterkante bleibt, wo sie war.',
      );
      expect(meldungen.last['kopf']!.y, closeTo(40, 0.01));
      expect(meldungen.last['kopf']!.h, closeTo(160, 0.01));
    });

    testWidgets('Griff oben stoppt 20 Punkte über der Unterkante', (
      tester,
    ) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(tester, hoehenGriffe().first, const Offset(0, 1000));
      await tester.pump();

      expect(
        rechteck(tester, 'kopf').height,
        closeTo(20, 0.01),
        reason: 'Die Oberkante stoppt 20 Punkte über der Unterkante, '
            'damit das Element nicht umkippt.',
      );
      expect(rechteck(tester, 'kopf').bottom, closeTo(200, 0.01));
    });

    testWidgets('Griff links verschiebt die linke Kante und ändert die Breite passend', (
      tester,
    ) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(tester, breitenGriffe().first, const Offset(-30, 0));
      await tester.pump();

      expect(rechteck(tester, 'kopf').left, closeTo(70, 0.01));
      expect(rechteck(tester, 'kopf').right, closeTo(300, 0.01));
    });

    testWidgets('Eckgriff ändert Breite und Höhe zugleich', (tester) async {
      final meldungen = await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(tester, find.byIcon(Icons.open_in_full), const Offset(30, 30));
      await tester.pump();

      expect(rechteck(tester, 'kopf').width, closeTo(230, 0.01));
      expect(rechteck(tester, 'kopf').height, closeTo(130, 0.01));
      expect(meldungen.last['kopf']!.w, closeTo(230, 0.01));
      expect(meldungen.last['kopf']!.h, closeTo(130, 0.01));
    });

    testWidgets('der Eckgriff geht nicht unter 20 Punkte', (tester) async {
      await bogen(
        tester,
        elemente: [block('kopf')],
        start: {'kopf': const ElementPos(x: 100, y: 100, w: 200, h: 100)},
      );
      await tester.tapAt(const Offset(200, 150));
      await tester.pump();

      griffZiehen(
        tester,
        find.byIcon(Icons.open_in_full),
        const Offset(-1000, -1000),
      );
      await tester.pump();

      expect(
        rechteck(tester, 'kopf').width,
        closeTo(20, 0.01),
        reason: 'Auch die Ecke darf ein Element nicht so klein ziehen, dass '
            'es nicht mehr zu greifen ist.',
      );
      expect(rechteck(tester, 'kopf').height, closeTo(20, 0.01));
    });
  });

  group('Entwurfsbogen: Spiegeln', () {
    testWidgets('Spiegelknopf dreht das Bild und meldet den Zustand', (tester) async {
      final meldungen = await bogen(
        tester,
        elemente: [bild('logo')],
        start: {'logo': const ElementPos(x: 10, y: 10, w: 100, h: 100)},
      );
      await tester.tapAt(const Offset(60, 60));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.swap_horiz));
      await tester.pump();

      expect(meldungen, hasLength(1));
      expect(meldungen.single['logo']!.flipH, isTrue);
      expect(meldungen.single['logo']!.flipV, isFalse);

      final spiegel = tester.widget<Transform>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('logo-inhalt')),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(
        spiegel.transform.storage[0],
        -1.0,
        reason: 'Die Waagerechte ist gespiegelt, wenn die X-Achse umgedreht ist.',
      );
    });
  });

  group('Entwurfsbogen: Speicherform des Layouts', () {
    test('Lage, Spiegelung und Texte kommen unverändert zurück', () {
      final layout = {
        'logo': const ElementPos(
          x: 1.5,
          y: 2,
          w: 3,
          h: 4,
          flipH: true,
        ),
        'kopf': const ElementPos(x: 10, y: 20, w: 30, h: 40, flipV: true),
      };

      final json = InvoiceLayoutCanvas.encodeLayoutWithTexts(
        layout,
        {'fusszeile': 'Danke'},
      );
      final zurueck = InvoiceLayoutCanvas.decodeLayout(json);

      expect(zurueck['logo']!.x, 1.5);
      expect(zurueck['logo']!.flipH, isTrue);
      expect(zurueck['logo']!.flipV, isFalse);
      expect(zurueck['kopf']!.flipV, isTrue);
      expect(zurueck['kopf']!.w, 30);
      expect(
        InvoiceLayoutCanvas.decodeTexts(json),
        {'fusszeile': 'Danke'},
        reason: 'Die Texte liegen im selben JSON, dürfen aber nicht als '
            'Element auftauchen.',
      );
      expect(
        zurueck.containsKey('_texts'),
        isFalse,
        reason: 'Der interne Schlüssel `_texts` ist kein Element des Bogens.',
      );
    });

    test('ohne Texte entsteht kein Textschlüssel', () {
      final json = InvoiceLayoutCanvas.encodeLayoutWithTexts(
        {'logo': const ElementPos(x: 1, y: 1, w: 1, h: 1)},
        const {},
      );

      expect(json.contains('_texts'), isFalse);
      expect(InvoiceLayoutCanvas.decodeTexts(json), isEmpty);
    });

    test('decodeTexts gibt bei leerer, fehlender oder kaputter Eingabe nichts zurück', () {
      expect(InvoiceLayoutCanvas.decodeTexts(null), isEmpty);
      expect(InvoiceLayoutCanvas.decodeTexts(''), isEmpty);
      expect(
        InvoiceLayoutCanvas.decodeTexts('{kaputt'),
        isEmpty,
        reason: 'Ein beschädigtes Layout darf die Rechnung nicht verhindern.',
      );
    });

    test('ein beschädigtes oder leeres Layout fällt auf die Vorgabe zurück', () {
      final vorgabe = InvoiceLayoutCanvas.defaultLayout();

      expect(
        InvoiceLayoutCanvas.decodeLayout(null).keys,
        vorgabe.keys,
      );
      expect(InvoiceLayoutCanvas.decodeLayout('').keys, vorgabe.keys);
      expect(
        InvoiceLayoutCanvas.decodeLayout('{kaputt').keys,
        vorgabe.keys,
        reason: 'Ein beschädigtes Layout darf nicht zu einem leeren Bogen führen.',
      );
    });

    test('fehlende Elemente werden aus der Vorgabe ergänzt, gespeicherte bleiben', () {
      final json = InvoiceLayoutCanvas.encodeLayoutWithTexts(
        {'logo': const ElementPos(x: 7, y: 8, w: 9, h: 10)},
        const {},
      );

      final lage = InvoiceLayoutCanvas.decodeLayout(json);

      expect(lage['logo']!.x, 7);
      expect(
        lage['footer']!.y,
        800,
        reason: 'Ein Element, das im gespeicherten Layout fehlt, bekommt seine '
            'Vorgabe, sonst fehlte es auf der Rechnung.',
      );
    });
  });

  group('Entwurfsbogen: Anpassung alter Layouts', () {
    test('ein Layout ohne company_header bekommt die DIN-Adressblöcke neu', () {
      final json = InvoiceLayoutCanvas.encodeLayoutWithTexts(
        {
          'header_image': const ElementPos(x: 1, y: 2, w: 3, h: 4),
          'company_address': const ElementPos(x: 400, y: 400, w: 10, h: 10),
          'customer_address': const ElementPos(x: 400, y: 410, w: 10, h: 10),
          'invoice_meta': const ElementPos(x: 400, y: 420, w: 10, h: 10),
        },
        const {},
      );

      final lage = InvoiceLayoutCanvas.decodeLayout(json);
      final vorgabe = InvoiceLayoutCanvas.defaultLayout();

      expect(
        lage['company_address']!.x,
        vorgabe['company_address']!.x,
        reason: 'Alte Layouts haben Absender und Empfänger auf einer Kollisionsposition; '
            'die Adressblöcke müssen auf die DIN-Vorgaben.',
      );
      expect(lage['customer_address']!.y, vorgabe['customer_address']!.y);
      expect(lage['invoice_meta']!.x, vorgabe['invoice_meta']!.x);
      expect(lage['company_header']!.x, vorgabe['company_header']!.x);
      expect(
        lage['header_image']!.x,
        1,
        reason: 'Das Kopfbild ist nicht Teil der Adressblöcke und behält seine Lage.',
      );
    });

    test('additional_info auf der alten Höhe 542 wird auf 292 zurückgesetzt', () {
      final alt = InvoiceLayoutCanvas.encodeLayoutWithTexts(
        {
          'company_header': const ElementPos(x: 57, y: 100, w: 450, h: 35),
          'additional_info': const ElementPos(x: 55, y: 542, w: 520, h: 44),
        },
        const {},
      );
      final neu = InvoiceLayoutCanvas.encodeLayoutWithTexts(
        {
          'company_header': const ElementPos(x: 57, y: 100, w: 450, h: 35),
          'additional_info': const ElementPos(x: 55, y: 400, w: 520, h: 44),
        },
        const {},
      );

      expect(
        InvoiceLayoutCanvas.decodeLayout(alt)['additional_info']!.y,
        292,
        reason: 'Die Höhe 542 stammt aus einer früheren Fassung und würde '
            'den Hinweistext unter die Tabelle schieben.',
      );
      expect(
        InvoiceLayoutCanvas.decodeLayout(neu)['additional_info']!.y,
        400,
        reason: 'Eine andere, bewusst gesetzte Höhe bleibt erhalten.',
      );
    });
  });
}
