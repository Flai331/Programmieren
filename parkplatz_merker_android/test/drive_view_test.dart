import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkplatz_merker/controller.dart';
import 'package:parkplatz_merker/pages/drive_view.dart';
import 'package:parkplatz_merker/pages/home_page.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _message(int i) => {
      'app': 'WhatsApp Business',
      'from': 'Ein sehr langer Absendername in einer langen Gruppe $i',
      'text': 'Bin gleich da, wartest du am Eingang? ' * 5,
      'time': DateTime(2026, 1, 1, 8, i).millisecondsSinceEpoch,
      'canReply': i == 0,
    };

Widget _view(
  int count, {
  bool testing = false,
  void Function(int)? onSpeak,
  void Function(int)? onReply,
}) =>
    MaterialApp(
      home: DriveView(
        testing: testing,
        apps: const [(package: 'de.blitzer', label: 'Blitzer.de PLUS')],
        messages: [for (var i = 0; i < count; i++) _message(i)],
        onOpenApp: (_, _) {},
        onTest: () {},
        onEnd: () {},
        onShowParking: () {},
        onSpeak: onSpeak ?? (_) {},
        onReply: onReply ?? (_) {},
      ),
    );

void main() {
  for (final size in const [Size(400, 800), Size(800, 400), Size(360, 640), Size(640, 360)]) {
    for (final count in [0, 3]) {
      testWidgets('DriveView ohne Overflow bei $size mit $count Nachrichten', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        var spoken = -1;
        await tester.pumpWidget(_view(count, onSpeak: (i) => spoken = i));
        expect(find.text('Fahrmodus aktiv'), findsOneWidget);
        expect(find.text('Blitzer.de PLUS'), findsOneWidget);
        expect(
          find.text('Noch keine Nachrichten auf dieser Fahrt.'),
          count == 0 ? findsOneWidget : findsNothing,
        );
        for (final button in find.byType(FilledButton).evaluate()) {
          expect(button.size!.height, greaterThanOrEqualTo(64));
        }
        if (count > 0) {
          final first = find.textContaining('lange' 'n Gruppe 0');
          await tester.scrollUntilVisible(first, 100, scrollable: find.byType(Scrollable).last);
          await tester.ensureVisible(first);
          await tester.pumpAndSettle();
          await tester.tap(first);
          expect(spoken, 0);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('„Antworten“ nur bei Nachrichten mit Antwort-Funktion', (tester) async {
    var replied = -1;
    await tester.pumpWidget(_view(2, onReply: (i) => replied = i));
    final button = find.text('Antworten');
    await tester.scrollUntilVisible(button, 100, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button, findsOneWidget);
    await tester.tap(button);
    expect(replied, 0);
  });

  testWidgets('DriveView zeigt im Test „Test beenden“', (tester) async {
    await tester.pumpWidget(_view(0, testing: true));
    expect(find.text('Fahrmodus (Test)'), findsOneWidget);
    expect(find.text('Test beenden'), findsOneWidget);
    expect(find.text('Für diese Fahrt aus'), findsNothing);
  });

  testWidgets('Startseite wechselt zwischen Fahransicht und Parkplatz', (tester) async {
    var active = true;
    var paused = false;
    const channel = MethodChannel('parkplatz_merker/native');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'driveState') {
        return <Object?, Object?>{
          'session': true,
          'paused': paused,
          'active': active && !paused,
          'messages': <Object?>[],
        };
      }
      if (call.method == 'drivePause') paused = call.arguments as bool;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppController>.value(
        value: AppController(),
        child: const MaterialApp(home: HomePage()),
      ),
    );
    Future<void> settle() async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await settle();
    expect(find.byType(DriveView), findsOneWidget);

    await tester.tap(find.text('Parkplatz anzeigen'));
    await settle();
    expect(find.byType(DriveView), findsNothing);
    await tester.binding.handlePopRoute();
    await settle();
    expect(find.byType(DriveView), findsOneWidget);

    await tester.tap(find.text('Parkplatz anzeigen'));
    await settle();
    await tester.tap(find.text('Zurück zur Fahransicht'));
    await settle();
    expect(find.byType(DriveView), findsOneWidget);

    await tester.tap(find.text('Für diese Fahrt aus'));
    await settle();
    expect(find.text('Fahrmodus für diese Fahrt aus'), findsOneWidget);
    await tester.tap(find.text('Wieder an'));
    await settle();
    expect(find.byType(DriveView), findsOneWidget);

    active = false;
    await tester.pump(const Duration(seconds: 2));
    await settle();
    expect(find.byType(DriveView), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
