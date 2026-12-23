import 'package:beebrain/main.dart' show appProviders;
import 'package:beebrain/services/services.dart' show ConnectivityService;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Die Dienste der App dürfen beim Abbau nicht entsorgt werden.
///
/// `ConnectivityService` ist ein Singleton: `ConnectivityService()` gibt
/// immer dieselbe Instanz zurück. Hing sie an einem
/// `ChangeNotifierProvider(create: …)`, entsorgte der Provider sie beim
/// Abbau — und weil es keine zweite gibt, warf danach jeder Zugriff
/// „A ConnectivityService was used after being disposed". Am Gerät fiel
/// das auf, sobald jemand den Bildschirm „Mehr" ein zweites Mal öffnete.
void main() {
  testWidgets('die Dienste überleben einen Abbau der App', (tester) async {
    Widget rahmen() => MaterialApp(
          home: MultiProvider(
            providers: appProviders(),
            child: Builder(
              builder: (context) => Text(
                context.watch<ConnectivityService>().isOnline ? 'an' : 'aus',
              ),
            ),
          ),
        );

    await tester.pumpWidget(rahmen());
    expect(tester.takeException(), isNull);

    // Alles abbauen — hier würde `create` den Dienst entsorgen.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // Und noch einmal aufbauen: Der Dienst muss weiter antworten.
    await tester.pumpWidget(rahmen());
    expect(tester.takeException(), isNull,
        reason: 'der Dienst wurde beim Abbau entsorgt');
    expect(find.byType(Text), findsOneWidget);
  });
}
