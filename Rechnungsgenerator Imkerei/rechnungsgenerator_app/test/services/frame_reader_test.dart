import 'package:beebrain/services/bucket_scan_service.dart';
import 'package:beebrain/services/code_scan_service.dart';
import 'package:beebrain/services/frame_reader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was der Sucher aus einem Bild macht – ohne Kamera und ohne ML Kit.
///
/// Das ist der Teil, der entscheidet, ob der richtige Eimer aufgeht: die
/// Doppelbestätigung und der Satz, der dabei dasteht. Ob ML Kit die
/// Handschrift überhaupt trifft, sagt ausschließlich das Gerät, und hier
/// wird es nicht behauptet.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Eine Lesung, wie ML Kit sie liefern würde.
  BucketScanReading lesung(String text) => BucketScanReading(
        rawText: text,
        fragments: [text.replaceAll(RegExp(r'\s+'), '')],
      );

  group('Zweimal dasselbe, dann erst', () {
    test('Einmal reicht nicht', () {
      final wache = RepeatGuard();
      expect(wache.sieht('FR-26-002'), isNull);
    });

    test('Zweimal reicht', () {
      final wache = RepeatGuard();
      wache.sieht('FR-26-002');
      expect(wache.sieht('FR-26-002'), 'FR-26-002');
    });

    test('Ein anderer Code dazwischen fängt neu an', () {
      // Sonst bestätigte sich ein Code, der nur zufällig zweimal
      // vorkam – mit einem ganz anderen dazwischen.
      final wache = RepeatGuard();
      wache.sieht('FR-26-002');
      wache.sieht('SO-26-007');
      expect(wache.sieht('FR-26-002'), isNull);
    });

    test('Ein Fehlschlag dazwischen fängt neu an', () {
      // Zwei Treffer mit einem Blick weg dazwischen sind keine
      // Bestätigung, sondern zwei einzelne Lesungen.
      final wache = RepeatGuard();
      wache.sieht('FR-26-002');
      wache.sieht(null);
      expect(wache.sieht('FR-26-002'), isNull);
    });

    test('Danach rastet es weiter ein, nicht nur einmal', () {
      final wache = RepeatGuard();
      wache.sieht('FR-26-002');
      expect(wache.sieht('FR-26-002'), 'FR-26-002');
      expect(wache.sieht('FR-26-002'), 'FR-26-002');
    });

    test('Wie oft es nötig ist, steht an einer Stelle', () {
      final wache = RepeatGuard(noetig: 3);
      wache.sieht('A');
      expect(wache.sieht('A'), isNull);
      expect(wache.sieht('A'), 'A');
    });
  });

  group('Was im Sucher steht', () {
    late BucketCodeFrameReader leser;

    setUp(() {
      leser = BucketCodeFrameReader(codes: const ['FR-26-002', 'SO-26-007']);
    });

    test('Nichts im Bild: weitersuchen, ohne etwas zu sagen', () {
      final folge = leser.entscheide(const BucketScanReading.empty());
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, isNull);
    });

    test('Gelesen, aber kein Eimer dazu: es steht da, was gelesen wurde',
        () {
      // Der Satz ist die Diagnose: Steht hier nie etwas, liegt es an der
      // Erkennung. Steht hier Text und trotzdem kein Treffer, liegt es
      // am Abgleich.
      final folge = leser.entscheide(lesung('Butterbrot'));
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, contains('Butterbrot'));
      expect(folge.hinweis, contains('kein'));
    });

    test('Der erste Treffer bittet ums Halten, er rastet nicht ein', () {
      final folge = leser.entscheide(lesung('FR-26-002'));
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, contains('FR-26-002'));
    });

    test('Der zweite Treffer rastet ein', () {
      leser.entscheide(lesung('FR-26-002'));
      final folge = leser.entscheide(lesung('FR-26-002'));
      expect(folge.nehmen, isTrue);
      expect(folge.wert, 'FR-26-002');
    });

    test('Zwei Treffer mit einem leeren Bild dazwischen rasten nicht ein',
        () {
      leser.entscheide(lesung('FR-26-002'));
      leser.entscheide(const BucketScanReading.empty());
      final folge = leser.entscheide(lesung('FR-26-002'));
      expect(folge.nehmen, isFalse);
    });

    test('Ein verwackeltes O statt der Null findet trotzdem den Eimer', () {
      // Genau dafür ist der Abgleich da: Die App kennt alle vergebenen
      // Codes, also muss sie keinen Freitext entziffern.
      leser.entscheide(lesung('FR-26-OO2'));
      final folge = leser.entscheide(lesung('FR-26-OO2'));
      expect(folge.wert, 'FR-26-002');
    });

    test('Kommen mehrere in Frage, rastet nichts ein', () {
      // Die verwischte mittlere Ziffer: `SO-042` liegt von `SO-041` und
      // `SO-043` gleich weit weg. Den ersten zu nehmen wäre geraten, und
      // der falsche Eimer bucht still auf den falschen Honig.
      final zwei = BucketCodeFrameReader(codes: const ['SO-041', 'SO-043']);
      zwei.entscheide(lesung('SO-042'));
      final folge = zwei.entscheide(lesung('SO-042'));
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, contains('näher ran'));
    });

    test('Läuft die Erkennung nicht, steht genau das da', () {
      // Nicht „kein Code gefunden": Dem Imker hilft kein besseres Licht,
      // wenn gar nichts läuft.
      final folge =
          leser.entscheide(const BucketScanReading.failed('PlatformException'));
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, contains('Texterkennung'));
      expect(folge.hinweis, isNot(contains('Gelesen')));
    });

    test('Ein Fehlschlag setzt eine begonnene Bestätigung zurück', () {
      leser.entscheide(lesung('FR-26-002'));
      leser.entscheide(const BucketScanReading.failed('weg'));
      final folge = leser.entscheide(lesung('FR-26-002'));
      expect(folge.nehmen, isFalse);
    });

    test('Ohne vergebene Codes rastet nichts ein', () {
      final leer = BucketCodeFrameReader(codes: const []);
      leer.entscheide(lesung('FR-26-002'));
      final folge = leer.entscheide(lesung('FR-26-002'));
      expect(folge.nehmen, isFalse);
    });

    test('Viel Text im Bild wird gekürzt, nicht in die Zeile gequetscht',
        () {
      final folge = leser.entscheide(lesung(
          'Sommerblüte 2026 abgefüllt am Donnerstag im grossen Kessel'));
      expect(folge.hinweis!.length, lessThan(60));
      expect(folge.hinweis, contains('…'));
    });
  });

  group('Der QR-Leser, mit gefälschter Erkennung', () {
    // Der QR-Weg ist seit Build 38 auf dem Gerät. Hier steht, dass der
    // Umbau auf die Leser ihn nicht verändert hat — vor allem die eine
    // Regel, die den Sucher brauchbar macht: Stehen zwei Codes im Bild,
    // löst **nichts** aus. Den ersten zu nehmen wäre geraten.
    const kanal = MethodChannel('google_mlkit_barcode_scanning');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    Map<String, Object?> code(String wert) => {
          'type': 0,
          'format': 256,
          'displayValue': wert,
          'rawValue': wert,
          'rect': {'left': 0, 'top': 0, 'right': 1, 'bottom': 1},
          'points': <Object>[],
        };

    Future<FrameOutcome> liest(List<Map<String, Object?>> codes) {
      bote.setMockMethodCallHandler(kanal, (_) async => codes);
      return QrFrameReader().read(
        bytes: Uint8List(4),
        metadata: CodeScanService.metadataFor(
          width: 4,
          height: 1,
          rotationDegrees: 0,
          bytesPerRow: 4,
        )!,
      );
    }

    tearDown(() => bote.setMockMethodCallHandler(kanal, null));

    test('Kein Code im Bild: weitersuchen, ohne etwas zu sagen', () async {
      final folge = await liest([]);
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, isNull);
    });

    test('Genau einer: den nehmen, sofort', () async {
      // Anders als beim Eimer-Code: Ein QR-Code trägt eine Prüfsumme,
      // eine zweite Bestätigung brächte nichts als Wartezeit.
      final folge = await liest([code('eimer-42')]);
      expect(folge.wert, 'eimer-42');
    });

    test('Zwei im Bild: es löst nichts aus, und es steht da warum',
        () async {
      final folge = await liest([code('eimer-42'), code('eimer-43')]);
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, contains('Mehrere Codes'));
    });

    test('Bricht die Erkennung weg, wird weitergesucht', () async {
      // Im Strom käme die Meldung fünfmal je Sekunde. Beim Foto wird sie
      // gemeldet, hier nicht.
      bote.setMockMethodCallHandler(kanal, (_) async {
        throw PlatformException(code: 'error');
      });
      final folge = await QrFrameReader().read(
        bytes: Uint8List(4),
        metadata: CodeScanService.metadataFor(
          width: 4,
          height: 1,
          rotationDegrees: 0,
          bytesPerRow: 4,
        )!,
      );
      expect(folge.nehmen, isFalse);
      expect(folge.hinweis, isNull);
    });
  });

  group('Der Sucher sagt, wofür er da ist', () {
    test('QR heißt QR', () {
      final leser = QrFrameReader();
      expect(leser.titel, 'Scannen');
      expect(leser.aufforderung, 'Code hinhalten');
    });

    test('Der Eimer-Leser heißt anders – sonst sieht es gleich aus', () {
      final leser = BucketCodeFrameReader(codes: const []);
      expect(leser.titel, isNot(QrFrameReader().titel));
      expect(leser.aufforderung, isNotEmpty);
    });
  });
}
