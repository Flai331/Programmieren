import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parkplatz_merker/pages/drive_page.dart';

void main() {
  testWidgets('Fahrmodus-Seite zeigt Einstellungen und speichert Änderungen', (tester) async {
    Object? saved;
    const channel = MethodChannel('parkplatz_merker/native');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'driveApps':
          return [
            {'package': 'com.whatsapp', 'label': 'WhatsApp'},
          ];
        case 'setDriveConfig':
          saved = call.arguments;
          return null;
        case 'listApps':
          return <Object?>[];
        case 'getNativeStatus':
          return <Object?, Object?>{};
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(home: DrivePage()));
    await tester.pumpAndSettle();
    expect(find.text('Testnachricht'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect((saved as Map)['enabled'], true);

    await tester.scrollUntilVisible(find.text('Freihändig fragen'), 200);
    await tester.ensureVisible(find.text('Freihändig fragen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Freihändig fragen'));
    await tester.pumpAndSettle();
    expect(((saved as Map)['reply'] as Map)['handsFree'], false);

    await tester.scrollUntilVisible(find.text('Große Schrift'), 300);
    expect(tester.takeException(), isNull);
  });
}
