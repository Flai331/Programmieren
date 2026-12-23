// Dieses Werkzeug braucht die Testhaken der Datenbank und der Einstellungen,
// darum die Warnung hier abschalten.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:beebrain/app_theme.dart';
import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/screen_builders.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/services.dart' show ConnectivityService;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show ByteData, FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../test/support/betrieb_saat.dart';

/// Macht von jedem Bildschirm der App ein Bild.
///
/// Das ist kein Test – es prüft nichts. Es ist ein Werkzeug: Klaas will das
/// Layout umbauen und muss dafür sehen, was heute dasteht, ohne dreißigmal
/// am Handy zu wischen. Darum liegt es in `tool/` und nicht in `test/`:
/// bei `flutter test` läuft es nicht mit.
///
/// So wird es angeworfen:
///
/// ```
/// flutter test tool/bildermacher/bildschirme_test.dart
/// ```
///
/// Die Bilder landen in `tool/bildermacher/bilder/`.
void main() {
  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  late Database db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    // Ohne echte Schrift malt der Renderer nur Kästchen.
    //
    // Roboto kommt dreimal herein, unter drei Namen. Am Handy stellt
    // Android die Systemschrift; hier gibt es keine, und ein `TextStyle`,
    // das Größe oder Gewicht setzt ohne eine Familie zu nennen – wie das
    // `labelStyle` der Chips –, landet dann auf der Rückfallschrift des
    // Testrahmens. Die malt für jeden Buchstaben ein Kästchen. Also
    // bekommen auch ihre Namen echte Buchstaben.
    for (final familie in const ['Roboto', 'Ahem', 'FlutterTest']) {
      final lader = FontLoader(familie);
      for (final name in const [
        'assets/fonts/Roboto-Regular.ttf',
        'assets/fonts/Roboto-Bold.ttf',
      ]) {
        lader.addFont(rootBundle.load(name));
      }
      await lader.load();
    }

    // Die Symbolschrift liegt im Flutter-SDK, nicht in den Anhängen der App.
    final wurzel = Platform.environment['FLUTTER_ROOT'];
    if (wurzel != null) {
      final datei = File(
          '$wurzel/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (datei.existsSync()) {
        final symbole = FontLoader('MaterialIcons')
          ..addFont(
              Future.value(ByteData.view(datei.readAsBytesSync().buffer)));
        await symbole.load();
      }
    }

    db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
    await saeBetrieb(db, datenbank);
  });

  tearDownAll(() async {
    datenbank.databaseForTests = null;
    einstellungen.databaseOverride = null;
    einstellungen.resetForTests();
    await db.close();
  });

  final ziel = Directory('tool/bildermacher/bilder')
    ..createSync(recursive: true);

  for (final eintrag in ScreenBuilders.all.entries) {
    testWidgets(eintrag.key, (tester) async {
      // Ein Handy mit 828×1792 – das ist das, was Klaas in der Hand hält.
      tester.view.devicePixelRatio = 2.0;
      tester.view.physicalSize = const Size(828, 1792);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        // Denselben Rahmen wie `main.dart`: ohne den Provider fliegt
        // alles heraus, was die Verbindung anzeigt.
        ChangeNotifierProvider<ConnectivityService>(
          create: (_) => ConnectivityService(),
          child: MaterialApp(
            theme: _mitSchrift(BeeBrainTheme.dunkel()),
            // Nicht jeder Bildschirm bringt ein eigenes Scaffold mit:
            // Rechnungsliste und Start leben im Rahmen der Navigation.
            // Ein Scaffold darum stellt den Untergrund, den sie dort
            // vorfinden; wer selbst eins hat, dem schadet das zweite nicht.
            home: Scaffold(body: eintrag.value(_StummerGastgeber())),
            debugShowCheckedModeBanner: false,
          ),
        ),
      );

      // Die Bildschirme holen ihre Zahlen aus der Datenbank. Das sind
      // echte Runden, keine Zeitgeber – also abwechselnd laufen lassen
      // und zeichnen, bis nichts mehr nachkommt.
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
      }

      final grenze = tester.firstRenderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary));
      late Uint8List bytes;
      await tester.runAsync(() async {
        final bild = await grenze.toImage(pixelRatio: 2.0);
        final daten = await bild.toByteData(format: ui.ImageByteFormat.png);
        bytes = daten!.buffer.asUint8List();
      });
      File('${ziel.path}/${eintrag.key}.png').writeAsBytesSync(bytes);
    });
  }
}

/// Der Gastgeber, den die Navigation sonst stellt. Beim Bildmachen springt
/// nichts weiter, also tut er nichts.
class _StummerGastgeber implements ScreenHost {
  @override
  void goToScreen(String key, {String? invoiceStatusFilter}) {}

  @override
  String get invoiceFilter => 'all';
}

/// Schreibt Roboto überall dort hinein, wo die App keine Familie nennt.
///
/// Am Gerät stellt Android die Systemschrift; im Testrahmen gibt es keine,
/// und was ohne Familie dasteht – das `labelStyle` der Chips zum Beispiel –
/// landet auf der Rückfallschrift, die für jeden Buchstaben ein Kästchen
/// malt. Das ändert nichts an der App, nur am Bild.
ThemeData _mitSchrift(ThemeData thema) {
  return thema.copyWith(
    textTheme: thema.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: thema.primaryTextTheme.apply(fontFamily: 'Roboto'),
    chipTheme: thema.chipTheme.copyWith(
      labelStyle: (thema.chipTheme.labelStyle ?? const TextStyle())
          .copyWith(fontFamily: 'Roboto'),
      secondaryLabelStyle:
          (thema.chipTheme.secondaryLabelStyle ?? const TextStyle())
              .copyWith(fontFamily: 'Roboto'),
    ),
  );
}
