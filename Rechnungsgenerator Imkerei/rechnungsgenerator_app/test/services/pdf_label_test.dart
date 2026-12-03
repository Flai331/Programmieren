import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/pdf_label_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Etikettenbogen.
///
/// Zwei Dinge sind hier festgenagelt, und beide fallen sonst erst beim
/// Ausdruck auf:
///
/// 1. **Die Blattzahl.** Zehn Etiketten sind ein Blatt, elf sind zwei. Mit
///    `>` statt `>=` beim Aufrunden wäre das elfte Etikett verschwunden —
///    und zwar lautlos.
/// 2. **Der Klartext.** Ein Aufkleber, den nur ein Handy lesen kann, ist im
///    Keller nichts wert. [LabelSpec] nimmt ihn darum nicht als Wunsch,
///    sondern als Bedingung.
///
/// Ohne Drucker **nicht** prüfbar: ob 30 mm QR-Code im Kellerlicht und aus
/// einem halben Meter wirklich gelesen werden. Das sagt der erste Ausdruck,
/// und die Zahl steht an einer Stelle.
void main() {
  // Für rootBundle: die Schriften kommen aus dem Asset-Bündel.
  TestWidgetsFlutterBinding.ensureInitialized();

  LabelSpec etikett(int i) => LabelSpec(
        value: 'SO-26-${i.toString().padLeft(3, '0')}',
        title: 'SO-26-${i.toString().padLeft(3, '0')}',
        subtitle: 'Sommerblüte · 2026',
      );

  List<LabelSpec> soviele(int n) =>
      List.generate(n, (i) => etikett(i + 1), growable: false);

  group('Wie viele Blätter', () {
    test('ein Bogen hält zehn', () {
      expect(PdfLabelService.perSheet, 10);
    });

    test('nichts ergibt kein Blatt', () {
      // Ein leeres Blatt hat niemand bestellt.
      expect(PdfLabelService.sheetsFor(0), 0);
      expect(PdfLabelService.sheetsFor(-3), 0);
    });

    test('eins bis zehn sind ein Blatt', () {
      for (var n = 1; n <= 10; n++) {
        expect(PdfLabelService.sheetsFor(n), 1, reason: '$n Etiketten');
      }
    });

    test('elf sind zwei — hier liegt die Grenze', () {
      expect(PdfLabelService.sheetsFor(11), 2);
      expect(PdfLabelService.sheetsFor(20), 2);
      expect(PdfLabelService.sheetsFor(21), 3);
    });
  });

  group('Wie aufgeteilt wird', () {
    test('zehn bleiben zusammen', () {
      final blaetter = PdfLabelService.chunk(soviele(10));
      expect(blaetter, hasLength(1));
      expect(blaetter.single, hasLength(10));
    });

    test('elf gehen auf zwei, und das zweite bleibt unvollständig', () {
      // Aufgefüllt wird nicht: Ein erfundenes zwölftes Etikett wäre ein
      // Aufkleber, der auf nichts zeigt.
      final blaetter = PdfLabelService.chunk(soviele(11));
      expect(blaetter, hasLength(2));
      expect(blaetter.first, hasLength(10));
      expect(blaetter.last, hasLength(1));
    });

    test('die Reihenfolge bleibt', () {
      final blaetter = PdfLabelService.chunk(soviele(12));
      expect(blaetter.first.first.title, 'SO-26-001');
      expect(blaetter.first.last.title, 'SO-26-010');
      expect(blaetter.last.first.title, 'SO-26-011');
      expect(blaetter.last.last.title, 'SO-26-012');
    });

    test('ohne Etiketten gibt es kein Blatt', () {
      expect(PdfLabelService.chunk(const []), isEmpty);
    });
  });

  group('Der Klartext steht immer dabei', () {
    test('ein Etikett ohne Klartext kommt nicht durch', () {
      expect(() => LabelSpec(value: 'SO-26-042', title: ''),
          throwsArgumentError);
      expect(() => LabelSpec(value: 'SO-26-042', title: '   '),
          throwsArgumentError);
    });

    test('ein Etikett ohne Code kommt auch nicht durch', () {
      expect(() => LabelSpec(value: '  ', title: 'SO-26-042'),
          throwsArgumentError);
    });

    test('die zweite Zeile darf fehlen', () {
      // Beim Ort gibt es nichts weiter zu sagen als seinen Namen.
      final spec = LabelSpec(value: 'ort-ab12cd34', title: 'Keller Regal B3');
      expect(spec.subtitle, isEmpty);
    });
  });

  group('Was auf einem Etikett steht', () {
    test('beim Eimer: der Code groß, Sorte und Jahr klein', () {
      final spec = LabelSpec.forBucket(HoneyBucketModel(
        id: 'b1',
        code: 'SO-26-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14),
      ));
      // Der QR trägt denselben Code, der mit Permanentmarker auf dem Deckel
      // steht – gespeichert werden muss dafür nichts.
      expect(spec.value, 'SO-26-042');
      expect(spec.title, 'SO-26-042');
      expect(spec.subtitle, 'Sommerblüte · 2026');
    });

    test('beim Volk: die Bezeichnung, und der QR trägt die qr_id', () {
      final spec = LabelSpec.forHive(HiveModel(
        id: 'h1',
        number: 7,
        qrId: 'hive-ab12cd34',
        location: 'Hausstand',
        createdAt: DateTime(2026, 4, 1),
      ));
      expect(spec.value, 'hive-ab12cd34');
      // Der gebildete Name trägt die Nummer schon – ein „#7" davor wäre
      // sie ein zweites Mal, und am nächsten Stand eine andere.
      expect(spec.title, '7 Hausstand');
      expect(spec.subtitle, isEmpty);
    });

    test('beim Ort: der Name, und der Wert kommt mit', () {
      // Einen Ort gibt es in der Datenbank nicht, also trägt er keine
      // Kennung, die man ableiten könnte.
      final spec = LabelSpec.forPlace('Keller Regal B3', 'ort-ab12cd34');
      expect(spec.value, 'ort-ab12cd34');
      expect(spec.title, 'Keller Regal B3');
      expect(spec.subtitle, isEmpty);
    });
  });

  group('Das Dokument', () {
    test('zehn Etiketten ergeben eine Seite', () async {
      final doc = await PdfLabelService().labelSheet(soviele(10));
      await doc.save();
      expect(doc.document.pdfPageList.pages, hasLength(1));
    });

    test('elf Etiketten ergeben zwei Seiten', () async {
      final doc = await PdfLabelService().labelSheet(soviele(11));
      await doc.save();
      expect(doc.document.pdfPageList.pages, hasLength(2));
    });

    test('ohne Etiketten bleibt das Dokument ohne Seite', () async {
      final doc = await PdfLabelService().labelSheet(const []);
      expect(doc.document.pdfPageList.pages, isEmpty);
    });

    test('ein Etikett ohne zweite Zeile baut genauso', () async {
      final doc = await PdfLabelService().labelSheet([
        LabelSpec(value: 'ort-ab12cd34', title: 'Keller Regal B3'),
      ]);
      final bytes = await doc.save();
      expect(doc.document.pdfPageList.pages, hasLength(1));
      expect(bytes, isNotEmpty);
    });
  });
}
