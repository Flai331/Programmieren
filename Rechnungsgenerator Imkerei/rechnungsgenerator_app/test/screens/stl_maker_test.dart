import 'package:beebrain/screens/stl_maker_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Schild-Seite für den 3D-Drucker.
///
/// Gewählt wird hier nur mit der Vorlage „Platzhalter" — die braucht keine
/// Datenbank. Der Knopf „STL-Datei teilen" wird nie gedrückt: Teilen geht im
/// Test über Plattform-Kanäle, die es hier nicht gibt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const knopfText = 'STL-Datei teilen';
  const hinweisErst = 'Wähl erst, was auf das Schild soll.';
  const zeichenHinweis = 'Diese Zeichen kann die Schrift nicht: @';

  /// Ein Handy-Schirm, 360 breit und 1200 hoch.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(
      home: StlMakerScreen(),
    ));
    await tester.pump();
  }

  /// Scrollt die lange Liste, bis das Ziel zu sehen ist. Gemeint ist die
  /// senkrechte Liste — die Textfelder haben eigene, waagerechte Scrollbereiche.
  Future<void> scrollZu(WidgetTester tester, Finder ziel) =>
      tester.scrollUntilVisible(
        ziel,
        200,
        scrollable: find.byWidgetPredicate((w) =>
            w is Scrollable && w.axisDirection == AxisDirection.down),
      );

  /// Der Knopf „STL-Datei teilen", als ElevatedButton gelesen. Er liegt ganz
  /// unten in der Liste und wird erst dafür angesteuert.
  Future<ElevatedButton> knopf(WidgetTester tester) async {
    await scrollZu(tester, find.text(knopfText));
    return tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text(knopfText),
        matching: find.byType(ElevatedButton),
      ),
    );
  }

  /// Das Textfeld „Text" für den freien Text des Platzhalters.
  Finder freitextFeld() => find.ancestor(
        of: find.text('Text'),
        matching: find.byType(TextField),
      );

  /// Wählt die Vorlage „Platzhalter" und gibt das Textfeld zurück.
  Future<void> platzhalterWaehlen(WidgetTester tester) async {
    await tester.tap(find.text('Platzhalter'));
    await tester.pump();
  }

  testWidgets('1: der Bildschirm zeigt die vier Überschriften', (tester) async {
    await oeffne(tester);

    expect(find.text('Vorlage'), findsOneWidget,
        reason: 'die Überschrift für die Vorlage steht da');
    expect(find.text('Was draufsteht'), findsOneWidget,
        reason: 'die Überschrift für den Inhalt steht da');
    expect(find.text('Wie es hält'), findsOneWidget,
        reason: 'die Überschrift für die Befestigung steht da');
    expect(find.text('Maße in Millimeter'), findsOneWidget,
        reason: 'die Überschrift für die Maße steht da');
    expect(tester.takeException(), isNull);
  });

  testWidgets('2: der Warnhinweis „Bevor du druckst" mit dem Kontrast steht da',
      (tester) async {
    await oeffne(tester);

    expect(find.text('Bevor du druckst'), findsOneWidget,
        reason: 'der Hinweis hat seine Überschrift');
    expect(find.textContaining('er braucht Hell gegen Dunkel'), findsOneWidget,
        reason: 'der QR-Code braucht Kontrast, sonst liest ihn kein Handy');
    expect(tester.takeException(), isNull);
  });

  testWidgets('3: ohne Auswahl ist der Teilen-Knopf grau und sagt, dass erst '
      'gewählt werden muss', (tester) async {
    await oeffne(tester);

    expect((await knopf(tester)).onPressed, isNull,
        reason: 'ohne gewählten Inhalt lässt sich nichts teilen');
    await scrollZu(tester, find.text(hinweisErst));
    expect(find.text(hinweisErst), findsOneWidget,
        reason: 'der Hinweis sagt, was als Nächstes zu tun ist');
    expect(tester.takeException(), isNull);
  });

  testWidgets('4: mit der Vorlage „Platzhalter" erscheint ein Textfeld, und '
      '„PLATZ 4" macht den Knopf drückbar', (tester) async {
    await oeffne(tester);
    await platzhalterWaehlen(tester);

    expect(freitextFeld(), findsOneWidget,
        reason: 'der Platzhalter hat ein Feld für den freien Text');
    expect((await knopf(tester)).onPressed, isNull,
        reason: 'solange das Feld leer ist, bleibt der Knopf grau');

    await tester.enterText(freitextFeld(), 'PLATZ 4');
    await tester.pump();

    expect((await knopf(tester)).onPressed, isNotNull,
        reason: 'ein Text aus lauter lesbaren Zeichen macht den Knopf frei');
    expect(find.text(hinweisErst), findsNothing,
        reason: 'der Hinweis, erst zu wählen, verschwindet');
    expect(tester.takeException(), isNull);
  });

  testWidgets('5: ein Zeichen, das die Schrift nicht kann, hält den Knopf grau '
      'und wird im Hinweis genannt', (tester) async {
    await oeffne(tester);
    await platzhalterWaehlen(tester);

    await tester.enterText(freitextFeld(), 'PLATZ @ 4');
    await tester.pump();

    expect((await knopf(tester)).onPressed, isNull,
        reason: 'ein unbekanntes Zeichen darf nicht gedruckt werden');
    await scrollZu(tester, find.textContaining(zeichenHinweis));
    expect(find.textContaining(zeichenHinweis), findsOneWidget,
        reason: 'der Hinweis nennt das Zeichen, das fehlt');
    expect(tester.takeException(), isNull);
  });

  testWidgets('6: die Befestigung schaltet die passenden Maßfelder um',
      (tester) async {
    await oeffne(tester);

    // Am Anfang sind die zwei Löcher gewählt.
    await scrollZu(tester, find.text('Durchmesser der Löcher'));
    expect(find.text('Durchmesser der Löcher'), findsOneWidget,
        reason: 'bei zwei Löchern steht der Lochdurchmesser da');
    expect(find.text('Magnet, Maß'), findsNothing);
    expect(find.text('Wanddicke der Zarge'), findsNothing);

    await scrollZu(tester, find.text('Magnet'));
    await tester.tap(find.text('Magnet'));
    await tester.pump();
    await scrollZu(tester, find.text('Magnet, Maß'));

    expect(find.text('Magnet, Maß'), findsOneWidget,
        reason: 'beim Magneten steht das Maß des Magneten da');
    expect(find.text('Magnet, Dicke'), findsOneWidget,
        reason: 'beim Magneten steht die Dicke des Magneten da');
    expect(find.text('Durchmesser der Löcher'), findsNothing,
        reason: 'die Löcher sind bei Magnet nicht mehr da');

    await scrollZu(tester, find.text('Klemme'));
    await tester.tap(find.text('Klemme'));
    await tester.pump();
    await scrollZu(tester, find.text('Wanddicke der Zarge'));

    expect(find.text('Wanddicke der Zarge'), findsOneWidget,
        reason: 'bei der Klemme steht die Wanddicke der Zarge da');
    expect(find.text('Lippe hinten'), findsOneWidget,
        reason: 'bei der Klemme steht die Lippe hinten da');
    expect(find.text('Magnet, Maß'), findsNothing,
        reason: 'die Magnettasche gibt es bei der Klemme nicht');
    expect(tester.takeException(), isNull);
  });

  testWidgets('7: nach dem Text steht „So wird es aufgeteilt" da, bei einem '
      'langen Text, dass die Schrift kleiner gemacht wurde', (tester) async {
    await oeffne(tester);
    await platzhalterWaehlen(tester);

    expect(find.text('So wird es aufgeteilt'), findsNothing,
        reason: 'ohne Text gibt es noch keine Aufteilung');

    await tester.enterText(freitextFeld(), 'PLATZ 4');
    await tester.pump();

    await scrollZu(tester, find.text('So wird es aufgeteilt'));
    expect(find.text('So wird es aufgeteilt'), findsOneWidget,
        reason: 'die Aufteilung steht da, sobald etwas gewählt ist');
    expect(find.textContaining('Kein QR-Code'), findsOneWidget,
        reason: 'der Platzhalter hat keinen Code, der Klartext ist ganz breit');
    expect(find.textContaining('wurde kleiner gemacht'), findsNothing,
        reason: 'ein kurzer Text muss nicht verkleinert werden');
    expect(find.textContaining('zweite Zeile'), findsNothing,
        reason: 'der Platzhalter hat nur eine Zeile — eine Höhe für eine '
            'zweite wäre erfunden');

    await tester.enterText(freitextFeld(), 'WAERMESCHRANK IM KELLER HINTEN');
    await tester.pump();

    await scrollZu(tester, find.textContaining('wurde kleiner gemacht'));
    expect(find.textContaining('Die Schrift wurde kleiner gemacht'),
        findsOneWidget,
        reason: 'bei einem langen Text sagt die Seite, dass die Schrift '
            'verkleinert wurde');
    expect(tester.takeException(), isNull);
  });

  testWidgets('8: ein leer gemachtes Maßfeld nimmt den Wert der Vorlage',
      (tester) async {
    await oeffne(tester);
    await platzhalterWaehlen(tester);
    await tester.enterText(freitextFeld(), 'PLATZ 4');
    await tester.pump();

    final breite = find.ancestor(
        of: find.text('Breite'), matching: find.byType(TextField));
    await scrollZu(tester, breite);
    await tester.enterText(breite, '');
    await tester.pump();

    expect((await knopf(tester)).onPressed, isNotNull,
        reason: 'ein leeres Feld heißt nicht „null Millimeter" — dann gilt '
            'der Wert der Vorlage weiter, und der Knopf bleibt frei');
    expect(find.text('So wird es aufgeteilt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
