import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/main.dart';
import 'package:morgenpost/modelle.dart';
import 'package:morgenpost/protokoll.dart';
import 'package:morgenpost/stand.dart';

void main() {
  testWidgets('Alle Seiten öffnen sich, Zeitung wird angezeigt, Schicht lässt sich eintragen', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);

    final s = AppStand.imSpeicher();
    final heute = DateTime.now();
    s.ausgaben.add(Ausgabe(
      erstellt: heute,
      datum: isoDatum(heute),
      info: 'nach Nachtschicht · heute Frei',
      inhalt: {
        'aufmacher': {'titel': 'Großer Aufmacher', 'unterzeile': 'U', 'text': 'Absatz', 'quellen': ['tagesschau'], 'ids': [0]},
        'rubriken': [
          {'name': 'Welt', 'artikel': [{'titel': 'Artikel 1', 'text': 'Text', 'quellen': ['NDR'], 'ids': [0]}]},
        ],
        'kurz_notiert': ['Kurz'],
        'gute_nachricht': {'titel': 'Gute Sache', 'text': 'Schön', 'ids': []},
        'gruss': 'Ausgeschlafen?',
      },
      meldungen: [{'id': 0, 'titel': 'A', 'quelle': 'tagesschau', 'link': 'https://example.org'}],
    ));

    await t.pumpWidget(MorgenpostApp(stand: s, imTest: true));
    await t.pumpAndSettle();
    expect(find.textContaining('AUFMACHER'), findsOneWidget); // Überschriften in Versalien wie damals
    expect(find.text('Ausgeschlafen?'), findsOneWidget);

    // Quellen eines Artikels öffnen
    await t.tap(find.textContaining('Nach tagesschau').first);
    await t.pumpAndSettle();
    expect(find.text('Originalartikel'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.textContaining('Nächste Ausgabe'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Nächste Ausgabe'), findsOneWidget);

    // Schichten: Nachtschicht wählen und den 15. antippen
    await t.tap(find.text('Schichten').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Nachtschicht'));
    await t.pump();
    await t.tap(find.text('15'));
    await t.pumpAndSettle();
    expect(s.schichtAm(DateTime(heute.year, heute.month, 15)), 'N');

    // Quellen + Katalog
    await t.tap(find.text('Quellen').last);
    await t.pumpAndSettle();
    expect(find.text('Deutschland & Welt'), findsOneWidget);
    await t.tap(find.text('Quellensammlungen'));
    await t.pumpAndSettle();
    final knopf = find.widgetWithText(FilledButton, 'Hinzufügen').first;
    await t.tap(knopf);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsWidgets);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();

    // Einstellungen + Regeln
    await t.tap(find.text('Einstellungen').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Zeiten & Umfang'));
    await t.pumpAndSettle();
    expect(find.text('heute Frühschicht'), findsOneWidget);
  });

  testWidgets('Moderner Stil zeigt die Zeitung ebenfalls', (t) async {
    final s = AppStand.imSpeicher()..einstellungen.stil = 'modern';
    final h = DateTime.now();
    s.ausgaben.add(Ausgabe(
      erstellt: h,
      datum: isoDatum(h),
      info: 'x',
      inhalt: {'aufmacher': {'titel': 'Modern', 'text': 'T', 'quellen': ['NDR'], 'ids': []}, 'rubriken': [], 'gruss': ''},
      meldungen: [],
    ));
    await t.pumpWidget(MorgenpostApp(stand: s, imTest: true));
    await t.pumpAndSettle();
    expect(find.text('Modern'), findsOneWidget);
    expect(find.text('NDR'), findsOneWidget);
  });

  testWidgets('Gemini wählen zeigt Gemini-Schlüssel und Link', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final s = AppStand.imSpeicher();
    await t.pumpWidget(MorgenpostApp(stand: s, imTest: true));
    await t.pumpAndSettle();
    await t.tap(find.text('Einstellungen').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Claude-API-Schlüssel'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Claude-API-Schlüssel'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Google Gemini'), 300, scrollable: find.byType(Scrollable).last);
    await t.tap(find.text('Google Gemini'));
    await t.pumpAndSettle();
    expect(s.einstellungen.modell, 'gemini');
    expect(find.text('Claude-API-Schlüssel'), findsNothing);
    await t.scrollUntilVisible(find.text('Gemini-Schlüssel besorgen'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Gemini-Schlüssel'), findsOneWidget);
  });

  testWidgets('Fehlerprotokoll zeigt Einträge', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    Protokoll.testSpeicher = [];
    addTearDown(() => Protokoll.testSpeicher = null);
    await Protokoll.fehler('Quelle', 'Polizei Bremen: Zeitüberschreitung');
    await t.pumpWidget(MorgenpostApp(stand: AppStand.imSpeicher(), imTest: true));
    await t.pumpAndSettle();
    await t.tap(find.text('Einstellungen').last);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Fehlerprotokoll'), 300, scrollable: find.byType(Scrollable).last);
    await t.tap(find.text('Fehlerprotokoll'));
    await t.pumpAndSettle();
    expect(find.text('1 Fehler in 1 Einträgen'), findsOneWidget);
    expect(find.text('Quelle: Polizei Bremen: Zeitüberschreitung'), findsOneWidget);
    expect(find.text('Bericht teilen'), findsOneWidget);
  });

  testWidgets('Leere Zeitung zeigt Hinweis', (t) async {
    await t.pumpWidget(MorgenpostApp(stand: AppStand.imSpeicher(), imTest: true));
    await t.pumpAndSettle();
    expect(find.text('Noch keine Ausgabe'), findsOneWidget);
  });

  testWidgets('Drucken & Speichern: Netzwerkdrucker einstellen', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    final s = AppStand.imSpeicher();
    await t.pumpWidget(MorgenpostApp(stand: s, imTest: true));
    await t.pumpAndSettle();
    await t.tap(find.text('Einstellungen').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Drucken & Speichern'));
    await t.pumpAndSettle();
    expect(find.text('Adresse des Druckers'), findsNothing);
    await t.tap(find.text('Automatisch drucken'));
    await t.pumpAndSettle();
    expect(s.einstellungen.zustellung, 'drucker');
    await t.enterText(find.byType(TextField), '192.168.178.40');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(s.einstellungen.drucker, '192.168.178.40');
    expect(find.text('Drucker prüfen'), findsOneWidget);
  });
}
