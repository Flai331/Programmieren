import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';
import 'package:sqflite/sqflite.dart';

import '../build_info.dart';
import '../models/device_test_list.dart';
import '../models/device_test_mark_model.dart';
import '../models/screen_registry.dart';
import '../utils/app_utils.dart';
import '../utils/photo_storage.dart';
import 'database_service.dart';

/// Die Prüfliste des Gerätetests und die Vermerke daran.
class DeviceTestService {
  static const String asset = 'assets/pruefliste.json';

  final DatabaseService _db;

  DeviceTestService([DatabaseService? db]) : _db = db ?? DatabaseService();

  Future<DeviceTestList> load() async {
    // Ohne Zwischenspeicher: 200 KB braucht nach dem Schließen keiner mehr.
    final text = await rootBundle.loadString(asset, cache: false);
    return DeviceTestList.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  /// Alle Vermerke, nach Prüfnummer.
  Future<Map<String, DeviceTestMarkModel>> marks() async {
    final db = await _db.database;
    final reihen = await db.query('device_test_marks');
    return {
      for (final reihe in reihen)
        reihe['line'] as String: DeviceTestMarkModel.fromMap(reihe),
    };
  }

  Future<void> saveMark(DeviceTestMarkModel m) async {
    final db = await _db.database;
    await db.insert('device_test_marks', m.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Ein Bild aufnehmen oder aus der Galerie holen und an die Zeile
  /// legen. Null heißt: Er hat abgebrochen.
  ///
  /// Hier und nicht in jedem Bildschirm: Die Prüfliste und der geführte
  /// Durchgang legen beide Bilder ab, und die müssen im selben Ordner
  /// landen — sonst findet das Ergebnis die Hälfte nicht.
  Future<DeviceTestMarkModel?> addPhoto(
      DeviceTestMarkModel marke, ImageSource quelle) async {
    final bild = await ImagePicker()
        .pickImage(source: quelle, maxWidth: 1600, imageQuality: 80);
    if (bild == null) return null;
    final name = await PhotoStorage.save(bild.path,
        folder: PhotoStorage.deviceTestFolder);
    final neu = marke.copyWith(
        photos: [...marke.photos, name], changedAt: DateTime.now());
    await saveMark(neu);
    return neu;
  }

  /// Ein Bild wieder wegnehmen — aus der Zeile und von der Platte.
  ///
  /// Ohne das wäre ein versehentliches Foto eine Sackgasse: Wer im
  /// Bienenstand danebengreift, hätte es für immer an der Prüfzeile.
  Future<DeviceTestMarkModel> removePhoto(
      DeviceTestMarkModel marke, String name) async {
    final rest = [...marke.photos]..remove(name);
    final neu = marke.copyWith(photos: rest, changedAt: DateTime.now());
    await saveMark(neu);
    await PhotoStorage.delete(name,
        folder: PhotoStorage.deviceTestFolder);
    return neu;
  }

  /// Das Ergebnis zum Herausgeben. Zeilen ohne Haken, Notiz und Bild
  /// bleiben weg, und mit ihnen Abschnitte, in denen nichts steht.
  String asText(
    DeviceTestList liste,
    Map<String, DeviceTestMarkModel> marken, {
    DateTime? now,
  }) {
    var haken = 0;
    var sterne = 0;
    final rumpf = StringBuffer();
    for (final abschnitt in liste.sections) {
      var ueberschrift = false;
      for (final zeile in abschnitt.lines) {
        final marke = marken[zeile.number];
        if (marke == null || marke.isEmpty) continue;
        if (marke.checked) {
          haken++;
          if (zeile.star) sterne++;
        }
        if (!ueberschrift) {
          rumpf.writeln('\n${abschnitt.title}');
          ueberschrift = true;
        }
        rumpf.write('${zeile.number}${zeile.star ? ' ★' : ''} '
            '${marke.checked ? '[x]' : '[ ]'}');
        // Eine Zeile bleibt eine Zeile, auch bei mehrzeiliger Notiz.
        final notiz =
            marke.note.trim().replaceAll(RegExp(r'\s*\n\s*'), ' / ');
        if (notiz.isNotEmpty) rumpf.write(' $notiz');
        final bilder = marke.photos.length;
        if (bilder > 0) {
          rumpf.write(' ($bilder ${bilder == 1 ? 'Bild' : 'Bilder'})');
        }
        // Hat er die Zeile selbst zugeordnet, steht das mit da — mit
        // Namen zum Lesen und mit Schlüssel, damit es sich ohne Raten in
        // die Prüfliste übernehmen lässt.
        if (marke.screen.isNotEmpty) {
          rumpf.write(' → ${ScreenPlaces.labelOf(marke.screen)} '
              '[${marke.screen}]');
        }
        rumpf.writeln();
      }
    }
    return 'Gerätetest BeeBrain, Build $kBuildNumber, '
        '${AppUtils.formatDate(now ?? DateTime.now())}\n'
        '$haken von ${liste.lines.length} abgehakt, '
        'davon $sterne mit Stern\n'
        '$rumpf';
  }
}
