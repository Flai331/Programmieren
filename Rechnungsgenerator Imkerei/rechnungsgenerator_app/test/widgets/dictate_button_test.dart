import 'package:beebrain/services/speech_service.dart';
import 'package:beebrain/widgets/dictate_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Knopf „Diktieren" unter einem Freitextfeld – am Bildschirm.
///
/// Was das Diktat selbst rechnet, steht in `speech_service_test`. Hier steht,
/// was man am Knopf sieht: Ohne Spracheingabe kein Knopf, mit ihr wird
/// angehängt, und beim Abbrechen passiert gar nichts.
void main() {
  setUp(() {
    SpeechService.resetCache();
    SpeechService.availableFn = null;
    SpeechService.listenFn = null;
  });

  tearDown(() {
    SpeechService.resetCache();
    SpeechService.availableFn = null;
    SpeechService.listenFn = null;
  });

  /// Baut den Knopf unter ein Feld, damit der Test sieht, was drinsteht.
  Future<void> baue(
    WidgetTester tester, {
    required TextEditingController controller,
    String prompt = 'Notiz zur Maßnahme',
    VoidCallback? onChanged,
  }) {
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DictateButton(
          controller: controller,
          prompt: prompt,
          onChanged: onChanged,
        ),
      ),
    ));
  }

  testWidgets('gibt es keine Spracheingabe, steht kein Knopf da',
      (tester) async {
    SpeechService.availableFn = () async => false;

    await baue(tester, controller: TextEditingController());
    await tester.pumpAndSettle();

    expect(find.text('Diktieren'), findsNothing);
  });

  testWidgets('gibt es eine Spracheingabe, steht der Knopf mit Mikrofon da',
      (tester) async {
    SpeechService.availableFn = () async => true;

    await baue(tester, controller: TextEditingController());
    await tester.pumpAndSettle();

    expect(find.text('Diktieren'), findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
  });

  testWidgets('Diktiertes wird angehängt, nicht ersetzt', (tester) async {
    SpeechService.availableFn = () async => true;
    SpeechService.listenFn = (_) async =>
        const SpeechResult(SpeechOutcome.heard, 'und diktiert');
    final controller = TextEditingController(text: 'Schon getippt');

    await baue(tester, controller: controller);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diktieren'));
    await tester.pumpAndSettle();

    expect(controller.text, 'Schon getippt. und diktiert');
  });

  testWidgets('der Zeiger steht danach am Ende des Textes', (tester) async {
    SpeechService.availableFn = () async => true;
    SpeechService.listenFn = (_) async =>
        const SpeechResult(SpeechOutcome.heard, 'und diktiert');
    final controller = TextEditingController(text: 'Schon getippt');

    await baue(tester, controller: controller);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diktieren'));
    await tester.pumpAndSettle();

    expect(controller.selection.baseOffset, controller.text.length);
  });

  testWidgets('onChanged wird gerufen, wenn Text ankommt', (tester) async {
    SpeechService.availableFn = () async => true;
    SpeechService.listenFn = (_) async =>
        const SpeechResult(SpeechOutcome.heard, 'Königin gesehen');
    var zaehler = 0;

    await baue(
      tester,
      controller: TextEditingController(),
      onChanged: () => zaehler++,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diktieren'));
    await tester.pumpAndSettle();

    expect(zaehler, 1);
  });

  testWidgets('Abbrechen ändert nichts und meldet nichts', (tester) async {
    SpeechService.availableFn = () async => true;
    SpeechService.listenFn =
        (_) async => const SpeechResult(SpeechOutcome.nothing);
    var zaehler = 0;
    final controller = TextEditingController(text: 'Schon getippt');

    await baue(
      tester,
      controller: controller,
      onChanged: () => zaehler++,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diktieren'));
    await tester.pumpAndSettle();

    expect(controller.text, 'Schon getippt');
    expect(zaehler, 0, reason: 'nichts angekommen, also nichts gemeldet');
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('gibt es keine App mehr, kommt ein Satz', (tester) async {
    SpeechService.availableFn = () async => true;
    SpeechService.listenFn =
        (_) async => const SpeechResult(SpeechOutcome.noApp);

    await baue(tester, controller: TextEditingController());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diktieren'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('der Prompt wird an das Diktat weitergegeben', (tester) async {
    SpeechService.availableFn = () async => true;
    String? uebergeben;
    SpeechService.listenFn = (prompt) async {
      uebergeben = prompt;
      return const SpeechResult(SpeechOutcome.nothing);
    };

    await baue(
      tester,
      controller: TextEditingController(),
      prompt: 'Notiz zur Maßnahme',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Diktieren'));
    await tester.pumpAndSettle();

    expect(uebergeben, 'Notiz zur Maßnahme');
  });
}
