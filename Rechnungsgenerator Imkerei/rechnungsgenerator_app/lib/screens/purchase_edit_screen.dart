import 'dart:io';

import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/honey_service.dart';
import '../services/place_service.dart';
import '../services/purchase_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../utils/photo_storage.dart';
import '../widgets/dictate_button.dart';
import '../widgets/name_picker.dart';
import '../widgets/photo_viewer.dart';

/// Eine Lieferung eintragen: was gekommen ist, was es gekostet hat, der
/// Beleg dazu.
///
/// **Der Betrag auf der Rechnung ist die Leitzahl, nicht die Summe der
/// Zeilen.** Versand und Rabatt stehen in keiner Zeile, sind aber
/// Betriebsausgabe wie der Zucker. Darum rechnet dieser Bildschirm den
/// Betrag nicht aus den Posten – er stellt beide Zahlen nebeneinander und
/// lässt den Unterschied stehen.
///
/// Die Posten der Lieferung **sind** die Lagerbuchungen (siehe
/// [StockService.bookPurchase]): Beim Öffnen kommen sie von dort zurück,
/// beim Speichern weichen die alten den neuen. Ein zweites Speichern
/// erhöht den Bestand deshalb nicht noch einmal.
class PurchaseEditScreen extends StatefulWidget {
  /// Null heißt: eine neue Lieferung.
  final String? purchaseId;

  const PurchaseEditScreen({super.key, this.purchaseId});

  @override
  State<PurchaseEditScreen> createState() => _PurchaseEditScreenState();
}

const _peach = Color(0xFFfda085);
const _muted = Color(0xFF8a8a94);
const _red = Color(0xFFff6b7a);
const _green = Color(0xFF22c55e);

/// Eine Zeile im Editor. Die Felder sind Text, solange getippt wird –
/// gerechnet wird erst beim Speichern.
class _Zeile {
  String? itemId;
  final TextEditingController menge;
  final TextEditingController preis;
  final TextEditingController notiz;

  _Zeile({this.itemId, String menge = '', String preis = '', String notiz = ''})
      : menge = TextEditingController(text: menge),
        preis = TextEditingController(text: preis),
        notiz = TextEditingController(text: notiz);

  void dispose() {
    menge.dispose();
    preis.dispose();
    notiz.dispose();
  }
}

/// Eine Zeile zugekauften Honigs im Editor.
///
/// Anders als die Lagerzeilen oben kommt diese **nicht** beim Öffnen
/// zurück: Aus ihr sind Eimer geworden, und die stehen darüber als
/// Bestand. Was hier steht, legt beim Speichern neue Eimer an.
class _HonigZeile {
  String variety = HoneyVarieties.summer;
  final TextEditingController sortenname;
  final TextEditingController anzahl;
  final TextEditingController kg;
  final TextEditingController preis;

  _HonigZeile()
      : sortenname = TextEditingController(),
        anzahl = TextEditingController(text: '1'),
        kg = TextEditingController(),
        preis = TextEditingController();

  void dispose() {
    sortenname.dispose();
    anzahl.dispose();
    kg.dispose();
    preis.dispose();
  }
}

class _PurchaseEditScreenState extends State<PurchaseEditScreen> {
  final _db = DatabaseService();
  final _stock = StockService();

  final _nummer = TextEditingController();
  final _brutto = TextEditingController();
  final _notiz = TextEditingController();

  PurchaseModel? _current;
  List<StockItemModel> _posten = const [];
  final List<_Zeile> _zeilen = [];

  /// Die Eimer, die aus dieser Lieferung schon entstanden sind. Bestand,
  /// keine Eingabe: siehe [HoneyService.createPurchasedBuckets].
  List<HoneyBucketModel> _eimer = const [];

  /// Neu einzutragender Zukauf. Beim Öffnen leer – was schon angelegt ist,
  /// steht in [_eimer].
  final List<_HonigZeile> _honig = [];

  String? _lieferant;
  DateTime _datum = DateTime.now();

  /// Die Orte, an denen etwas liegen kann.
  List<PlaceModel> _orte = const [];

  /// Wohin die Lieferung kommt – **ein** Ort für die ganze Lieferung. Der
  /// Händler liefert auf eine Palette, nicht in vier Regale; verteilt wird
  /// danach am Posten über „Umlagern". Null heißt „ohne Ort".
  ///
  /// Nicht gespeichert, sondern **abgeleitet**: Er steht an den Buchungen
  /// der Lieferung, und beim Öffnen kommt er von dort zurück.
  String? _ort;

  /// Umsatzsteuersatz in Prozent; null heißt „nicht angegeben".
  double? _satz = 19;

  bool _bezahlt = false;
  String? _beleg;

  bool _laedt = true;
  bool _speichert = false;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Lieferung');
    _laden();
  }

  @override
  void dispose() {
    _nummer.dispose();
    _brutto.dispose();
    _notiz.dispose();
    for (final z in _zeilen) {
      z.dispose();
    }
    for (final z in _honig) {
      z.dispose();
    }
    super.dispose();
  }

  Future<void> _laden() async {
    final posten = await _db.getAllStockItems();
    final orte = await PlaceService(_db).storing();
    PurchaseModel? einkauf;
    String? ort;
    var eimer = const <HoneyBucketModel>[];
    final zeilen = <_Zeile>[];
    final id = widget.purchaseId;
    if (id != null) {
      einkauf = await _db.getPurchase(id);
      eimer = await _db.getHoneyBucketsForPurchase(id);
      for (final b in await _db.getStockMovementsForPurchase(id)) {
        // Der Ort der Lieferung steht an ihren Buchungen. Die erste, die
        // einen trägt, gibt ihn her – alle tragen denselben.
        ort ??= b.place;
        zeilen.add(_Zeile(
          itemId: b.itemId,
          menge: AppUtils.formatNumber(b.quantity.abs()),
          preis: b.unitCost == null
              ? ''
              : AppUtils.formatNumber(b.unitCost!, decimalDigits: 2),
          notiz: b.note ?? '',
        ));
      }
    }
    // Hat die Lieferung keine Lagerzeile, steht ihr Ort an den Eimern: auch
    // zugekaufter Honig kommt irgendwo hin.
    if (ort == null) {
      for (final e in eimer) {
        if (e.location != null) {
          ort = e.location;
          break;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _posten = posten;
      _orte = orte;
      _ort = ort;
      _eimer = eimer;
      _current = einkauf;
      if (einkauf != null) {
        _lieferant = einkauf.supplier;
        _nummer.text = einkauf.invoiceNumber ?? '';
        _datum = einkauf.date;
        _brutto.text =
            AppUtils.formatNumber(einkauf.totalGross, decimalDigits: 2);
        _satz = einkauf.vatRate;
        _bezahlt = einkauf.paid;
        _beleg = einkauf.receiptPhoto;
        _notiz.text = einkauf.note ?? '';
      }
      _zeilen
        ..clear()
        ..addAll(zeilen);
      if (_zeilen.isEmpty) _zeilen.add(_Zeile());
      _laedt = false;
    });
  }

  // ── Rechnen ────────────────────────────────────────────────────

  /// Die Zeilen als Buchungsvorlage. Zeilen ohne Posten oder ohne Menge
  /// fallen weg – eine leere Zeile im Editor ist kein Zugang über 0.
  List<PurchaseLine> _zeilenDaten() {
    final liste = <PurchaseLine>[];
    for (final z in _zeilen) {
      final id = z.itemId;
      final menge = AppUtils.parseNumber(z.menge.text);
      if (id == null || menge == null || menge == 0) continue;
      final notiz = z.notiz.text.trim();
      liste.add(PurchaseLine(
        itemId: id,
        quantity: menge,
        unitCost: AppUtils.parseNumber(z.preis.text),
        note: notiz.isEmpty ? null : notiz,
      ));
    }
    return liste;
  }

  /// Die Honigzeilen als Vorlage für neue Eimer. Zeilen ohne Anzahl oder
  /// ohne Einwaage fallen weg – ein Eimer ohne Inhalt ist kein Eimer.
  List<HoneyPurchaseLine> _honigDaten() {
    final liste = <HoneyPurchaseLine>[];
    for (final z in _honig) {
      final anzahl = AppUtils.parseNumber(z.anzahl.text)?.round() ?? 0;
      final kg = AppUtils.parseNumber(z.kg.text);
      if (anzahl <= 0 || kg == null || kg <= 0) continue;
      final name = z.sortenname.text.trim();
      liste.add(HoneyPurchaseLine(
        variety: z.variety,
        varietyName: name.isEmpty ? null : name,
        count: anzahl,
        filledKg: kg,
        pricePerBucket: AppUtils.parseNumber(z.preis.text),
      ));
    }
    return liste;
  }

  /// Was die Zeilen zusammen kosten – null, solange an keiner ein Preis
  /// steht. „0,00 €" wäre etwas anderes als „kein Preis angegeben".
  ///
  /// Der Honig zählt mit: Er steht auf derselben Rechnung wie die Gläser,
  /// und die Zeile unter der Karte vergleicht mit dem Rechnungsbetrag.
  double? get _zeilenSumme {
    double summe = 0;
    var gab = false;
    for (final z in _zeilenDaten()) {
      final wert = z.total;
      if (wert == null) continue;
      summe += wert;
      gab = true;
    }
    for (final eimer in _eimer) {
      final preis = eimer.priceTotal;
      if (preis == null) continue;
      summe += preis;
      gab = true;
    }
    final honig = HoneyPurchaseLine.sum(_honigDaten());
    if (honig != null) {
      summe += honig;
      gab = true;
    }
    return gab ? summe : null;
  }

  StockItemModel? _postenMit(String? id) {
    if (id == null) return null;
    for (final p in _posten) {
      if (p.id == id) return p;
    }
    return null;
  }

  // ── Speichern, löschen ─────────────────────────────────────────

  Future<void> _speichern() async {
    if (_speichert) return;
    final brutto = AppUtils.parseNumber(_brutto.text);
    if (brutto == null) {
      _sage('Was hat die Lieferung gekostet? Der Betrag fehlt.');
      return;
    }
    final zeilen = _zeilenDaten();
    final jetzt = DateTime.now();
    // Neu gebaut statt `copyWith`: Lieferant und Steuersatz sollen sich
    // auch **leeren** lassen, und dafür ist ein null in copyWith blind.
    final einkauf = PurchaseModel(
      id: _current?.id ?? const Uuid().v4(),
      supplier: _lieferant,
      invoiceNumber: _leerAlsNull(_nummer.text),
      date: _datum,
      totalGross: brutto,
      vatRate: _satz,
      paid: _bezahlt,
      receiptPhoto: _beleg,
      note: _leerAlsNull(_notiz.text),
      createdAt: _current?.createdAt ?? jetzt,
      updatedAt: _current == null ? null : jetzt,
    );

    final preise = PurchaseService.priceUpdates(
        purchase: einkauf, lines: zeilen, items: _posten);
    final uebernehmen =
        preise.isEmpty ? const <String>{} : await _fragePreise(preise);
    if (!mounted) return;

    setState(() => _speichert = true);
    try {
      if (_current == null) {
        await _db.insertPurchase(einkauf);
      } else {
        await _db.updatePurchase(einkauf);
      }
      await _stock.bookPurchase(
          purchaseId: einkauf.id,
          lines: zeilen,
          date: _datum,
          place: _ort);
      // Die Eimer entstehen **nach** dem Einkauf: Sie tragen seine
      // Kennung, und die muss in der Datenbank stehen, bevor jemand auf
      // sie zeigt.
      final honig = _honigDaten();
      if (honig.isNotEmpty) {
        await HoneyService().createPurchasedBuckets(
          purchaseId: einkauf.id,
          date: _datum,
          lines: honig,
          beekeeper: _lieferant,
          location: _ort,
        );
      }
      for (final p in preise) {
        if (!uebernehmen.contains(p.item.id)) continue;
        await _db.updateStockItem(
            p.item.copyWith(pricePerUnit: p.newPrice, updatedAt: jetzt));
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _speichert = false);
      _sage('Konnte nicht gespeichert werden: $e');
    }
  }

  /// Die Rückfrage zum Lagerwert. Zurück kommen die Posten, deren Preis
  /// mitziehen soll – nichts anzuhaken ist eine gültige Antwort.
  Future<Set<String>> _fragePreise(List<PriceUpdate> preise) async {
    final gewaehlt = {for (final p in preise) p.item.id};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Preis im Lager mitziehen?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Der Lagerwert rechnet mit dem Preis je Einheit, und der '
                  'steht netto – die Vorsteuer bekommst du zurück.',
                  style: TextStyle(fontSize: 11.5, color: _muted),
                ),
                const SizedBox(height: 8),
                for (final p in preise)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: gewaehlt.contains(p.item.id),
                    onChanged: (an) => setLocal(() => an == true
                        ? gewaehlt.add(p.item.id)
                        : gewaehlt.remove(p.item.id)),
                    title: Text(p.item.displayName,
                        style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      p.oldPrice == null
                          ? 'neu: ${AppUtils.formatCurrency(p.newPrice)} '
                              'je ${p.item.unit}'
                          : '${AppUtils.formatCurrency(p.oldPrice!)} → '
                              '${AppUtils.formatCurrency(p.newPrice)} '
                              'je ${p.item.unit}',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Nicht ändern')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Übernehmen')),
          ],
        ),
      ),
    );
    return ok == true ? gewaehlt : const <String>{};
  }

  Future<void> _loeschen() async {
    final einkauf = _current;
    if (einkauf == null) return;
    final zeilen = _zeilenDaten().length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lieferung löschen'),
        content: Text([
          zeilen == 0
              ? 'Die Lieferung verschwindet.'
              : 'Die Lieferung verschwindet, und ihre $zeilen '
                  '${zeilen == 1 ? 'Buchung geht' : 'Buchungen gehen'} im '
                  'Lager mit.',
          // Die Eimer bleiben: Der Honig steht im Keller, auch ohne Beleg.
          if (_eimer.isNotEmpty)
            _eimer.length == 1
                ? 'Der zugekaufte Eimer ${_eimer.first.code} bleibt im '
                    'Honiglager, nur ohne Lieferung dahinter.'
                : 'Die ${_eimer.length} zugekauften Eimer bleiben im '
                    'Honiglager, nur ohne Lieferung dahinter.',
        ].join('\n\n')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _db.deletePurchase(einkauf.id);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  // ── Belegfoto ──────────────────────────────────────────────────

  Future<void> _belegFoto(ImageSource quelle) async {
    try {
      final gewaehlt = await ImagePicker()
          .pickImage(source: quelle, maxWidth: 1600, imageQuality: 80);
      if (gewaehlt == null) return;
      final name = await PhotoStorage.save(gewaehlt.path);
      final alt = _beleg;
      if (!mounted) return;
      setState(() => _beleg = name);
      // Erst nach dem Übernehmen das alte Bild löschen.
      if (alt != null && alt != name) await PhotoStorage.delete(alt);
    } catch (e) {
      _sage('Foto konnte nicht übernommen werden: $e');
    }
  }

  void _belegQuelle() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Beleg fotografieren'),
              onTap: () {
                Navigator.pop(ctx);
                _belegFoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Aus Galerie wählen'),
              onTap: () {
                Navigator.pop(ctx);
                _belegFoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Die Seite ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_current == null ? 'Neue Lieferung' : 'Lieferung'),
        actions: [
          if (_current != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Lieferung löschen',
              onPressed: _loeschen,
            ),
        ],
      ),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
              // „Speichern" wird mit ihr größer und deckte sonst die letzte
              // Zeile zu.
              padding: EdgeInsets.fromLTRB(16, 12, 16, fabPadding(context)),
              children: [
                _kopf(),
                const SizedBox(height: 12),
                _belegKarte(),
                const SizedBox(height: 12),
                _honigKarte(),
                const SizedBox(height: 12),
                _postenKarte(),
              ],
            ),
      floatingActionButton: _laedt
          ? null
          : FloatingActionButton.extended(
              onPressed: _speichert ? null : _speichern,
              backgroundColor: _peach,
              foregroundColor: Colors.white,
              icon: _speichert
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check),
              label: const Text('Speichern'),
            ),
    );
  }

  Widget _kopf() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NamePickerField(
                feld: NameFields.supplier,
                wert: _lieferant,
                decoration: _deko('Lieferant'),
                onChanged: (name) => setState(() => _lieferant = name),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nummer,
                decoration: _deko('Rechnungsnummer', hinweis: 'z.B. R-4711'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final gewaehlt = await showDatePicker(
                    context: context,
                    initialDate: _datum,
                    firstDate: DateTime(2015),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (gewaehlt != null) setState(() => _datum = gewaehlt);
                },
                icon: const Icon(Icons.event, size: 18),
                label: Text('Geliefert am ${AppUtils.formatDate(_datum)}'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _brutto,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _deko('Betrag brutto (€)',
                    hinweis: 'wie auf der Rechnung'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              const Text('Umsatzsteuer',
                  style: TextStyle(fontSize: 11, color: _muted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final satz in <double?>[19, 7, 0, null])
                    ChoiceChip(
                      label: Text(
                        satz == null
                            ? 'nicht angegeben'
                            : '${AppUtils.formatNumber(satz)} %',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _satz == satz,
                      onSelected: (_) => setState(() => _satz = satz),
                      selectedColor: _peach.withAlpha(51),
                    ),
                ],
              ),
              if (_vorsteuer != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'darin ${AppUtils.formatCurrency(_vorsteuer!)} Vorsteuer',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ),
              if (_orte.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: _ort,
                  isExpanded: true,
                  decoration: _deko('Wohin geliefert'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('— ohne Ort —'),
                    ),
                    for (final o in _orte)
                      DropdownMenuItem<String?>(
                        value: o.name,
                        child: Text(o.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (wert) => setState(() => _ort = wert),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Ein Ort für die ganze Lieferung – Posten wie Eimer. '
                    'Was woandershin soll, lagerst du danach am Posten um; '
                    'der Platz im Regal steht am Eimer.',
                    style: TextStyle(fontSize: 11, color: _muted, height: 1.3),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _bezahlt,
                onChanged: (an) => setState(() => _bezahlt = an),
                title: const Text('bezahlt', style: TextStyle(fontSize: 13)),
                activeThumbColor: _green,
              ),
              TextField(
                controller: _notiz,
                maxLines: 2,
                decoration: _deko('Notiz',
                    hinweis: 'z.B. Palette, Versand inklusive'),
              ),
              DictateButton(
                controller: _notiz,
                prompt: 'Notiz zum Einkauf',
                accent: _peach,
              ),
            ],
          ),
        ),
      );

  /// Die Vorsteuer zum gerade getippten Betrag – null, solange keine
  /// Zahl dasteht oder kein Satz gewählt ist.
  double? get _vorsteuer {
    final brutto = AppUtils.parseNumber(_brutto.text);
    final satz = _satz;
    if (brutto == null || satz == null || satz <= 0) return null;
    return brutto - brutto / (1 + satz / 100);
  }

  Widget _belegKarte() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Beleg',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (_beleg == null)
                OutlinedButton.icon(
                  onPressed: _belegQuelle,
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Beleg fotografieren'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44)),
                )
              else ...[
                FutureBuilder<String>(
                  future: PhotoStorage.resolve(_beleg!),
                  builder: (ctx, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                          height: 120,
                          child: Center(child: CircularProgressIndicator()));
                    }
                    final pfad = snap.data;
                    if (pfad == null) {
                      return const Text('Das Bild ist nicht mehr da.',
                          style: TextStyle(fontSize: 11, color: _muted));
                    }
                    // Antippen macht den Beleg groß auf. Auf einer
                    // Lieferscheinkopie in 160 Punkten Höhe ist keine
                    // Zeile zu lesen; das Ersetzen steht als eigener
                    // Knopf schon darunter.
                    return InkWell(
                      onTap: () =>
                          showPhotos(context, [pfad], title: 'Beleg'),
                      borderRadius: BorderRadius.circular(8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(File(pfad),
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: _belegQuelle,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Anderes Foto'),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final alt = _beleg;
                        setState(() => _beleg = null);
                        if (alt != null) await PhotoStorage.delete(alt);
                      },
                      child: const Text('Entfernen',
                          style: TextStyle(color: _red)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );

  /// Zugekaufter Honig: oben die Eimer, die schon daraus geworden sind,
  /// darunter die Zeilen für neue.
  Widget _honigKarte() {
    final kg = _eimer.fold<double>(0, (s, e) => s + e.filledKg);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Honig zugekauft',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Aus jeder Zeile werden Eimer im Honiglager, jeder mit '
              'eigenem Code. Imker und Kaufdatum kommen von oben.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.3),
            ),
            if (_eimer.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                _eimer.length == 1
                    ? 'Daraus ist 1 Eimer geworden, '
                        '${AppUtils.formatNumber(kg)} kg:'
                    : 'Daraus sind ${_eimer.length} Eimer geworden, '
                        '${AppUtils.formatNumber(kg)} kg:',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              for (final e in _eimer)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${e.code} · ${e.varietyLabel} · '
                          '${AppUtils.formatNumber(e.filledKg)} kg',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        e.priceTotal == null
                            ? 'ohne Preis'
                            : AppUtils.formatCurrency(e.priceTotal!),
                        style: const TextStyle(fontSize: 11, color: _muted),
                      ),
                    ],
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Ein Eimer wird im Honiglager geändert oder gelöscht, '
                  'nicht hier: an ihm hängen Verlauf und Abfüllungen.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.3),
                ),
              ),
            ],
            for (var i = 0; i < _honig.length; i++) ...[
              const SizedBox(height: 10),
              _honigZeile(i),
            ],
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => setState(() => _honig.add(_HonigZeile())),
              icon: const Icon(Icons.add, size: 18),
              label: Text(_honig.isEmpty && _eimer.isEmpty
                  ? 'Honig zugekauft'
                  : 'Zeile dazu'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _honigZeile(int i) {
    final z = _honig[i];
    final anzahl = AppUtils.parseNumber(z.anzahl.text)?.round() ?? 0;
    final kg = AppUtils.parseNumber(z.kg.text);
    final preis = AppUtils.parseNumber(z.preis.text);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x22000000)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: z.variety,
                  isExpanded: true,
                  decoration: _deko('Sorte'),
                  items: [
                    for (final s in HoneyVarieties.all)
                      DropdownMenuItem(
                        value: s,
                        child: Text(HoneyVarieties.labelOf(s),
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (wert) => setState(
                      () => z.variety = wert ?? HoneyVarieties.summer),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: _muted),
                tooltip: 'Zeile entfernen',
                onPressed: () => setState(() {
                  _honig.removeAt(i).dispose();
                }),
              ),
            ],
          ),
          if (z.variety == HoneyVarieties.other) ...[
            const SizedBox(height: 8),
            TextField(
              controller: z.sortenname,
              decoration: _deko('Welche Sorte', hinweis: 'z.B. Phacelia'),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: z.anzahl,
                  keyboardType: TextInputType.number,
                  decoration: _deko('Eimer', hinweis: 'Anzahl'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: z.kg,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _deko('kg je Eimer', hinweis: 'gewogen'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: z.preis,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration:
                _deko('Preis je Eimer (€)', hinweis: 'brutto, optional'),
            onChanged: (_) => setState(() {}),
          ),
          if (anzahl > 1 && kg != null && kg > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                preis == null
                    ? '$anzahl Eimer, zusammen '
                        '${AppUtils.formatNumber(anzahl * kg)} kg'
                    : '$anzahl Eimer, zusammen '
                        '${AppUtils.formatNumber(anzahl * kg)} kg · '
                        '${AppUtils.formatCurrency(anzahl * preis)}',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _postenKarte() {
    final summe = _zeilenSumme;
    final brutto = AppUtils.parseNumber(_brutto.text);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Posten',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              _posten.isEmpty
                  ? 'Im Lager steht noch kein Posten – lege ihn dort an, '
                      'dann lässt er sich hier buchen.'
                  : 'Was davon ins Lager geht. Eine Lieferung ohne Posten '
                      'ist in Ordnung: Porto, Werkzeug, Kursgebühr.',
              style: const TextStyle(fontSize: 11, color: _muted, height: 1.3),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < _zeilen.length; i++) ...[
              _zeile(i),
              const SizedBox(height: 10),
            ],
            if (_posten.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() => _zeilen.add(_Zeile())),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Zeile dazu'),
              ),
            if (summe != null) ...[
              const Divider(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text('Zeilen ${AppUtils.formatCurrency(summe)}',
                        style: const TextStyle(fontSize: 12)),
                  ),
                  if (brutto != null)
                    Text('Rechnung ${AppUtils.formatCurrency(brutto)}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
              if (brutto != null && (brutto - summe).abs() > 0.005)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    (brutto - summe) > 0
                        ? 'Unterschied ${AppUtils.formatCurrency(brutto - summe)} '
                            '– Versand oder etwas ohne Posten.'
                        : 'Unterschied ${AppUtils.formatCurrency(summe - brutto)} '
                            '– ein Rabatt auf der Rechnung?',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _zeile(int i) {
    final z = _zeilen[i];
    final posten = _postenMit(z.itemId);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x22000000)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: z.itemId,
                  isExpanded: true,
                  decoration: _deko('Posten'),
                  items: [
                    for (final p in _posten)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text(p.displayName,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (id) => setState(() => z.itemId = id),
                ),
              ),
              if (_zeilen.length > 1)
                IconButton(
                  icon: const Icon(Icons.close, size: 18, color: _muted),
                  tooltip: 'Zeile entfernen',
                  onPressed: () => setState(() {
                    _zeilen.removeAt(i).dispose();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: z.menge,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _deko('Menge', hinweis: posten?.unit ?? ''),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: z.preis,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _deko('Preis je ${posten?.unit ?? 'Einheit'} (€)',
                      hinweis: 'brutto'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: z.notiz,
            decoration: _deko('Notiz zur Zeile', hinweis: 'optional'),
          ),
        ],
      ),
    );
  }

  InputDecoration _deko(String label, {String? hinweis}) => InputDecoration(
        labelText: label,
        hintText: (hinweis ?? '').isEmpty ? null : hinweis,
        isDense: true,
        border:
            OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      );

  static String? _leerAlsNull(String text) {
    final sauber = text.trim();
    return sauber.isEmpty ? null : sauber;
  }

  void _sage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }
}
