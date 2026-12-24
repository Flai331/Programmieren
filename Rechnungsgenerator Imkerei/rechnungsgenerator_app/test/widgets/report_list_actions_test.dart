import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/screens/report_list_screen.dart';
import 'package:beebrain/utils/feedback_report.dart';
import 'package:beebrain/utils/report_store.dart';
import 'package:beebrain/widgets/photo_viewer.dart';

/// Was man in der Fehlerliste mit einem Bericht tun kann.
///
/// Die Liste ist die Stelle, an der ein Fehler sein Ziel erreicht: Von hier
/// geht er zu Notion, in eine Mail oder in den Papierkorb. Geprüft wird
/// darum nicht, wie die Liste aussieht, sondern was die vier Knöpfe tun —
/// und vor allem, dass ein Bericht erst nach einer Rückfrage verschwindet.
void main() {
  late Directory ablage;

  /// Was die Zwischenablage zuletzt bekommen hat.
  String? kopiert;

  /// Womit das Teilen-Menü zuletzt gerufen wurde.
  Map<Object?, Object?>? geteilt;

  /// Welche Adresse zuletzt geöffnet werden sollte.
  String? geoeffnet;

  /// Steht `false`, tut die jeweilige Stelle so, als ginge sie nicht.
  var zwischenablageGeht = true;
  var mailAppDa = true;

  /// Wie viele Berichte dieser Test schon angelegt hat.
  ///
  /// Jeder bekommt eine Minute mehr: Die Liste sortiert nach Zeitpunkt, und
  /// bei gleicher Minute stünde die Reihenfolge nicht fest — ein Test, der
  /// „den obersten“ antippt, wäre dann aus Zufall grün.
  var angelegt = 0;

  const teilen = MethodChannel('dev.fluttercommunity.plus/share');
  const starten = MethodChannel('plugins.flutter.io/url_launcher');

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    kopiert = null;
    geteilt = null;
    geoeffnet = null;
    zwischenablageGeht = true;
    mailAppDa = true;
    angelegt = 0;

    ablage = await Directory.systemTemp.createTemp('beebrain-liste-wege');
    ReportStore.overrideDirectoryForTest(ablage);

    // Zwischenablage, Teilen-Menü und Mail-App gibt es im Test nicht —
    // hier stehen Attrappen, die festhalten, womit sie gerufen wurden.
    bote().setMockMethodCallHandler(SystemChannels.platform, (ruf) async {
      if (ruf.method != 'Clipboard.setData') return null;
      if (!zwischenablageGeht) {
        throw PlatformException(code: 'keine Zwischenablage');
      }
      kopiert = (ruf.arguments as Map)['text'] as String?;
      return null;
    });

    bote().setMockMethodCallHandler(teilen, (ruf) async {
      geteilt = ruf.arguments as Map<Object?, Object?>?;
      return 'dev.fluttercommunity.plus/share/success';
    });

    bote().setMockMethodCallHandler(starten, (ruf) async {
      if (ruf.method == 'canLaunch') return mailAppDa;
      if (ruf.method != 'launch') return null;
      geoeffnet = (ruf.arguments as Map)['url'] as String?;
      return mailAppDa;
    });
  });

  tearDown(() async {
    bote().setMockMethodCallHandler(SystemChannels.platform, null);
    bote().setMockMethodCallHandler(teilen, null);
    bote().setMockMethodCallHandler(starten, null);
    ReportStore.overrideDirectoryForTest(null);
    await ablage.delete(recursive: true);
  });

  /// Legt einen Bericht ab.
  Future<void> legeAn(String id, String titel, {bool selbstBemerkt = false}) {
    return ReportStore.save(
      FeedbackReport(
        id: id,
        createdAt: DateTime(
          2026,
          12,
          23,
          20,
          15,
        ).add(Duration(minutes: angelegt++)),
        title: titel,
        note: 'Beschreibung zu $titel',
        log: '[20:15:01] SCREEN: Völker',
        appVersion: '109',
        os: 'android 13',
        screen: 'Völker',
        isAutoError: selbstBemerkt,
      ),
    );
  }

  /// Lässt die echte Uhr laufen, damit Lesen von der Platte durchkommt.
  ///
  /// In einem Widget-Test steht die Uhr, die Liste holt ihre Berichte aber
  /// wirklich von der Platte — und was bei gestellter Uhr angestoßen wird,
  /// kommt nie zurück.
  Future<void> atemHolen(WidgetTester tester) async {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
  }

  /// Baut die Liste auf, nachdem [vorher] die Berichte abgelegt hat.
  Future<void> listeAufbauen(
    WidgetTester tester,
    Future<void> Function() vorher,
  ) async {
    await tester.runAsync(() async {
      await vorher();
      await tester.pumpWidget(const MaterialApp(home: ReportListScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    });
    await tester.pump();
  }

  /// Tippt auf etwas und lässt die Platte danach zu Wort kommen.
  ///
  /// Der Fingertipp gehört mit in [WidgetTester.runAsync]: Hinter jedem der
  /// vier Knöpfe steht eine Kette aus Schreiben und Lesen auf der Platte —
  /// kopieren, Kennzeichen setzen, Liste neu holen. Was die Liste bei
  /// gestellter Uhr anstößt, kommt nie zurück, und sie bliebe für immer auf
  /// dem Ladekringel stehen.
  Future<void> tippen(WidgetTester tester, Finder was) async {
    await tester.runAsync(() async {
      await tester.tap(was);
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await atemHolen(tester);
  }

  /// Die abgelegten Berichte — gelesen wird mit echter Uhr.
  Future<List<FeedbackReport>> berichte(WidgetTester tester) async {
    var alle = const <FeedbackReport>[];
    await tester.runAsync(() async => alle = await ReportStore.list());
    return alle;
  }

  group('Ein Bild groß ansehen', () {
    /// Legt einen Bericht mit Bildern ab.
    ///
    /// Die Dateien müssen nur dasein, nicht lesbar sein: Die Liste prüft
    /// mit `exists()`, und `flutter_test` dekodiert ohnehin kein Bild von
    /// der Platte.
    Future<void> legeAnMitBildern(String id, String titel,
        List<String> namen) async {
      for (final name in namen) {
        await File('${ablage.path}/$name').writeAsString('x');
      }
      await ReportStore.save(FeedbackReport(
        id: id,
        createdAt: DateTime(2026, 12, 23, 20, 15)
            .add(Duration(minutes: angelegt++)),
        title: titel,
        note: 'Beschreibung zu $titel',
        log: '[20:15:01] SCREEN: Völker',
        appVersion: '111',
        os: 'android 13',
        screen: 'Völker',
        photoNames: namen,
      ));
    }

    /// Macht das Blatt eines Berichts auf.
    Future<void> blattAufmachen(WidgetTester tester, String titel) =>
        tippen(tester, find.text(titel));

    testWidgets('jedes Vorschaubild lässt sich antippen', (tester) async {
      await listeAufbauen(tester,
          () => legeAnMitBildern('r1', 'Mit Bildern', ['a.jpg', 'b.jpg']));
      await blattAufmachen(tester, 'Mit Bildern');

      // Zwei Bilder, zwei Knöpfe – und jeder hat etwas zu tun.
      final knoepfe = tester.widgetList<InkWell>(find.byType(InkWell)).where(
          (w) => w.borderRadius == BorderRadius.circular(8) && w.onTap != null);
      expect(knoepfe.length, 2);
    });

    testWidgets('das zweite Bild macht den Betrachter beim zweiten auf',
        (tester) async {
      await listeAufbauen(tester,
          () => legeAnMitBildern('r1', 'Mit Bildern', ['a.jpg', 'b.jpg']));
      await blattAufmachen(tester, 'Mit Bildern');

      // Angetippt wird über den Knopf selbst: Weil kein Bild wirklich
      // geladen wird, steht an seiner Stelle nichts, worauf ein Finger
      // träfe – der Weg dahinter ist derselbe.
      final zweiter = tester
          .widgetList<InkWell>(find.byType(InkWell))
          .where((w) =>
              w.borderRadius == BorderRadius.circular(8) && w.onTap != null)
          .elementAt(1);
      await tester.runAsync(() async {
        zweiter.onTap!();
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(find.byType(PhotoViewer), findsOneWidget);
      expect(find.text('Bild 2 von 2'), findsOneWidget);
    });

    testWidgets('ein Bericht ohne Bilder hat auch keinen Knopf',
        (tester) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Ohne Bilder'));
      await blattAufmachen(tester, 'Ohne Bilder');

      final knoepfe = tester.widgetList<InkWell>(find.byType(InkWell)).where(
          (w) => w.borderRadius == BorderRadius.circular(8) && w.onTap != null);
      expect(knoepfe, isEmpty);
    });
  });

  group('Die leere Liste', () {
    testWidgets('sagt, dass noch nichts da ist', (tester) async {
      await listeAufbauen(tester, () async {});

      expect(find.text('Keine Fehlerberichte'), findsOneWidget);
      expect(find.textContaining('bleiben erhalten'), findsOneWidget);
      expect(find.byType(Card), findsNothing);
    });
  });

  group('Die Liste mit Berichten', () {
    testWidgets('zeigt jeden Bericht mit seiner Beschreibung', (tester) async {
      await listeAufbauen(tester, () async {
        await legeAn('r1', 'Erster Fehler');
        await legeAn('r2', 'Zweiter Fehler');
      });

      expect(find.text('Erster Fehler'), findsOneWidget);
      expect(find.text('Zweiter Fehler'), findsOneWidget);
      expect(find.text('Beschreibung zu Erster Fehler'), findsOneWidget);
    });

    testWidgets('kennzeichnet den selbst bemerkten Fehler anders', (
      tester,
    ) async {
      // Am Zeichen sieht Klaas, ob er den Fehler gemeldet hat oder ob die
      // App ihn von sich aus bemerkt hat.
      await listeAufbauen(tester, () async {
        await legeAn('r1', 'Gemeldet');
        await legeAn('r2', 'Selbst bemerkt', selbstBemerkt: true);
      });

      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.byIcon(Icons.bug_report_outlined), findsOneWidget);
    });

    testWidgets('zeigt erst nach dem Weggeben einen Haken', (tester) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      expect(find.byIcon(Icons.check_circle_outline), findsNothing);

      await tippen(tester, find.text('Kopieren'));

      expect(
        find.byIcon(Icons.check_circle_outline),
        findsOneWidget,
        reason: 'der Bericht gilt jetzt als weggeschickt',
      );
    });
  });

  group('Kopieren', () {
    testWidgets('legt den ganzen Berichtstext in die Zwischenablage', (
      tester,
    ) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.text('Kopieren'));

      expect(kopiert, contains('Erster Fehler'));
      expect(kopiert, contains('📋 PROTOKOLL'));
      expect(find.text('✓ In die Zwischenablage kopiert'), findsOneWidget);
    });

    testWidgets('sagt es, wenn es nicht geht', (tester) async {
      // Ohne diese Meldung stünde Klaas vor einer Liste, in der sich nichts
      // tut, und wüsste nicht, ob der Text nun irgendwo liegt.
      zwischenablageGeht = false;
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.text('Kopieren'));

      expect(find.text('✗ Kopieren fehlgeschlagen'), findsOneWidget);
      expect(
        find.byIcon(Icons.check_circle_outline),
        findsNothing,
        reason: 'was nicht kopiert wurde, gilt nicht als weggeschickt',
      );
    });
  });

  group('Teilen', () {
    testWidgets('gibt Titel und Text an das Teilen-Menü weiter', (
      tester,
    ) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.text('Teilen'));

      expect(geteilt?['subject'], '[BeeBrain] Erster Fehler');
      expect(geteilt?['text'], contains('Erster Fehler'));
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });
  });

  group('Mail', () {
    testWidgets('öffnet die Mail-App mit Betreff und Text', (tester) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.text('Mail'));

      expect(geoeffnet, startsWith('mailto:'));
      expect(geoeffnet, contains('BeeBrain'));
      expect(find.textContaining('vorbereitet'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });

    testWidgets('sagt es, wenn keine Mail-App da ist', (tester) async {
      // Früher galt der Bericht auch dann als versendet — und Klaas hätte
      // auf eine Antwort gewartet, die nie kommen konnte.
      mailAppDa = false;
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.text('Mail'));

      expect(find.textContaining('Keine E-Mail-App gefunden'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    });
  });

  group('Einen Bericht löschen', () {
    testWidgets('fragt mit dem Titel nach', (tester) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.byTooltip('Löschen'));

      expect(find.text('Bericht löschen'), findsOneWidget);
      expect(
        find.textContaining('„Erster Fehler“ wirklich löschen?'),
        findsOneWidget,
      );
    });

    testWidgets('lässt ihn stehen, wenn man abbricht', (tester) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.byTooltip('Löschen'));
      await tippen(tester, find.text('Abbrechen'));

      expect(find.text('Erster Fehler'), findsOneWidget);
      expect(await berichte(tester), hasLength(1));
    });

    testWidgets('nimmt nur ihn weg, nicht die anderen', (tester) async {
      await listeAufbauen(tester, () async {
        await legeAn('r1', 'Erster Fehler');
        await legeAn('r2', 'Zweiter Fehler');
      });

      // Die Liste zeigt den neuesten zuerst — das ist „Zweiter Fehler“.
      await tippen(tester, find.byTooltip('Löschen').first);
      await tippen(tester, find.text('Löschen').last);

      expect(find.text('Zweiter Fehler'), findsNothing);
      expect(find.text('Erster Fehler'), findsOneWidget);
      expect((await berichte(tester)).single.id, 'r1');
    });
  });

  group('Alle Berichte löschen', () {
    testWidgets('sagt vorher, dass es nicht rückgängig geht', (tester) async {
      await listeAufbauen(tester, () async => legeAn('r1', 'Erster Fehler'));

      await tippen(tester, find.byTooltip('Alle löschen'));

      expect(find.text('Alle Berichte löschen'), findsOneWidget);
      expect(find.textContaining('nicht rückgängig'), findsOneWidget);
    });

    testWidgets('lässt alles stehen, wenn man abbricht', (tester) async {
      await listeAufbauen(tester, () async {
        await legeAn('r1', 'Erster Fehler');
        await legeAn('r2', 'Zweiter Fehler');
      });

      await tippen(tester, find.byTooltip('Alle löschen'));
      await tippen(tester, find.text('Abbrechen'));

      expect(await berichte(tester), hasLength(2));
      expect(find.text('Erster Fehler'), findsOneWidget);
    });

    testWidgets('leert die Liste, wenn man zustimmt', (tester) async {
      await listeAufbauen(tester, () async {
        await legeAn('r1', 'Erster Fehler');
        await legeAn('r2', 'Zweiter Fehler');
      });

      await tippen(tester, find.byTooltip('Alle löschen'));
      await tippen(tester, find.text('Alle löschen').last);

      expect(await berichte(tester), isEmpty);
      expect(find.text('Keine Fehlerberichte'), findsOneWidget);
    });
  });
}
