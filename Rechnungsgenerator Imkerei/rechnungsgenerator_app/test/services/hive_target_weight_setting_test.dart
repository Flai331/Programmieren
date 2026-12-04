import 'package:beebrain/models/hive_weight.dart';
import 'package:beebrain/services/app_settings_keys.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Zielgewicht steht in den App-Einstellungen und muss von dort bis an
/// das Volk kommen.
///
/// Die Klasse selbst ist in `test/models/hive_weight_test.dart` geprüft.
/// Hier geht es nur um den Weg: eingetragen, gespeichert, nach einem
/// Neustart wieder da, und beim Werksreset weg.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = PersonalizationService();

  Future<Database> frischeDb() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 8));
    await DatabaseService().createSchemaForTests(db);
    dienst.databaseOverride = db;
    addTearDown(() async {
      dienst.databaseOverride = null;
      dienst.resetForTests();
      HiveTargetWeights.useDefaults();
      await db.close();
    });
    return db;
  }

  test('ohne Eintrag steht kein Ziel da', () async {
    await frischeDb();
    await dienst.load();

    expect(HiveTargetWeights.isSet, isFalse);
    expect(HiveTargetWeights.forKind(null), isNull);
    expect(HiveTargetWeights.forKind('Ableger'), isNull);
  });

  test('eingetragen gilt es sofort am Volk', () async {
    await frischeDb();
    await dienst.load();

    await dienst.setText(AppTexts.hiveTargetWeights, '20, Ableger:12');

    expect(HiveTargetWeights.forKind(null), 20);
    expect(HiveTargetWeights.forKind('Ableger'), 12);
  });

  test('nach einem Neustart ist es wieder da', () async {
    final db = await frischeDb();
    await dienst.load();
    await dienst.setText(AppTexts.hiveTargetWeights, '18,5, MiniPlus:6');

    // Neustart: die Klasse vergisst, die Datenbank nicht.
    HiveTargetWeights.useDefaults();
    dienst.resetForTests();
    dienst.databaseOverride = db;
    await dienst.load();

    expect(HiveTargetWeights.forKind(null), 18.5);
    expect(HiveTargetWeights.forKind('MiniPlus'), 6);
  });

  test('geleert heißt wieder kein Ziel', () async {
    await frischeDb();
    await dienst.load();
    await dienst.setText(AppTexts.hiveTargetWeights, '20');
    await dienst.setText(AppTexts.hiveTargetWeights, '');

    expect(HiveTargetWeights.isSet, isFalse,
        reason: 'ein leeres Feld ist kein Ziel und keine Vorgabe');
  });

  test('ist die Datenbank nicht lesbar, steht kein Ziel mehr da', () async {
    final db = await frischeDb();
    await dienst.load();
    await dienst.setText(AppTexts.hiveTargetWeights, '20, Ableger:12');
    expect(HiveTargetWeights.isSet, isTrue);

    // Scheitert das Laden, läuft die App mit der Werkseinstellung weiter –
    // und die ist hier **nichts**. Ein Ziel aus dem vorigen Lauf stehen zu
    // lassen wäre eine Zahl ohne Grundlage.
    await db.close();
    await dienst.load();

    expect(HiveTargetWeights.isSet, isFalse);
    expect(HiveTargetWeights.forKind('Ableger'), isNull);
  });

  test('ein unsinniger Eintrag in der Datenbank setzt kein Ziel', () async {
    final db = await frischeDb();
    await db.insert('app_settings', {
      'name': AppTexts.hiveTargetWeights,
      'value': 'schwer genug',
    });
    await dienst.load();

    expect(HiveTargetWeights.isSet, isFalse,
        reason: 'lieber kein Ziel als ein erfundenes');
  });
}
