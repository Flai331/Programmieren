import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_stock_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Honiglager bei vergrößerter Systemschrift.
///
/// Wer die Schrift am Handy größer stellt, bekam bis Build 52 weniger zu
/// sehen statt mehr: Der Code brach mitten im Kästchen um („SO-26-01" /
/// „1"), der Zustand daneben war nach drei Wörtern abgeschnitten, und die
/// Zustands-Chips liefen rechts aus dem Bild — ein Zustand, den man nicht
/// findet, sieht aus wie einer, den es nicht gibt. Hier steht, dass alles
/// auf den Schirm kommt: umgebrochen statt beschnitten.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  /// Der Zustandssatz des ersten Eimers — der, der abgeschnitten wurde.
  const satz = 'geschleudert / Melitherm · Keller 3';
  const code = 'SO-26-011';

  HoneyBucketModel eimer({
    required String id,
    required String code,
    required int number,
    required String state,
    String variety = HoneyVarieties.summer,
    String? location,
  }) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: number,
        variety: variety,
        harvestDate: DateTime(2026, 12, 4),
        bucketSizeKg: 25,
        filledKg: 28.5,
        state: state,
        location: location,
        createdAt: DateTime(2026, 12, 4, 18),
      );

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    // Vier Zustände, damit es vier Chips gibt: so viele passen auf einem
    // Handy nicht in eine Zeile, und genau daran hing der Fehler.
    await datenbank.insertHoneyBucket(eimer(
        id: 'b1',
        code: code,
        number: 11,
        state: HoneyStates.extracted,
        location: 'Keller 3'));
    await datenbank.insertHoneyBucket(eimer(
        id: 'b2',
        code: 'SO-26-010',
        number: 10,
        state: HoneyStates.seeded,
        location: 'Keller 4'));
    await datenbank.insertHoneyBucket(eimer(
        id: 'b3',
        code: 'SO-26-009',
        number: 9,
        state: HoneyStates.readyToBottle,
        location: 'Keller 5'));
    await datenbank.insertHoneyBucket(eimer(
        id: 'b4',
        code: 'XX-26-008',
        number: 8,
        variety: HoneyVarieties.rape,
        state: HoneyStates.otherUse,
        location: 'Keller 12'));
  }

  /// Ein Handy-Schirm, keine Tafel: 360 breit, wie Klaas' Gerät.
  Future<void> oeffne(WidgetTester tester, {double schrift = 1.0}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        minScaleFactor: schrift,
        maxScaleFactor: schrift,
        child: child!,
      ),
      home: const HoneyStockScreen(),
    ));
    // Der Bildschirm liest erst die Eimer – das braucht echte Zeitscheiben.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('bei gewöhnlicher Schrift stehen die drei Spalten nebeneinander',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    // Nebeneinander ist der Platz knapp, also bleibt der Zustand einzeilig
    // und wird notfalls gekürzt — dafür steht alles auf einer Höhe.
    expect(tester.widget<Text>(find.text(satz)).maxLines, 1);
    expect(tester.getRect(find.text(code)).right,
        lessThanOrEqualTo(tester.getRect(find.text(satz)).left),
        reason: 'der Code steht links, der Zustand rechts daneben');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bei großer Schrift wird gestapelt statt abgeschnitten',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.6);

    // Kein `maxLines` heißt: der Satz darf umbrechen und steht ganz da.
    expect(tester.widget<Text>(find.text(satz)).maxLines, isNull,
        reason: 'der Zustand wird nicht mehr nach drei Wörtern gekappt');
    expect(tester.getRect(find.text(satz)).top,
        greaterThan(tester.getRect(find.text(code)).bottom),
        reason: 'der Zustand steht jetzt unter dem Code, nicht daneben');
    expect(tester.takeException(), isNull,
        reason: 'gestapelt läuft nichts mehr über den Rand');
  });

  testWidgets('der Code bricht auch bei großer Schrift nicht um',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.6);

    // Vorher stand der Code in einem festen Kästchen von 74 Punkten; bei
    // großer Schrift wurde daraus „SO-26-01" und darunter „1".
    final hoehe = tester.getRect(find.text(code)).height;
    expect(hoehe, lessThan(14 * 1.6 * 1.8),
        reason: 'der Code steht auf einer Zeile, nicht auf zweien');
  });

  testWidgets('auch die Sorte wird gestapelt nicht gekürzt', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.6);

    expect(tester.widget<Text>(find.text('Sommerblüte').first).maxLines, isNull,
        reason: 'untereinander ist Platz nach unten — gekürzt wird nichts');
  });

  testWidgets('die Code-Spalte wächst mit der Schrift mit', (tester) async {
    await tester.runAsync(seede);
    // Ein breiter Schirm: dort ist auch bei großer Schrift Platz für die
    // drei Spalten nebeneinander, und es kommt nur auf die Code-Spalte an.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 1.6, maxScaleFactor: 1.6, child: child!),
      home: const HoneyStockScreen(),
    ));
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));

    // Stünde die Spaltenbreite fest, müsste der Code in dasselbe schmale
    // Kästchen wie bei kleiner Schrift — große Schrift eingestellt und der
    // Code bleibt winzig, das wäre kein Gewinn.
    expect(tester.getRect(find.text(code)).width, greaterThan(84 * 1.3),
        reason: 'der Platz für den Code wächst mit der Schrift');
  });

  testWidgets('der Titel wird verkleinert statt gekürzt', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.6);

    final titel = find.text('Honiglager');
    // Die eigene Größe ist die des ganzen Wortes, die gezeichnete die des
    // Platzes daneben vier Sinnbildern. Dass die erste größer ist, heißt:
    // es wird kleiner gesetzt — und nicht „Honigl…" daraus.
    expect(tester.getSize(titel).width,
        greaterThan(tester.getRect(titel).width),
        reason: 'der Titel passt nicht und wird darum verkleinert');
  });

  testWidgets('jeder Zustands-Chip steht im Bild', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.6);

    final breite = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    for (final beschriftung in [
      'Alle',
      HoneyStates.defaultLabels[HoneyStates.extracted]!,
      HoneyStates.defaultLabels[HoneyStates.seeded]!,
      HoneyStates.defaultLabels[HoneyStates.readyToBottle]!,
      HoneyStates.defaultLabels[HoneyStates.otherUse]!,
    ]) {
      final platz = tester.getRect(find.text(beschriftung));
      expect(platz.left, greaterThanOrEqualTo(0),
          reason: '„$beschriftung" fängt links im Bild an');
      expect(platz.right, lessThanOrEqualTo(breite),
          reason: '„$beschriftung" lief vorher rechts aus dem Bild — und '
              'ein Zustand, den man nicht findet, sieht aus wie keiner');
    }
  });

  testWidgets('der Knopf „Eimer" legt sich nicht auf den letzten Eimer',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, schrift: 1.6);

    // Ganz nach unten: dort entscheidet sich, ob der Platz unter der Liste
    // mit der Schrift mitgewachsen ist.
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pump(const Duration(milliseconds: 400));

    final letzter = tester.getRect(find.text('XX-26-008'));
    final knopf = tester.getRect(find.byType(FloatingActionButton));
    expect(letzter.bottom, lessThanOrEqualTo(knopf.top),
        reason: 'der letzte Eimer bleibt lesbar, der Knopf deckt ihn nicht zu');
  });
}
