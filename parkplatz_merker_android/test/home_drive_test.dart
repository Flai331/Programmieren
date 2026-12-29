import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkplatz_merker/controller.dart';
import 'package:parkplatz_merker/pages/home_page.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Startseite zeigt den Fahrmodus-Hinweis', (tester) async {
    var active = true;
    var paused = false;
    const channel = MethodChannel('parkplatz_merker/native');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'driveState') {
        return <Object?, Object?>{
          'session': true,
          'paused': paused,
          'testing': false,
          'active': active && !paused,
        };
      }
      if (call.method == 'drivePause') paused = call.arguments as bool;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(360, 340);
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
    expect(find.text('Noch keine Nachrichten auf dieser Fahrt.'), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await settle();
    await tester.tap(find.text('Parkplatz anzeigen'));
    await settle();
    expect(find.text('Fahrmodus läuft'), findsOneWidget);

    await tester.tap(find.text('Für diese Fahrt aus'));
    await settle();
    expect(find.text('Fahrmodus für diese Fahrt aus'), findsOneWidget);
    await tester.tap(find.text('Wieder an'));
    await settle();
    expect(find.text('Noch keine Nachrichten auf dieser Fahrt.'), findsOneWidget);

    active = false;
    await tester.pump(const Duration(seconds: 2));
    await settle();
    expect(find.text('Noch keine Nachrichten auf dieser Fahrt.'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
