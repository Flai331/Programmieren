import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelle.dart';

/// Ergebnis der Regelsuche für einen Tag.
class Tagesplan {
  Tagesplan(this.datum, this.vorher, this.heute, this.regel);

  final DateTime datum;
  final String vorher;
  final String heute;
  final Regel regel;

  DateTime get druckzeit => DateTime(datum.year, datum.month, datum.day, regel.stunde, regel.minute);
}

/// Hält alle Daten der App und speichert sie (SharedPreferences + Dateien).
class AppStand extends ChangeNotifier {
  AppStand._(this._prefs, this._ordner);

  final SharedPreferences? _prefs;
  final Directory? _ordner;

  Map<String, String> schichten = {};
  List<Rubrik> rubriken = standardRubriken();
  List<String> interessen = [];
  List<String> wenigerDavon = [];

  /// Auf dem Ausdruck durchgestrichene Artikel (Titel) – kommen nicht wieder.
  List<String> gestrichen = [];

  /// Nächste Lektion der Börsenschule (beginnt bei 0 = „Was ist eine Aktie?“)
  int boerseLektion = 0;
  List<Regel> regeln = standardRegeln();
  Einstellungen einstellungen = Einstellungen();
  List<Ausgabe> ausgaben = [];

  /// Nur für Tests: ohne Speicher.
  factory AppStand.imSpeicher() => AppStand._(null, null);

  static Future<AppStand> laden() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // wichtig, falls die Hintergrundaufgabe etwas geändert hat
    final basis = await getApplicationDocumentsDirectory();
    final ordner = Directory('${basis.path}/ausgaben');
    await ordner.create(recursive: true);
    final s = AppStand._(prefs, ordner);
    s._lesen();
    await s._ausgabenLesen();
    return s;
  }

  Future<void> neuLaden() async {
    await _prefs?.reload();
    _lesen();
    await _ausgabenLesen();
    notifyListeners();
  }

  T? _json<T>(String key) {
    final roh = _prefs?.getString(key);
    if (roh == null) return null;
    try {
      return jsonDecode(roh) as T;
    } catch (_) {
      return null;
    }
  }

  void _lesen() {
    final sch = _json<Map>('schichten');
    if (sch != null) schichten = sch.map((k, v) => MapEntry(k as String, v as String));
    final rub = _json<List>('rubriken');
    if (rub != null) rubriken = rub.map((r) => Rubrik.fromJson(r as Map)).toList();
    final reg = _json<List>('regeln');
    if (reg != null && reg.isNotEmpty) regeln = reg.map((r) => Regel.fromJson(r as Map)).toList();
    final ein = _json<Map>('einstellungen');
    if (ein != null) einstellungen = Einstellungen.fromJson(ein);
    interessen = _prefs?.getStringList('interessen') ??
        [
          'Rettungshunde und Katastrophenschutz',
          'Imkerei',
          'Programmieren, Raspberry Pi',
          'Polizeimeldungen aus Braunschweig-Mitte (Innenstadt)',
        ];
    wenigerDavon = _prefs?.getStringList('weniger_davon') ?? ['Promi-Klatsch'];
    gestrichen = _prefs?.getStringList('gestrichen') ?? [];
    boerseLektion = _prefs?.getInt('boerse_lektion') ?? 0;
  }

  /// Ergebnis der Foto-Auswertung übernehmen: Titel merken (die letzten 60),
  /// neue Themen bei „Bitte weniger davon“ ergänzen.
  Future<void> streichungenMerken(List<String> titel, List<String> themen) async {
    gestrichen = [...titel, ...gestrichen.where((t) => !titel.contains(t))].take(60).toList();
    for (final t in themen) {
      final klein = t.trim().toLowerCase();
      if (klein.isNotEmpty && !wenigerDavon.any((w) => w.toLowerCase() == klein)) wenigerDavon.add(t.trim());
    }
    await speichern();
  }

  Future<void> _ausgabenLesen() async {
    final o = _ordner;
    if (o == null) return;
    final liste = <Ausgabe>[];
    for (final f in o.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      try {
        liste.add(Ausgabe.fromJson(jsonDecode(await f.readAsString()) as Map));
      } catch (_) {
        // kaputte Datei überspringen
      }
    }
    liste.sort((a, b) => b.erstellt.compareTo(a.erstellt));
    ausgaben = liste;
  }

  // ------------------------------------------------------------- Speichern

  Future<void> speichern() async {
    final p = _prefs;
    if (p != null) {
      await p.setString('schichten', jsonEncode(schichten));
      await p.setString('rubriken', jsonEncode(rubriken.map((r) => r.toJson()).toList()));
      await p.setString('regeln', jsonEncode(regeln.map((r) => r.toJson()).toList()));
      await p.setString('einstellungen', jsonEncode(einstellungen.toJson()));
      await p.setStringList('interessen', interessen);
      await p.setStringList('weniger_davon', wenigerDavon);
      await p.setStringList('gestrichen', gestrichen);
      await p.setInt('boerse_lektion', boerseLektion);
    }
    notifyListeners();
  }

  Future<void> ausgabeSpeichern(Ausgabe a) async {
    ausgaben.insert(0, a);
    final o = _ordner;
    if (o != null) {
      await File('${o.path}/${a.dateiname}').writeAsString(a.alsText());
      // nur die letzten 30 behalten
      while (ausgaben.length > 30) {
        final alt = ausgaben.removeLast();
        final f = File('${o.path}/${alt.dateiname}');
        if (await f.exists()) await f.delete();
      }
    }
    notifyListeners();
  }

  // ------------------------------------------------------------- Schichten

  String schichtAm(DateTime tag) => schichten[isoDatum(tag)] ?? 'frei';

  void setzeSchicht(DateTime tag, String code) {
    if (code == 'frei') {
      schichten.remove(isoDatum(tag));
    } else {
      schichten[isoDatum(tag)] = code;
    }
    final grenze = isoDatum(DateTime.now().subtract(const Duration(days: 120)));
    schichten.removeWhere((k, _) => k.compareTo(grenze) < 0);
    speichern();
  }

  void setzeMuster(DateTime start, List<String> muster, int tage) {
    for (var i = 0; i < tage; i++) {
      final tag = DateTime(start.year, start.month, start.day + i);
      final code = muster[i % muster.length];
      if (code == 'frei') {
        schichten.remove(isoDatum(tag));
      } else {
        schichten[isoDatum(tag)] = code;
      }
    }
    speichern();
  }

  // ------------------------------------------------------------- Termine

  Tagesplan planFuer(DateTime tag) {
    final d = DateTime(tag.year, tag.month, tag.day);
    final vorher = schichtAm(DateTime(d.year, d.month, d.day - 1));
    final heute = schichtAm(d);
    final regel = regeln.firstWhere((r) => r.passt(vorher, heute),
        orElse: () => Regel(stunde: 8, minute: 0, seiten: mindestSeiten));
    return Tagesplan(d, vorher, heute, regel);
  }

  bool hatAusgabeFuer(DateTime tag) => ausgaben.any((a) => !a.vorschau && a.datum == isoDatum(tag));

  /// Neueste Ausgabe zum Anzeigen (auch Vorschau)
  Ausgabe? get neueste => ausgaben.isEmpty ? null : ausgaben.first;

  /// Neueste echte Ausgabe (für Nachrichtenzeitraum und Nummer)
  Ausgabe? get neuesteEchte {
    for (final a in ausgaben) {
      if (!a.vorschau) return a;
    }
    return null;
  }

  /// Legt einmalig die mitgelieferte Vorschau-Ausgabe ins Archiv.
  Future<void> vorschauEinlesen() async {
    const schluessel = 'vorschau_heute_c';
    final p = _prefs;
    if (p == null || p.getBool(schluessel) == true) return;
    await p.setBool(schluessel, true);
    // ältere Vorschau-Ausgaben ersetzen
    for (final alt in ausgaben.where((a) => a.vorschau).toList()) {
      ausgaben.remove(alt);
      final f = File('${_ordner?.path}/${alt.dateiname}');
      if (await f.exists()) await f.delete();
    }
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/vorschau_2026-11-30b.json')) as Map;
      await ausgabeSpeichern(Ausgabe(
        erstellt: DateTime.now(),
        datum: isoDatum(DateTime.now()), // als Ausgabe von heute anzeigen
        info: j['info'] as String,
        inhalt: Map<String, dynamic>.from(j['inhalt'] as Map),
        meldungen: ((j['meldungen'] as List?) ?? []).map((m) => Map<String, dynamic>.from(m as Map)).toList(),
        nummer: (neuesteEchte?.nummer ?? 0) + 1,
        vorschau: true,
      ));
    } catch (e) {
      debugPrint('MORGENPOST: Vorschau nicht lesbar: $e');
    }
  }

  /// So lange vor der Druckzeit darf die Ausgabe schon erstellt werden.
  static const vorlauf = Duration(minutes: 40);

  /// Ist jetzt eine Ausgabe fällig? Ab kurz vor der Druckzeit bis Mitternacht,
  /// solange es für heute noch keine echte Ausgabe gibt – eine verpasste
  /// Zeitung wird also immer noch am selben Tag nachgeholt.
  bool istFaellig(DateTime jetzt) {
    final p = planFuer(jetzt);
    return !hatAusgabeFuer(jetzt) && !jetzt.isBefore(p.druckzeit.subtract(vorlauf));
  }

  /// Nächster Tag (ab heute), an dem noch eine Ausgabe kommt.
  Tagesplan naechsteAusgabe(DateTime jetzt) {
    final heute = planFuer(jetzt);
    if (!hatAusgabeFuer(jetzt)) return heute;
    return planFuer(DateTime(jetzt.year, jetzt.month, jetzt.day + 1));
  }

  /// Wann die Hintergrundaufgabe das nächste Mal starten soll.
  DateTime naechsterStart(DateTime jetzt) {
    final start = naechsteAusgabe(jetzt).druckzeit.subtract(const Duration(minutes: 25));
    final frueh = jetzt.add(const Duration(minutes: 1));
    return start.isBefore(frueh) ? frueh : start;
  }

  // ------------------------------------------------------------- Sperre

  /// Verhindert, dass App und Hintergrund gleichzeitig eine Ausgabe erstellen.
  Future<bool> sperren() async {
    final p = _prefs;
    if (p == null) return true;
    await p.reload();
    final seit = p.getInt('sperre') ?? 0;
    final jetzt = DateTime.now().millisecondsSinceEpoch;
    if (jetzt - seit < const Duration(minutes: 8).inMilliseconds) return false;
    await p.setInt('sperre', jetzt);
    return true;
  }

  Future<void> entsperren() async => _prefs?.remove('sperre');
}
