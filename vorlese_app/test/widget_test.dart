import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vorlese_app/main.dart';

void main() {
  testWidgets('zeigt Berechtigungen und startet den Testlauf', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return switch (call.method) {
        'status' => {'microphone': true, 'permanent': true, 'service': true},
        'log' => 'Kopfzeile',
        _ => null,
      };
    });

    await tester.pumpWidget(const VorleserApp());
    await tester.pumpAndSettle();

    expect(find.text('Benachrichtigungszugriff'), findsOneWidget);
    expect(find.text('Erlauben'), findsNWidgets(4));
    expect(find.text('Dauerdienst beenden'), findsOneWidget);

    final button = find.text('Testlauf in 20 s');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(
      calls.any((c) => c.method == 'testRun' && c.arguments == 20),
      isTrue,
    );
  });
}
