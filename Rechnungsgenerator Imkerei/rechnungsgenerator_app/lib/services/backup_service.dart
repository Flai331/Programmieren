import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../build_info.dart';
import 'database_service.dart';
import 'personalization_service.dart';
import 'place_short_service.dart';
import 'repair_alarms.dart';
import 'season_alarms.dart';
import 'warmer_alarms.dart';

/// Das Zurücklesen oder Sichern ging nicht — mit dem Satz für den Imker.
///
/// Dasselbe Muster wie [FileInputException] in `file_picking.dart`: Der
/// Bildschirm zeigt die Meldung, ohne sie sich selbst auszudenken.
class BackupException implements Exception {
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}

/// Was in einer Sicherungsdatei steht — geprüft, aber noch nicht
/// eingespielt.
///
/// Es gibt sie nur aus [BackupService.read]. Damit kann [BackupService
/// .restore] nichts einspielen, was nicht vorher Herkunft, Fassung und
/// Prüfsumme bestanden hat.
class BackupInfo {
  /// Die Datenbankfassung, aus der die Sicherung kommt.
  final int schemaVersion;

  /// Die Buildnummer der App, die sie geschrieben hat. 0, wenn sie fehlt.
  final int buildNumber;

  /// Wann sie geschrieben wurde. `null`, wenn das Datum unlesbar ist.
  final DateTime? createdAt;

  /// Die Zeilen, Tabelle für Tabelle.
  final Map<String, List<Map<String, Object?>>> tables;

  const BackupInfo({
    required this.schemaVersion,
    required this.buildNumber,
    required this.createdAt,
    required this.tables,
  });

  /// Wieviele Zeilen die Sicherung insgesamt trägt.
  int get rowCount =>
      tables.values.fold<int>(0, (summe, zeilen) => summe + zeilen.length);

  /// Zeilen je Tabelle — für den Satz, der vor dem Zurücklesen dasteht.
  Map<String, int> get rowCounts => {
        for (final eintrag in tables.entries) eintrag.key: eintrag.value.length,
      };

  /// Kommt die Sicherung aus einer älteren Fassung der App?
  ///
  /// Dann fehlen ihr Spalten, die es heute gibt; die bleiben beim
  /// Einspielen auf ihrer Vorgabe. Umgekehrt wird nicht eingespielt —
  /// siehe [BackupService.read].
  bool get isOlder => schemaVersion < DatabaseService.schemaVersion;
}

/// Was beim Zurücklesen wirklich passiert ist.
class RestoreResult {
  /// Eingespielte Zeilen.
  final int rows;

  /// Tabellen aus der Sicherung, die es in dieser Fassung nicht mehr gibt.
  final List<String> unknownTables;

  /// Felder aus der Sicherung, die es nicht mehr gibt, als
  /// `tabelle.spalte`.
  final List<String> droppedColumns;

  const RestoreResult({
    required this.rows,
    required this.unknownTables,
    required this.droppedColumns,
  });
}

/// Alle Daten in eine Datei sichern und aus einer Datei zurücklesen.
///
/// **Was drin ist:** jede Tabelle der Datenbank, Zeile für Zeile. Welche
/// Tabellen das sind, wird nicht hier geführt, sondern beim Sichern aus
/// der Datenbank gelesen. Eine neue Tabelle ist damit von sich aus mit
/// gesichert — eine Liste an zweiter Stelle wäre genau die Art Liste, die
/// irgendwann einen Eintrag zu wenig hat, und das fällt erst auf, wenn
/// jemand die Sicherung braucht.
///
/// **Was draußen bleibt:** die abgeleiteten Zugangswerte des
/// TP-Link-Kontos ([AppTexts.tapoAuthV1], [AppTexts.tapoAuthV2]). Eine
/// Sicherung geht per Mail oder in eine Wolke; der Zugang zum Stecker am
/// Wärmeschrank gehört nicht dorthin. Beim Zurücklesen bleibt er auf
/// diesem Gerät unberührt stehen — die Einstellungen werden ersetzt, nicht
/// geleert. Nur auf einem neuen Handy muss er noch einmal eingegeben
/// werden.
///
/// **Fotos sind nicht dabei.** Diese Datei ist der Text: wenige hundert
/// Kilobyte, die durch jedes Mailfach gehen. Die Bilder liegen weiter in
/// der App; wer sie mitnehmen will, braucht die Sicherung mit Fotos.
class BackupService {
  const BackupService();

  /// Woran eine BeeBrain-Sicherung zu erkennen ist.
  static const String appMarker = 'BeeBrain';

  /// Die Fassung des Dateiaufbaus — nicht die der Datenbank.
  ///
  /// Sie steigt, wenn sich ändert, **wie** die Datei gebaut ist, nicht
  /// wenn eine Tabelle dazukommt. Dafür steht die Datenbankfassung daneben.
  static const int formatVersion = 1;

  /// Die Tabelle, die beim Zurücklesen nicht geleert, sondern Zeile für
  /// Zeile ersetzt wird.
  ///
  /// Sonst wäre der Stecker-Zugang weg, den die Sicherung mit Absicht
  /// nicht enthält.
  static const String settingsTable = 'app_settings';

  /// Was aus [settingsTable] nicht mitgeschrieben wird.
  static const Set<String> secretSettings = {
    AppTexts.tapoAuthV1,
    AppTexts.tapoAuthV2,
  };

  /// Die Tabellen, für die es ein Wort gibt, das der Imker kennt — in der
  /// Reihenfolge, in der sie in einem Satz stehen sollen, je als
  /// (Einzahl, Mehrzahl).
  ///
  /// Sie ist mit Absicht **nicht** vollständig: Vor dem Zurücklesen soll
  /// dastehen, was man wiedererkennt („38 Völker · 142 Eimer"), nicht
  /// „1.284 Zeilen in 25 Tabellen". Was hier fehlt, wird als „weitere
  /// Zeilen" mitgezählt, damit die Summe trotzdem stimmt.
  ///
  /// Beide Formen, weil „1 Völker" in der Rückfrage steht, die über das
  /// Löschen des ganzen Bestands entscheidet. Dort soll nichts stehen, was
  /// aussieht wie ein Fehler.
  static const Map<String, (String, String)> plainNames = {
    'hives': ('Volk', 'Völker'),
    'hive_actions': ('Maßnahme', 'Maßnahmen'),
    'honey_buckets': ('Eimer', 'Eimer'),
    'stock_items': ('Lagerposten', 'Lagerposten'),
    'customers': ('Kunde', 'Kunden'),
    'orders': ('Bestellung', 'Bestellungen'),
    'invoices': ('Rechnung', 'Rechnungen'),
    'purchases': ('Einkauf', 'Einkäufe'),
  };

  /// Zeilen je Tabelle in Worte fassen: „38 Völker · 142 Eimer · 97
  /// weitere Zeilen".
  static String summarize(Map<String, int> rowCounts) {
    final teile = <String>[];
    for (final eintrag in plainNames.entries) {
      final anzahl = rowCounts[eintrag.key] ?? 0;
      if (anzahl == 0) continue;
      final (eins, viele) = eintrag.value;
      teile.add('$anzahl ${anzahl == 1 ? eins : viele}');
    }
    var rest = 0;
    for (final eintrag in rowCounts.entries) {
      if (!plainNames.containsKey(eintrag.key)) rest += eintrag.value;
    }
    if (rest > 0) {
      teile.add('$rest weitere ${rest == 1 ? 'Zeile' : 'Zeilen'}');
    }
    return teile.isEmpty ? 'keine Daten' : teile.join(' · ');
  }

  /// Wieviele Zeilen gerade in der App stehen, Tabelle für Tabelle.
  ///
  /// Für die Rückfrage vor dem Zurücklesen: Sie muss **beide** Seiten
  /// nennen, sonst ersetzt der Imker etwas, von dem er nicht weiß, wie
  /// viel es war.
  Future<Map<String, int>> currentRowCounts() async {
    final db = await DatabaseService().database;
    final zahlen = <String, int>{};
    for (final name in await tableNames(db)) {
      final zeilen = await db.rawQuery('SELECT COUNT(*) AS anzahl FROM $name');
      zahlen[name] = (zeilen.first['anzahl'] as num?)?.toInt() ?? 0;
    }
    return zahlen;
  }

  /// Die Tabellen der Datenbank, ohne die, die SQLite selbst führt.
  static Future<List<String>> tableNames(DatabaseExecutor db) async {
    final zeilen = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata' "
      'ORDER BY name',
    );
    return [
      for (final zeile in zeilen)
        if (zeile['name'] case final String name) name,
    ];
  }

  /// Die Spalten, die eine Tabelle heute hat.
  static Future<Set<String>> columnsOf(
      DatabaseExecutor db, String table) async {
    final zeilen = await db.rawQuery('PRAGMA table_info($table)');
    return {
      for (final zeile in zeilen)
        if (zeile['name'] case final String name) name,
    };
  }

  /// Die Prüfsumme über die Nutzdaten.
  ///
  /// Gerechnet wird über eine feste Form: Tabellen nach Namen sortiert, in
  /// jeder Zeile die Spalten nach Namen sortiert. Sonst hinge die Summe
  /// daran, in welcher Reihenfolge ein Programm die Felder hingeschrieben
  /// hat, und eine Datei, die unterwegs nur neu formatiert wurde, sähe
  /// beschädigt aus.
  ///
  /// Sie schützt gegen **Übertragungsfehler**, nicht gegen Absicht: Wer
  /// die Datei ändert, kann die Summe neu rechnen. Dagegen bräuchte es ein
  /// Geheimnis in der App, und das ließe sich aus dem Paket auslesen.
  static String checksumOf(Map<String, List<Map<String, Object?>>> tables) {
    final namen = tables.keys.toList()..sort();
    final kanonisch = <String, Object?>{};
    for (final name in namen) {
      final zeilen = <Map<String, Object?>>[];
      for (final zeile in tables[name]!) {
        final spalten = zeile.keys.toList()..sort();
        zeilen.add({for (final spalte in spalten) spalte: zeile[spalte]});
      }
      kanonisch[name] = zeilen;
    }
    return sha256.convert(utf8.encode(jsonEncode(kanonisch))).toString();
  }

  /// Den Inhalt der Sicherungsdatei bauen.
  Future<String> export() async {
    final db = await DatabaseService().database;
    final daten = <String, List<Map<String, Object?>>>{};
    for (final name in await tableNames(db)) {
      final zeilen = await db.query(name);
      daten[name] = name == settingsTable
          ? [
              for (final zeile in zeilen)
                if (!secretSettings.contains(zeile['name'])) zeile,
            ]
          : zeilen;
    }
    return jsonEncode({
      'app': appMarker,
      'format': formatVersion,
      'schema': DatabaseService.schemaVersion,
      'build': kBuildNumber,
      'created': DateTime.now().toIso8601String(),
      'checksum': checksumOf(daten),
      'tables': daten,
    });
  }

  /// Eine Sicherungsdatei lesen und prüfen — ohne etwas zu ändern.
  ///
  /// Wirft [BackupException] mit dem Satz, der dem Imker gezeigt wird.
  /// Trägt der Text das Kennzeichen einer BeeBrain-Sicherung?
  ///
  /// Nur das Kennzeichen, nicht den ganzen Aufbau: Eine Sicherung aus
  /// einer neueren Fassung **ist** eine Sicherung, auch wenn [read] sie
  /// zurückweist. Wer eine Datei zuordnet, soll sie hierher schicken —
  /// dann liest der Imker den Satz, der zu seiner Datei passt, statt
  /// „das ist keine Vorlage".
  static bool hasMarker(String text) {
    try {
      return _traegtKennzeichen(jsonDecode(text));
    } catch (_) {
      return false;
    }
  }

  static bool _traegtKennzeichen(Object? wurzel) =>
      wurzel is Map && wurzel['app'] == appMarker;

  BackupInfo read(String text) {
    final Object? wurzel;
    try {
      wurzel = jsonDecode(text);
    } on FormatException {
      throw const BackupException(_keineSicherung);
    }
    if (!_traegtKennzeichen(wurzel)) {
      throw const BackupException(_keineSicherung);
    }
    // Festgehalten, weil die Prüfung oben in einer eigenen Funktion
    // steht: Dart sieht ihr nicht an, dass sie den Typ schon klärt.
    final karte = wurzel as Map;

    final format = _zahl(karte['format']);
    if (format > formatVersion) {
      throw BackupException(
          'Diese Sicherung ist in einer neueren Fassung geschrieben '
          '(Aufbau $format, hier $formatVersion). Erst die App '
          'aktualisieren, dann zurücklesen.');
    }

    final schema = _zahl(karte['schema']);
    if (schema > DatabaseService.schemaVersion) {
      throw BackupException(
          'Diese Sicherung kommt aus einer neueren Fassung von BeeBrain '
          '(Datenbank $schema, hier ${DatabaseService.schemaVersion}). '
          'Erst die App aktualisieren, dann zurücklesen — eingespielt '
          'würde sonst nur ein Teil, und was fehlt, wüsste hinterher '
          'niemand.');
    }

    final rohe = karte['tables'];
    if (rohe is! Map) throw const BackupException(_keineSicherung);
    final tabellen = <String, List<Map<String, Object?>>>{};
    for (final eintrag in rohe.entries) {
      final name = eintrag.key;
      final zeilen = eintrag.value;
      if (name is! String || zeilen is! List) {
        throw const BackupException(_keineSicherung);
      }
      final gelesen = <Map<String, Object?>>[];
      for (final zeile in zeilen) {
        if (zeile is! Map) throw const BackupException(_keineSicherung);
        final werte = <String, Object?>{};
        for (final spalte in zeile.entries) {
          final schluessel = spalte.key;
          if (schluessel is! String) {
            throw const BackupException(_keineSicherung);
          }
          werte[schluessel] = spalte.value;
        }
        gelesen.add(werte);
      }
      tabellen[name] = gelesen;
    }

    // Die Prüfsumme ist Pflicht: Eine Datei ohne sie hat BeeBrain nicht
    // geschrieben, und was dann darin steht, weiß niemand.
    final erwartet = karte['checksum'];
    if (erwartet is! String || erwartet.isEmpty) {
      throw const BackupException(_keineSicherung);
    }
    if (checksumOf(tabellen) != erwartet) {
      throw const BackupException(
          'Diese Sicherung ist unterwegs beschädigt worden — die Prüfsumme '
          'stimmt nicht. Nimm eine andere Datei. Eine halbe Sicherung '
          'einzuspielen wäre schlimmer als keine.');
    }

    return BackupInfo(
      schemaVersion: schema,
      buildNumber: _zahl(karte['build']),
      createdAt: DateTime.tryParse('${karte['created']}'),
      tables: tabellen,
    );
  }

  /// Die geprüfte Sicherung einspielen — der Bestand wird **ersetzt**.
  ///
  /// Alles in einer Transaktion: Geht etwas schief, steht hinterher noch
  /// da, was vorher da war. Ein halb ersetzter Bestand wäre das
  /// Schlimmste, was eine Sicherung anrichten kann.
  ///
  /// Die Dateien auf der Platte bleiben unberührt. Diese Sicherung trägt
  /// keine Fotos; sie zu löschen würde beim Zurücklesen auf **demselben**
  /// Gerät Bilder wegwerfen, die die eingespielten Zeilen gerade wieder
  /// nennen.
  Future<RestoreResult> restore(BackupInfo sicherung) async {
    // Zuerst die Weckzeiten abnehmen, solange die Eimer noch dastehen, zu
    // denen sie gehören. Danach wären ihre Kennungen nicht mehr zu holen,
    // und eine Meldung über einen Eimer, den die App nicht mehr kennt,
    // wäre schlimmer als keine.
    await WarmerAlarms().cancelAll();
    // Dasselbe für die Reparaturtermine: Die Schäden werden gleich durch
    // die der Sicherung ersetzt, ihre Weckzeiten auf dem Gerät nicht.
    await RepairAlarms().cancelAll();

    final db = await DatabaseService().database;
    final vorhanden = await tableNames(db);
    final spalten = <String, Set<String>>{
      for (final name in vorhanden) name: await columnsOf(db, name),
    };

    final unbekannt = <String>[];
    final entfallen = <String>{};
    var zeilen = 0;

    try {
      await db.transaction((txn) async {
        // Erst leeren. Die Einstellungen nicht: Sonst wäre der
        // Stecker-Zugang weg, den die Sicherung mit Absicht nicht enthält.
        // Alle anderen Tabellen schon, auch die, von denen die Sicherung
        // nichts weiß — eine Zeile von vorher neben eingespielten Daten
        // zeigt auf etwas, das es nicht mehr gibt.
        for (final name in vorhanden) {
          if (name == settingsTable) continue;
          await txn.delete(name);
        }

        for (final eintrag in sicherung.tables.entries) {
          final erlaubt = spalten[eintrag.key];
          if (erlaubt == null) {
            unbekannt.add(eintrag.key);
            continue;
          }
          for (final zeile in eintrag.value) {
            final werte = <String, Object?>{};
            for (final spalte in zeile.entries) {
              if (erlaubt.contains(spalte.key)) {
                werte[spalte.key] = spalte.value;
              } else {
                entfallen.add('${eintrag.key}.${spalte.key}');
              }
            }
            if (werte.isEmpty) continue;
            await txn.insert(eintrag.key, werte,
                conflictAlgorithm: ConflictAlgorithm.replace);
            zeilen++;
          }
        }
      });
    } on DatabaseException catch (fehler) {
      // Die Transaktion ist zurückgerollt: Es steht noch da, was vorher da
      // stand. Genau dafür ist sie da — ein halb ersetzter Bestand wäre
      // das Schlimmste, was eine Sicherung anrichten kann.
      throw BackupException(
          'Diese Sicherung ließ sich nicht einspielen. Es steht noch alles '
          'da, was vorher da war. Die Datenbank meldet: '
          '${fehler.toString().trim()}');
    }

    // Die App steht jetzt da wie frisch gestartet, also dieselben Schritte,
    // die `main` nach der Datenbank macht. Ohne das stünde die alte
    // Sortenliste noch im Speicher, die Ortskürzel wären die von vorher,
    // für die eingespielten Eimer im Wärmeschrank käme keine Meldung, und
    // am eingespielten Stichtag auch keine.
    await PersonalizationService().load();
    await PlaceShortService().load();
    await WarmerAlarms().reregister();
    await SeasonAlarms().reregister();
    await RepairAlarms().reregister();

    return RestoreResult(
      rows: zeilen,
      unknownTables: unbekannt..sort(),
      droppedColumns: entfallen.toList()..sort(),
    );
  }

  /// Der Dateiname, unter dem die Sicherung weggeht.
  ///
  /// Mit Datum, weil im Mailfach sonst zehnmal dasselbe liegt und keiner
  /// weiß, welche die jüngste ist.
  static String fileNameFor(DateTime wann) {
    String zwei(int n) => n.toString().padLeft(2, '0');
    return 'BeeBrain-Sicherung-${wann.year}-${zwei(wann.month)}-'
        '${zwei(wann.day)}.json';
  }

  static const String _keineSicherung =
      'Diese Datei ist keine BeeBrain-Sicherung.';

  static int _zahl(Object? wert) =>
      wert is num ? wert.toInt() : int.tryParse('$wert') ?? 0;
}
