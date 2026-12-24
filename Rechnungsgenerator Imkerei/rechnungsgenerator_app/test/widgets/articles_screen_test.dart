import 'package:beebrain/screens/articles_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Artikel: die Liste, das Suchfeld und der Bogen zum Anlegen und
/// Ändern.
///
/// Ein Artikel ist eine Vorlage für eine Rechnungszeile – Beschreibung,
/// Menge, Einheit, Preis und Steuersatz. Was hier falsch steht, steht
/// nachher auf der Rechnung.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late sql.Database db;

  /// Eine Artikelzeile, roh wie in der Tabelle.
  Map<String, Object?> artikelZeile({
    required String id,
    required String was,
    double menge = 1,
    String einheit = 'Stk.',
    double preis = 1.0,
    double steuer = 7.0,

    /// Je später das Datum, desto weiter oben steht die Zeile.
    String angelegt = '2026-11-20T09:00:00.000',
  }) => {
    'id': id,
    'description': was,
    'quantity': menge,
    'unit': einheit,
    'price': preis,
    'tax_rate': steuer,
    'created_at': angelegt,
  };

  Future<void> zeigeArtikel(
    WidgetTester tester,
    List<Map<String, Object?>> artikel,
  ) async {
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
      for (final a in artikel) {
        await db.insert('articles', a);
      }
    });

    await tester.pumpWidget(const MaterialApp(home: ArticlesScreen()));
  }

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

  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.tap(was);
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Das Feld hinter einer Beschriftung im Bogen.
  Finder feld(String beschriftung) =>
      find.widgetWithText(TextFormField, beschriftung);

  /// Die Artikel, wie sie wirklich in der Tabelle stehen.
  Future<List<Map<String, Object?>>> inDerTabelle(WidgetTester tester) async {
    late List<Map<String, Object?>> zeilen;
    await tester.runAsync(() async {
      zeilen = await db.query('articles');
    });
    return zeilen;
  }

  Future<void> bogenAufmachen(WidgetTester tester) async {
    await tippen(tester, find.byType(FloatingActionButton));
    await wartenAuf(
      tester,
      find.text('Artikel anlegen'),
      warum: 'der Bogen zum Anlegen',
    );
  }

  final glas = artikelZeile(
    id: 'art-1',
    was: 'Glas 500 g',
    menge: 6,
    einheit: 'Gläser',
    preis: 3.5,
    steuer: 7.0,
  );

  group('Die Liste', () {
    testWidgets('ohne Artikel steht der Weg zum ersten da', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));

      expect(
        find.widgetWithText(ElevatedButton, 'Artikel anlegen'),
        findsOneWidget,
      );
    });

    testWidgets('die Zeile zeigt Einzelpreis, Menge und Summe', (tester) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      expect(
        find.textContaining('3,50'),
        findsOneWidget,
        reason: 'der Preis je Einheit',
      );
      expect(find.textContaining('6 Gläser'), findsOneWidget);
      expect(
        find.textContaining('21,00'),
        findsOneWidget,
        reason: '6 mal 3,50 – gerechnet, nicht gespeichert',
      );
    });

    testWidgets('eine ganze Menge steht ohne Komma da', (tester) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      expect(
        find.textContaining('6.0 Gläser'),
        findsNothing,
        reason: 'sechs Gläser, nicht 6,0 Gläser',
      );
    });

    testWidgets('das Suchfeld lässt nur die Treffer stehen', (tester) async {
      await zeigeArtikel(tester, [
        glas,
        artikelZeile(id: 'art-2', was: 'Deckel gold', preis: 0.2),
      ]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tester.enterText(find.byType(TextField).first, 'deckel');
      await tester.pump();

      expect(find.text('Deckel gold'), findsOneWidget);
      expect(
        find.text('Glas 500 g'),
        findsNothing,
        reason: 'gesucht wird ohne Rücksicht auf große Buchstaben',
      );
    });

    testWidgets('ohne Treffer steht kein Anlegen-Knopf da', (tester) async {
      // Sonst legte man beim Suchen aus Versehen einen Artikel an, statt die
      // Suche zu berichtigen.
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tester.enterText(find.byType(TextField).first, 'wachs');
      await tester.pump();

      expect(find.text('Keine Treffer'), findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Artikel anlegen'),
        findsNothing,
      );
    });

    testWidgets('das Kreuz nimmt die Suche zurück', (tester) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tester.enterText(find.byType(TextField).first, 'wachs');
      await tester.pump();
      await tippen(tester, find.byIcon(Icons.clear));

      expect(find.text('Glas 500 g'), findsOneWidget);
    });
  });

  group('Einen Artikel anlegen', () {
    testWidgets('ohne Beschreibung geht nichts hinaus', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));
      await bogenAufmachen(tester);

      await tester.enterText(feld('Preis (€)'), '3,50');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.text('Pflichtfeld'), findsOneWidget);
      expect(await inDerTabelle(tester), isEmpty);
    });

    testWidgets('Buchstaben im Preis gehen auch nicht', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));
      await bogenAufmachen(tester);

      await tester.enterText(feld('Beschreibung'), 'Deckel');
      await tester.enterText(feld('Preis (€)'), 'drei Euro');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));

      expect(find.text('Zahl'), findsOneWidget);
      expect(await inDerTabelle(tester), isEmpty);
    });

    testWidgets('angelegt steht er mit allem in der Tabelle', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));
      await bogenAufmachen(tester);

      await tester.enterText(feld('Beschreibung'), '  Glas 500 g  ');
      await tester.enterText(feld('Menge (optional)'), '6');
      await tester.enterText(feld('Einheit'), 'Gläser');
      await tester.enterText(feld('Preis (€)'), '3,50');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));
      await wartenAuf(tester, find.text('Glas 500 g'));

      final zeilen = await inDerTabelle(tester);
      expect(zeilen, hasLength(1));
      expect(
        zeilen.first['description'],
        'Glas 500 g',
        reason: 'die Leerzeichen am Rand werden abgeschnitten',
      );
      expect(zeilen.first['quantity'], 6.0);
      expect(zeilen.first['unit'], 'Gläser');
      expect(
        zeilen.first['price'],
        3.5,
        reason: 'das Komma wird gelesen wie ein Punkt',
      );
      expect(zeilen.first['tax_rate'], 19.0, reason: 'die Vorgabe');
    });

    testWidgets('ohne Menge und Einheit wird daraus ein Stück', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));
      await bogenAufmachen(tester);

      await tester.enterText(feld('Beschreibung'), 'Kursgebühr');
      await tester.enterText(feld('Einheit'), '');
      await tester.enterText(feld('Preis (€)'), '45');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));
      await wartenAuf(tester, find.text('Kursgebühr'));

      final zeile = (await inDerTabelle(tester)).first;
      expect(zeile['quantity'], 1.0, reason: 'eins statt null');
      expect(zeile['unit'], 'Stk.');
    });

    testWidgets('ein Chip setzt den Steuersatz', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));
      await bogenAufmachen(tester);

      await tester.enterText(feld('Beschreibung'), 'Honig 500 g');
      await tester.enterText(feld('Preis (€)'), '6,50');
      await tippen(tester, find.text('7 %'));
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Anlegen'));
      await wartenAuf(tester, find.text('Honig 500 g'));

      expect((await inDerTabelle(tester)).first['tax_rate'], 7.0);
    });

    testWidgets('Abbrechen legt nichts an', (tester) async {
      await zeigeArtikel(tester, []);
      await wartenAuf(tester, find.text('Noch keine Artikel'));
      await bogenAufmachen(tester);

      await tester.enterText(feld('Beschreibung'), 'Deckel');
      await tester.enterText(feld('Preis (€)'), '0,20');
      await tippen(tester, find.text('Abbrechen'));

      expect(await inDerTabelle(tester), isEmpty);
    });
  });

  group('Ändern und löschen', () {
    testWidgets('der Stift macht den Artikel vorbelegt auf', (tester) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tippen(tester, find.byIcon(Icons.edit));

      expect(find.text('Artikel bearbeiten'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Speichern'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller!.text,
        'Glas 500 g',
      );
      expect(find.text('Gläser'), findsOneWidget, reason: 'die Einheit');
      expect(
        find.text('3,5'),
        findsOneWidget,
        reason: 'der Preis mit Komma, wie man ihn eintippt',
      );
    });

    testWidgets('geändert wird derselbe Artikel, nicht ein zweiter', (
      tester,
    ) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tippen(tester, find.byIcon(Icons.edit));
      await tester.enterText(feld('Preis (€)'), '3,80');
      await tippen(tester, find.widgetWithText(ElevatedButton, 'Speichern'));
      await wartenAuf(tester, find.textContaining('3,80'));

      final zeilen = await inDerTabelle(tester);
      expect(zeilen, hasLength(1), reason: 'kein zweiter Glas-Artikel');
      expect(zeilen.first['id'], 'art-1', reason: 'dieselbe Kennung');
      expect(zeilen.first['price'], 3.8);
    });

    testWidgets('Löschen fragt mit dem Namen zurück', (tester) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tippen(tester, find.byIcon(Icons.delete));

      expect(find.text('Artikel löschen'), findsOneWidget);
      expect(find.text('„Glas 500 g“ wirklich löschen?'), findsOneWidget);

      await tippen(tester, find.text('Abbrechen'));
      expect(await inDerTabelle(tester), hasLength(1));
    });

    testWidgets('nach dem Löschen ist er weg', (tester) async {
      await zeigeArtikel(tester, [glas]);
      await wartenAuf(tester, find.text('Glas 500 g'));

      await tippen(tester, find.byIcon(Icons.delete));
      await tippen(tester, find.text('Löschen').last);
      await wartenBis(tester, find.text('Glas 500 g'));

      expect(await inDerTabelle(tester), isEmpty);
    });
  });
}
