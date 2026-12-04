import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/code_scan_service.dart';
import '../services/database_service.dart';
import '../services/nfc_service.dart';
import '../services/scan_service.dart';
import '../widgets/name_picker.dart';
import 'bottling_screen.dart';
import 'camera_scan_screen.dart';
import 'hive_edit_screen.dart';
import 'honey_bucket_screen.dart';
import 'melitherm_screen.dart';
import 'place_screen.dart';
import 'shelf_screen.dart';
import 'warmer_screen.dart';

/// Scannen: einen Code lesen und dorthin gehen, wo er hingehört.
///
/// Drei Wege hinein — der **Sucher** (das laufende Kamerabild), ein
/// **Foto** von einem QR-Code, oder ein **Chip** an der Rückseite des
/// Handys. Was danach passiert, entscheidet [ScanService.resolve]:
///
/// * **Volk** oder **Eimer** → der Bildschirm dieses Dings geht auf.
/// * **Ort** → das Blatt „Was hier steht" (siehe [PlaceScreen]).
/// * **unbekannt** → die Rückfrage, wozu die Nummer gehört. Danach derselbe
///   Weg wie oben, sofort.
///
/// **Der rohe Inhalt bleibt sichtbar.** Was gelesen wurde, steht unter den
/// Knöpfen im Wortlaut — die Chip-Nummer, der gelesene Text, die
/// Fehlermeldung. Dieser Bildschirm war zuerst eine Probe, und das war
/// nützlich: Wer einen Code scannt, der nicht ankommt, will wissen, was
/// ankam. Eine freundliche Zusammenfassung verschweigt genau das.
///
/// **Alle drei Wege laufen hier zusammen.** Der Sucher
/// ([CameraScanScreen]) liest nur und gibt den Code zurück; was daraus
/// wird, entscheidet weiter [_verarbeite]. So gibt es einen Weg vom Code
/// zum Blatt und nicht zwei — und die Rückfrage „Wozu gehört diese
/// Nummer?" steht an einer Stelle.
///
/// Das Foto bleibt daneben stehen und ist kein Notnagel: Es ist der Weg
/// für den Code, der nicht scharf werden will. Zweimal zielen geht beim
/// Standbild, im Strom nicht.
class ScanScreen extends StatefulWidget {
  /// Gleich in den Sucher springen, ohne dieses Blatt abzuwarten.
  ///
  /// Der „Scannen"-Knopf auf dem Startbildschirm tut das: Antippen,
  /// Kamera an. Wer zurückgeht, landet hier — und hier stehen Foto und
  /// NFC. Darum ist dieses Blatt der Einstieg und nicht der Umweg.
  final bool startInViewfinder;

  const ScanScreen({super.key, this.startInViewfinder = false});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _ok = Color(0xFF10b981);
  static const Color _warn = Color(0xFFef4444);
  static const Color _grau = Color(0xFF8a8a94);

  final CodeScanService _codes = CodeScanService();
  final ScanService _scan = ScanService();
  final DatabaseService _db = DatabaseService();

  /// Was beim QR-Lesen herauskam, Zeile für Zeile. Leer heißt: noch nicht
  /// versucht.
  final List<String> _qrZeilen = [];
  bool _qrLaeuft = false;

  final List<String> _nfcZeilen = [];
  bool _nfcLaeuft = false;

  @override
  void initState() {
    super.initState();
    if (widget.startInViewfinder) {
      // Nach dem ersten Bild, nicht während des Aufbaus: Vorher gibt es
      // keinen Weg, auf den sich etwas schieben ließe.
      WidgetsBinding.instance.addPostFrameCallback((_) => _sucher());
    }
  }

  @override
  void dispose() {
    _codes.dispose();
    NfcService.cancel();
    super.dispose();
  }

  // ── Der Sucher ─────────────────────────────────────────────────

  /// Den Sucher aufmachen und mit dem Ergebnis dasselbe tun wie mit
  /// einem Code vom Foto.
  Future<void> _sucher() async {
    final wert = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const CameraScanScreen()),
    );
    if (!mounted || wert == null) return;
    setState(() {
      _qrZeilen
        ..clear()
        ..add('Aus dem Sucher gelesen: $wert');
    });
    await _verarbeite(wert, ScanSources.qr);
  }

  // ── QR ─────────────────────────────────────────────────────────

  Future<void> _leseQr() async {
    setState(() {
      _qrLaeuft = true;
      _qrZeilen.clear();
    });
    final zeilen = <String>[];
    String? wert;
    try {
      final bild = await ImagePicker().pickImage(
        source: ImageSource.camera,
        // Ein QR-Code lebt von Kanten wie Handschrift. Das Bild wird
        // nicht aufbewahrt, es ist nur Zwischenstand der Lesung.
        maxWidth: 2400,
        imageQuality: 95,
      );
      if (bild == null) {
        zeilen.add('Abgebrochen – kein Foto gemacht.');
      } else {
        final lesung = await _codes.read(bild.path);
        if (lesung.error != null) {
          zeilen.add('Die Erkennung lief nicht: ${lesung.error}');
        } else if (lesung.isEmpty) {
          zeilen.add('Erkennung lief, aber kein QR-Code im Bild.');
        } else {
          zeilen.add('${lesung.codes.length} Code(s) gelesen:');
          zeilen.addAll(lesung.codes);
          wert = await _einerVon(lesung.codes);
        }
      }
    } catch (e) {
      zeilen.add('Kamera nicht verfügbar: $e');
    }
    if (!mounted) return;
    setState(() {
      _qrLaeuft = false;
      _qrZeilen.addAll(zeilen);
    });
    if (wert != null) await _verarbeite(wert, ScanSources.qr);
  }

  /// Bei mehreren Codes im Bild: fragen, welcher gemeint ist.
  ///
  /// Auf einem Blatt mit zehn Etiketten sind zehn Codes, und der erste ist
  /// nicht der gesuchte. Geraten wird nicht.
  Future<String?> _einerVon(List<String> codes) async {
    if (codes.isEmpty) return null;
    if (codes.length == 1) return codes.first;
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Welcher Code?'),
        children: [
          for (final code in codes)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(code),
              child: Text(code, style: const TextStyle(fontSize: 13)),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
  }

  // ── NFC ────────────────────────────────────────────────────────

  Future<void> _leseNfc() async {
    setState(() {
      _nfcLaeuft = true;
      _nfcZeilen.clear();
    });
    final zeilen = <String>[];
    String? wert;
    final stand = await NfcService.state();
    zeilen.add('Gerät: ${_standText(stand)}');

    if (stand == NfcState.bereit) {
      final chip = await NfcService.readOnce();
      if (chip == null) {
        zeilen.add('Kein Chip angelegt (oder nicht gelesen).');
      } else {
        zeilen.add('Nummer: ${chip.id}');
        zeilen.add('Techniken: ${chip.techniken.join(', ')}');
        zeilen.add('Inhalt: ${chip.text ?? '— leer —'}');
        zeilen.add(
          'Platz: ${chip.platzBytes == null ? 'kein NDEF' : '${chip.platzBytes} Bytes'}'
          '${chip.beschreibbar == true ? ' · beschreibbar' : ''}'
          '${chip.beschreibbar == false ? ' · nur lesbar' : ''}',
        );
        wert = chip.scanValue;
      }
    }

    if (!mounted) return;
    setState(() {
      _nfcLaeuft = false;
      _nfcZeilen.addAll(zeilen);
    });
    if (wert != null) await _verarbeite(wert, ScanSources.nfc);
  }

  static String _standText(NfcState s) => switch (s) {
        NfcState.bereit => 'NFC ist da und an',
        NfcState.aus => 'NFC ist da, aber abgeschaltet – '
            'in den Android-Einstellungen anmachen',
        NfcState.fehlt => 'kein NFC auf diesem Gerät',
      };

  // ── Vom Wert zum Ding ──────────────────────────────────────────

  Future<void> _verarbeite(String wert, String source) async {
    var treffer = await _scan.resolve(wert, source: source);

    if (treffer.isUnknown) {
      final gelernt = await _zuordnen(wert, source);
      if (gelernt == null) return;
      treffer = gelernt;
    } else if (treffer.needsConfirmation) {
      // Nachgebessert heißt vorlegen. Ein Eimer, den die App sich
      // zusammengereimt hat, wird nicht stillschweigend geöffnet.
      if (!await _bestaetigen(treffer)) return;
    }

    await _oeffne(treffer);
  }

  Future<bool> _bestaetigen(ScanHit treffer) async {
    if (!mounted) return false;
    final ja = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Ist das der richtige?'),
        content: Text(
          'Gelesen wurde „${treffer.value}". Das passt nicht Zeichen für '
          'Zeichen, am nächsten dran ist ${_beschreibung(treffer)}.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Nein')),
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Ja, öffnen')),
        ],
      ),
    );
    return ja == true;
  }

  static String _beschreibung(ScanHit treffer) => switch (treffer.kind) {
        ScanKinds.hive => 'Volk ${treffer.hive!.displayLabel}',
        ScanKinds.bucket => 'Eimer ${treffer.bucket!.code}',
        ScanKinds.place => 'Ort „${treffer.place}"',
        _ => 'nichts',
      };

  Future<void> _oeffne(ScanHit treffer) async {
    if (!mounted) return;
    switch (treffer.kind) {
      case ScanKinds.hive:
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => HiveEditScreen(hiveId: treffer.hive!.id),
        ));
      case ScanKinds.bucket:
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => HoneyBucketScreen(bucketId: treffer.bucket!.id),
        ));
      case ScanKinds.place:
        // Ein Aufkleber mit Rolle meint die Arbeit, nicht die Liste: am
        // Wärmeschrank will man Eimer hineinstellen und nicht lesen, was
        // dort steht.
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => switch (treffer.role) {
            ScanRoles.warmer => WarmerScreen(place: treffer.place!),
            ScanRoles.melitherm => MelithermScreen(place: treffer.place!),
            ScanRoles.bottling => BottlingScreen(place: treffer.place!),
            ScanRoles.shelf => ShelfScreen(place: treffer.place!),
            // Ohne Rolle – und auch bei einer, die diese Fassung nicht kennt:
            // die Ortsliste führt nirgends ins Leere.
            _ => PlaceScreen(name: treffer.place!),
          },
        ));
    }
  }

  // ── Die Rückfrage beim ersten Scan ─────────────────────────────

  /// „Wozu gehört diese Nummer?" — und danach steht sie fest.
  ///
  /// Gibt den Treffer zurück, der aus dem Lernen folgt, oder null, wenn
  /// abgebrochen wurde. Der Scan geht dann gleich weiter dorthin: Wer einen
  /// Chip zuordnet, will danach den Eimer sehen und nicht noch einmal
  /// scannen.
  Future<ScanHit?> _zuordnen(String wert, String source) async {
    if (!mounted) return null;
    final art = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Wozu gehört diese Nummer?'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              '${ScanSources.label(source)}: $wert\n\n'
              'Die App kennt diese Nummer nicht. Einmal zugeordnet, führt '
              'sie künftig direkt zum Ziel.',
              style: const TextStyle(fontSize: 12, color: _grau),
            ),
          ),
          for (final k in ScanKinds.all)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(k),
              child: Row(
                children: [
                  Icon(_symbolFuer(k), size: 18, color: _peach),
                  const SizedBox(width: 12),
                  Text(ScanKinds.label(k),
                      style: const TextStyle(fontSize: 15)),
                ],
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
    if (art == null) return null;

    switch (art) {
      case ScanKinds.hive:
        final volk = await _waehleVolk();
        if (volk == null) return null;
        await _scan.learn(
            value: wert,
            source: source,
            kind: ScanKinds.hive,
            target: volk.id);
        _gemerkt('Volk ${volk.displayLabel}');
        return ScanHit.hive(wert.trim(), volk);
      case ScanKinds.bucket:
        final eimer = await _waehleEimer();
        if (eimer == null) return null;
        await _scan.learn(
            value: wert,
            source: source,
            kind: ScanKinds.bucket,
            target: eimer.id);
        _gemerkt('Eimer ${eimer.code}');
        return ScanHit.bucket(wert.trim(), eimer);
      case ScanKinds.place:
        final ort = await _waehleOrt();
        if (ort == null) return null;
        final rolle = await _waehleRolle(ort);
        // Abgebrochen heißt abgebrochen – auch hier, sonst klebte der
        // Aufkleber an einem Ort, den niemand bestätigt hat.
        if (rolle == null) return null;
        await _scan.learn(
            value: wert,
            source: source,
            kind: ScanKinds.place,
            target: ort,
            role: rolle.isEmpty ? null : rolle);
        _gemerkt('Ort „$ort"'
            '${rolle.isEmpty ? '' : ' – ${ScanRoles.label(rolle)}'}');
        return ScanHit.place(wert.trim(), ort,
            role: rolle.isEmpty ? null : rolle);
    }
    return null;
  }

  void _gemerkt(String was) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('✓ Gemerkt: $was')));
  }

  static IconData _symbolFuer(String kind) => switch (kind) {
        ScanKinds.hive => Icons.hive_outlined,
        ScanKinds.bucket => Icons.inventory_2_outlined,
        ScanKinds.place => Icons.place_outlined,
        _ => Icons.help_outline,
      };

  Future<HiveModel?> _waehleVolk() async {
    final voelker = await _db.getAllHives();
    if (!mounted) return null;
    if (voelker.isEmpty) {
      _nichtsDa('Es gibt noch kein Volk, dem die Nummer gehören könnte.');
      return null;
    }
    return _waehleAus<HiveModel>(
      titel: 'Welches Volk?',
      eintraege: voelker,
      symbol: Icons.hive_outlined,
      titelVon: (v) => v.displayLabel,
      zeileVon: (v) => v.location ?? '',
    );
  }

  Future<HoneyBucketModel?> _waehleEimer() async {
    final eimer = await _db.getAllHoneyBuckets();
    if (!mounted) return null;
    if (eimer.isEmpty) {
      _nichtsDa('Es gibt noch keinen Eimer, dem die Nummer gehören könnte.');
      return null;
    }
    return _waehleAus<HoneyBucketModel>(
      titel: 'Welcher Eimer?',
      eintraege: eimer,
      symbol: Icons.inventory_2_outlined,
      titelVon: (e) => e.code,
      zeileVon: (e) => '${e.varietyLabel} · ${e.stateLabel}',
    );
  }

  /// Den Ort wählen: aus derselben Auswahl wie am Volk und am Eimer.
  ///
  /// Die Namen sind gelesen, nicht gespeichert ([NameFields.placeOrSpot]):
  /// Ein Verzeichnis der Orte wäre eine zweite Wahrheit neben den Plätzen
  /// an Eimern und Völkern. Wer einen neuen tippt, legt ihn damit an.
  Future<String?> _waehleOrt() async {
    final name = await askForName(context, feld: NameFields.placeOrSpot);
    final getrimmt = (name ?? '').trim();
    return getrimmt.isEmpty ? null : getrimmt;
  }

  /// „Was passiert an diesem Platz?"
  ///
  /// Ein leerer Text heißt „gewöhnlicher Ort", null heißt abgebrochen. Die
  /// Unterscheidung zählt: Das eine ist eine Antwort, das andere keine.
  Future<String?> _waehleRolle(String ort) async {
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Was passiert an „$ort"?'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'Unter jeder Wahl steht, was der Aufkleber dann tut. Ändern '
              'lässt es sich später in der Karte „Aufkleber und Chips".',
              style: TextStyle(fontSize: 12, color: _grau),
            ),
          ),
          _rollenWahl(dialog, null),
          for (final rolle in ScanRoles.all) _rollenWahl(dialog, rolle),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
  }

  /// Eine Zeile der Rollenwahl. `null` ist der gewöhnliche Ort; der gibt
  /// einen leeren Text zurück, weil null schon „abgebrochen" heißt.
  Widget _rollenWahl(BuildContext dialog, String? rolle) => SimpleDialogOption(
        onPressed: () => Navigator.of(dialog).pop(rolle ?? ''),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(_symbolFuerRolle(rolle), size: 18, color: _peach),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ScanRoles.label(rolle),
                      style: const TextStyle(fontSize: 15)),
                  Text(ScanRoles.hint(rolle),
                      style: const TextStyle(fontSize: 11, color: _grau)),
                ],
              ),
            ),
          ],
        ),
      );

  /// Jede Rolle ihr eigenes Sinnbild. Vorher trugen alle den Thermostat —
  /// am Regal wäre das schlicht falsch.
  static IconData _symbolFuerRolle(String? rolle) => switch (rolle) {
        ScanRoles.warmer => Icons.thermostat,
        ScanRoles.melitherm => Icons.sync,
        ScanRoles.bottling => Icons.local_drink_outlined,
        ScanRoles.shelf => Icons.shelves,
        _ => Icons.place_outlined,
      };

  Future<T?> _waehleAus<T>({
    required String titel,
    required List<T> eintraege,
    required IconData symbol,
    required String Function(T) titelVon,
    required String Function(T) zeileVon,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (blatt) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Text(titel,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            for (final e in eintraege)
              ListTile(
                leading: Icon(symbol, color: _peach),
                title: Text(titelVon(e), style: const TextStyle(fontSize: 15)),
                subtitle: zeileVon(e).isEmpty
                    ? null
                    : Text(zeileVon(e),
                        style:
                            const TextStyle(fontSize: 12, color: _grau)),
                onTap: () => Navigator.of(blatt).pop(e),
              ),
          ],
        ),
      ),
    );
  }

  void _nichtsDa(String satz) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(satz)));
  }

  // ── Oberfläche ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scannen'),
        backgroundColor: _peach,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Code lesen und hingehen',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Ein Volk und ein Eimer tragen ihre Kennung selbst — die kennt '
            'die App sofort. Jede andere Nummer wird beim ersten Scan '
            'einmal zugeordnet und führt danach direkt zum Ziel.',
            style: TextStyle(fontSize: 12, color: _grau),
          ),
          const SizedBox(height: 24),
          _karte(
            titel: 'Sucher',
            hinweis: 'Das laufende Kamerabild. Code hinhalten, es rastet '
                'ein. Steht mehr als ein Code im Bild, löst nichts aus — '
                'dann näher ran, damit nie der falsche Eimer aufgeht.',
            knopf: 'Kamera',
            symbol: Icons.center_focus_strong,
            laeuft: false,
            laufText: '',
            zeilen: const [],
            druck: _sucher,
          ),
          const SizedBox(height: 20),
          _karte(
            titel: 'QR-Code vom Foto',
            hinweis: 'Fotografiere einen QR-Code – zum Beispiel den auf '
                'einer Stockkarte. Gelesen wird vom Bild, nicht aus '
                'einem laufenden Kamerabild.',
            knopf: 'QR lesen',
            symbol: Icons.qr_code_scanner,
            laeuft: _qrLaeuft,
            laufText: 'Lese das Foto …',
            zeilen: _qrZeilen,
            druck: _leseQr,
          ),
          const SizedBox(height: 20),
          _karte(
            titel: 'NFC-Chip',
            hinweis: 'Antippen und dann einen Chip oder eine Karte an die '
                'Rückseite des Handys halten. Nach 25 Sekunden gibt es '
                'auf. Geschrieben wird hier nichts.',
            knopf: 'NFC lesen',
            symbol: Icons.nfc,
            laeuft: _nfcLaeuft,
            laufText: 'Warte auf einen Chip …',
            zeilen: _nfcZeilen,
            druck: _leseNfc,
          ),
        ],
      ),
    );
  }

  Widget _karte({
    required String titel,
    required String hinweis,
    required String knopf,
    required IconData symbol,
    required bool laeuft,
    required String laufText,
    required List<String> zeilen,
    required Future<void> Function() druck,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titel,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(hinweis, style: const TextStyle(fontSize: 12, color: _grau)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: laeuft ? null : druck,
                icon: Icon(symbol),
                label: Text(knopf),
              ),
            ),
            if (laeuft) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      laufText,
                      style: const TextStyle(fontSize: 12, color: _grau),
                    ),
                  ),
                ],
              ),
            ],
            if (zeilen.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFf5f5f7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final z in zeilen)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: SelectableText(
                          z,
                          style: TextStyle(
                            fontSize: 12,
                            // Rot nur für das, was wirklich schiefging –
                            // „kein Code im Bild" ist kein Fehlschlag
                            // des Pakets, sondern ein Zielfehler.
                            color: _zeilenFarbe(z),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Color _zeilenFarbe(String zeile) {
    if (zeile.startsWith('Die Erkennung lief nicht') ||
        zeile.startsWith('Kamera nicht verfügbar') ||
        zeile.contains('kein NFC auf diesem Gerät')) {
      return _warn;
    }
    if (zeile.startsWith('Nummer:') || zeile.endsWith('gelesen:')) return _ok;
    return const Color(0xFF2d2d35);
  }
}
