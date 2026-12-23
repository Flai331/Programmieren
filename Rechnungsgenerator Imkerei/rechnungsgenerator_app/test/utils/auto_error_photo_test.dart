import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/utils/feedback_report.dart';
import 'package:beebrain/utils/feedback_service.dart';
import 'package:beebrain/utils/report_store.dart';

/// Ein Fehler, den die App selbst bemerkt, bekommt auch ein Bild.
///
/// Bis Build 107 legte die App einen selbst bemerkten Fehler still ab —
/// Protokoll, Seite, System, aber kein Bild. Gerade dort zählt es am
/// meisten: Bei einem Fehler, den niemand gemeldet hat, steht hinterher
/// auch niemand da, der sagen könnte, was auf dem Bildschirm stand.
void main() {
  /// Ein winziges, gültiges PNG.
  const einPixel =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
      'z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

  late Directory ablage;
  late Directory quelle;

  /// Legt ein frisches Bild an und liefert seinen Pfad.
  Future<String> neuesBild(String name) async {
    final datei = File('${quelle.path}/$name');
    await datei.writeAsBytes(base64Decode(einPixel));
    return datei.path;
  }

  setUp(() async {
    FeedbackService.clearLogsForTests();
    ablage = await Directory.systemTemp.createTemp('beebrain-auto-ablage');
    quelle = await Directory.systemTemp.createTemp('beebrain-auto-quelle');
    ReportStore.overrideDirectoryForTest(ablage);
  });

  tearDown(() async {
    // Erst auslaufen lassen: `logError` legt nebenher ab, ohne dass der
    // Aufrufer darauf wartet. Fällt das Override davor weg, sucht die
    // nachlaufende Ablage das echte Dokumentenverzeichnis des Geräts — das
    // gibt es im Test nicht, und die Meldung darüber steht dann mitten im
    // Lauf des nächsten Tests.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    FeedbackService.captureForTests = null;
    FeedbackService.clearLogsForTests();
    ReportStore.overrideDirectoryForTest(null);
    await ablage.delete(recursive: true);
    await quelle.delete(recursive: true);
  });

  /// Wartet, bis die Ablage so viele Berichte hat — [FeedbackService.logError]
  /// legt nebenher ab, ohne dass der Aufrufer darauf wartet.
  Future<List<FeedbackReport>> warteAufBerichte(int anzahl) async {
    for (var i = 0; i < 200; i++) {
      final alle = await ReportStore.list();
      if (alle.length >= anzahl) return alle;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return ReportStore.list();
  }

  group('Der still abgelegte Fehler', () {
    test('bekommt ein Bild', () async {
      FeedbackService.captureForTests = () async => neuesBild('abzug.png');

      FeedbackService.logError('Kein Platz mehr auf dem Gerät',
          context: 'Sicherung schreiben');
      final alle = await warteAufBerichte(1);

      expect(alle, hasLength(1));
      expect(alle.single.isAutoError, isTrue);
      expect(alle.single.hasPhotos, isTrue,
          reason: 'sonst weiß hinterher niemand, was auf dem Schirm stand');

      // Das Bild liegt in der Berichts-Ablage, nicht mehr nur im
      // Zwischenverzeichnis, das das System jederzeit leeren darf.
      final pfade = await ReportStore.photoPaths(alle.single);
      expect(pfade, hasLength(1));
      expect(File(pfade.single).parent.path, ablage.path);
    });

    test('geht auch ohne Bild durch', () async {
      // Auf Web und Windows kommt keins zurück, und während eines
      // Malvorgangs kann die Aufnahme misslingen. Der Bericht muss
      // trotzdem abgelegt werden — er ist auch ohne Bild etwas wert.
      FeedbackService.captureForTests = () async => null;

      FeedbackService.logError('Netzwerk weg');
      final alle = await warteAufBerichte(1);

      expect(alle, hasLength(1));
      expect(alle.single.hasPhotos, isFalse);
    });

    test('nimmt das Bild erst auf, wenn er wirklich abgelegt wird', () async {
      // Derselbe Fehler binnen 30 Sekunden wird nur einmal abgelegt. Dann
      // darf auch nur einmal aufgenommen werden: Ein Malvorgang je Fehler
      // in einer Schleife wäre teuer.
      var aufnahmen = 0;
      FeedbackService.captureForTests = () async {
        aufnahmen++;
        return neuesBild('abzug$aufnahmen.png');
      };

      FeedbackService.logError('Immer derselbe Fehler');
      await warteAufBerichte(1);
      FeedbackService.logError('Immer derselbe Fehler');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(aufnahmen, 1);
      expect(await ReportStore.list(), hasLength(1));
    });
  });

  group('Alte Bilder räumen sich weg', () {
    /// Legt [anzahl] Berichte mit je einem Bild an, der älteste zuerst.
    Future<void> legeAn(int anzahl) async {
      for (var i = 0; i < anzahl; i++) {
        final id = 'r${i.toString().padLeft(2, '0')}';
        final name = await ReportStore.adoptPhoto(
            await neuesBild('$id.png'), id, 0);
        await ReportStore.save(FeedbackReport(
          id: id,
          createdAt: DateTime(2026, 12, 1).add(Duration(minutes: i)),
          title: 'Fehler $id',
          log: '',
          appVersion: '108',
          os: 'android 13',
          photoNames: name == null ? const [] : [name],
        ));
      }
    }

    test('die jüngsten behalten ihr Bild, die älteren nur den Text',
        () async {
      await legeAn(5);

      await ReportStore.prunePhotosTo(2);
      final alle = await ReportStore.list();

      // `list` gibt die neuesten zuerst.
      expect(alle.map((r) => r.id).toList(),
          ['r04', 'r03', 'r02', 'r01', 'r00']);
      expect(alle.take(2).every((r) => r.hasPhotos), isTrue);
      expect(alle.skip(2).any((r) => r.hasPhotos), isFalse);

      // Der Text bleibt vollständig stehen — nur das Bild ist weg.
      expect(alle.last.title, 'Fehler r00');
    });

    test('der Name verschwindet mit dem Bild', () async {
      // Sonst stünde in der Liste weiter „1 Bild(er)" an einer Stelle, an
      // der nichts mehr liegt.
      await legeAn(3);

      await ReportStore.prunePhotosTo(1);
      final alt = (await ReportStore.list()).last;

      expect(alt.photoNames, isEmpty);
      expect(File('${ablage.path}/r00-0.png').existsSync(), isFalse);
      expect(File('${ablage.path}/r02-0.png').existsSync(), isTrue,
          reason: 'das jüngste Bild bleibt liegen');
    });

    test('ein zweiter Lauf stolpert nicht', () async {
      await legeAn(3);

      await ReportStore.prunePhotosTo(1);
      await ReportStore.prunePhotosTo(1);

      expect((await ReportStore.list()).where((r) => r.hasPhotos), hasLength(1));
    });

    test('ein neuer Fehler räumt die alten Bilder selbst weg', () async {
      // Nicht `prunePhotosTo` von Hand gerufen: Geprüft wird, dass der
      // Dienst beim Ablegen selbst aufräumt. Täte er es nicht, wüchse die
      // Ablage mit jedem selbst bemerkten Fehler um ein paar hundert
      // Kilobyte weiter, ohne dass jemand davon erführe.
      await legeAn(21);
      FeedbackService.captureForTests = () async => neuesBild('neu.png');

      FeedbackService.logError('Noch ein Fehler');
      await warteAufBerichte(22);

      // Das Aufräumen läuft erst nach dem Ablegen, darum noch einmal
      // warten — diesmal auf die Zahl der Bilder.
      var mitBild = 0;
      for (var i = 0; i < 200; i++) {
        mitBild =
            (await ReportStore.list()).where((r) => r.hasPhotos).length;
        if (mitBild <= 20) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      // Die Grenze im Dienst steht auf 20.
      expect(mitBild, 20);
    });

    test('mit weniger Berichten als der Grenze bleibt alles liegen',
        () async {
      await legeAn(2);

      await ReportStore.prunePhotosTo(20);

      expect((await ReportStore.list()).every((r) => r.hasPhotos), isTrue);
    });
  });
}
