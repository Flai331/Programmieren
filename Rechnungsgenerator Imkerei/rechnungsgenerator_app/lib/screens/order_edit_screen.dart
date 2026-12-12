import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/jar_availability_service.dart';
import '../services/order_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/dictate_button.dart';
import '../widgets/customer_picker.dart';

/// Eine Bestellung aufschreiben: Kunde, Zeilen, Termine. Mehr nicht.
///
/// Kein Preis, keine Nummer, kein Steuersatz, kein Zahlungsziel – das sind
/// Dinge der Rechnung, und die entsteht beim Liefern aus diesem Merkzettel.
/// Der Rechnungs-Editor kann das alles auch, aber für die Frage „wer will was
/// bis wann" sind seine fünf Reiter zu viel.
class OrderEditScreen extends StatefulWidget {
  /// Der Merkzettel, der geändert wird – `null` beim Anlegen.
  final OrderModel? order;

  const OrderEditScreen({super.key, this.order});

  @override
  State<OrderEditScreen> createState() => _OrderEditScreenState();
}

/// Eine Zeile, solange sie noch bearbeitet wird.
///
/// Eigene Klasse und kein [OrderItemModel]: der Text im Zahlenfeld ist noch
/// kein `int` („2" auf dem Weg zu „24"), und ein Modell mit halben Werten
/// wäre eine Lüge. Umgewandelt wird beim Speichern.
class _Zeile {
  final String id;
  String variety;
  final TextEditingController varietyName;
  int jarSizeG;
  final TextEditingController jars;

  _Zeile({
    required this.id,
    required this.variety,
    required this.jarSizeG,
    String? name,
    String? anzahl,
  })  : varietyName = TextEditingController(text: name ?? ''),
        jars = TextEditingController(text: anzahl ?? '');

  void dispose() {
    varietyName.dispose();
    jars.dispose();
  }

  /// Die Anzahl, wie sie gerade im Feld steht – 0, wenn da nichts Gültiges
  /// steht.
  int get anzahl => int.tryParse(jars.text.trim()) ?? 0;

  /// Was diese Zeile sagen würde. Für die Lagerauskunft beim Tippen.
  OrderItemModel get entwurf => OrderItemModel(
        id: id,
        orderId: '',
        variety: variety,
        varietyName: variety == HoneyVarieties.other
            ? _leerIstNull(varietyName.text)
            : null,
        jarSizeG: jarSizeG,
        jars: anzahl,
        createdAt: DateTime.now(),
      );

  static String? _leerIstNull(String? wert) {
    final getrimmt = (wert ?? '').trim();
    return getrimmt.isEmpty ? null : getrimmt;
  }
}

class _OrderEditScreenState extends State<OrderEditScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _warn = Color(0xFFff6b6b);

  final _db = DatabaseService();
  final _orders = OrderService();

  final _note = TextEditingController();
  final List<_Zeile> _zeilen = [];

  CustomerModel? _kunde;
  DateTime? _wunsch;
  DateTime? _plan;

  /// Der Bestand, nur für die Auskunft unter den Zeilen.
  List<StockBalance> _bestand = const [];

  /// Was die **anderen** offenen Bestellungen schon versprochen haben.
  ///
  /// Ohne das warnt der Bildschirm nie: Die Zeilenauskunft darunter hält
  /// diese eine Zeile gegen den ganzen Bestand und meldet „genug da",
  /// während drei andere Bestellungen denselben Bestand längst verplant
  /// haben.
  ///
  /// Die Bestellung, die hier gerade geändert wird, ist **ausgeklammert** –
  /// sonst warnte der Bildschirm vor sich selbst.
  List<JarPool> _toepfe = const [];

  /// Die Größen, die die Chips anbieten: die üblichen, dazu jede, zu der es
  /// schon einen **Honigposten** gibt – sonst wäre ein 400-g-Glas aus dem
  /// eigenen Lager hier unerreichbar.
  ///
  /// Nur gefüllte Gläser, mit Absicht: Bestellt wird Honig, und ein
  /// Füllgewicht, das es nur als Etikett gibt, wäre hier ein Angebot, das
  /// die Imkerei nicht liefern kann.
  List<int> _groessen = JarSizes.standard;

  bool _laedt = true;
  bool _speichert = false;

  bool get _istNeu => widget.order == null;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad(
        _istNeu ? 'Bestellung anlegen' : 'Bestellung ändern');
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    for (final z in _zeilen) {
      z.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bestand = await StockService().loadBalances();
      final groessen = JarSizes.offered([
        for (final b in bestand)
          if (b.item.isFilledJar) b.item.jarSizeG,
      ]);

      final toepfe = JarAvailability.pools(
        orders: await _db.getAllOrders(),
        items: await _db.getAllOrderItems(),
        invoices: await _db.getAllInvoices(),
        stock: bestand,
        exceptOrderId: widget.order?.id,
      );

      final alt = widget.order;
      CustomerModel? kunde;
      final zeilen = <_Zeile>[];
      if (alt != null) {
        kunde = await _db.getCustomer(alt.customerId);
        for (final z in await _db.getOrderItems(alt.id)) {
          zeilen.add(_Zeile(
            id: z.id,
            variety: z.variety,
            jarSizeG: z.jarSizeG,
            name: z.varietyName,
            anzahl: z.jars.toString(),
          ));
        }
        _note.text = alt.note ?? '';
      }

      if (!mounted) return;
      setState(() {
        _bestand = bestand;
        _toepfe = toepfe;
        _groessen = groessen;
        _kunde = kunde;
        _wunsch = alt?.wantedBy;
        _plan = alt?.plannedDate;
        _zeilen
          ..clear()
          ..addAll(zeilen);
        // Beim Anlegen steht gleich eine leere Zeile da: ohne sie wäre der
        // erste Schritt „Zeile dazu" statt „Sorte wählen".
        if (_zeilen.isEmpty) _zeilen.add(_neueZeile());
        _laedt = false;
      });
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'OrderEdit._load');
      if (mounted) setState(() => _laedt = false);
    }
  }

  _Zeile _neueZeile() => _Zeile(
        id: const Uuid().v4(),
        variety: HoneyVarieties.summer,
        jarSizeG: _groessen.contains(500) ? 500 : _groessen.first,
      );

  Future<void> _pickKunde() async {
    final gewaehlt = await showDialog<CustomerModel>(
      context: context,
      builder: (_) => const CustomerPicker(),
    );
    if (gewaehlt != null && mounted) setState(() => _kunde = gewaehlt);
  }

  Future<void> _pickDatum({required bool wunsch}) async {
    final jetzt = DateTime.now();
    final aktuell = wunsch ? _wunsch : _plan;
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: aktuell ?? jetzt,
      firstDate: DateTime(jetzt.year - 1),
      lastDate: DateTime(jetzt.year + 3),
      helpText: wunsch ? 'Spätestens wann?' : 'Geplanter Liefertermin',
    );
    if (gewaehlt == null || !mounted) return;
    setState(() {
      if (wunsch) {
        _wunsch = gewaehlt;
      } else {
        _plan = gewaehlt;
      }
    });
  }

  /// Was gespeichert würde – oder die Erklärung, warum nicht.
  String? get _einwand {
    if (_kunde == null) return 'Wer bestellt denn?';
    final gefuellt = _zeilen.where((z) => z.anzahl > 0).toList();
    if (gefuellt.isEmpty) return 'Wieviele Gläser wovon?';
    return null;
  }

  Future<void> _save() async {
    final einwand = _einwand;
    if (einwand != null) {
      _snack(einwand, err: true);
      return;
    }
    setState(() => _speichert = true);
    try {
      // Zeilen ohne Anzahl fallen weg, statt als „0 Gläser" dazustehen: eine
      // leere Zeile ist ein Zettel, auf dem nichts steht.
      final posten = <OrderItemModel>[
        for (final z in _zeilen)
          if (z.anzahl > 0) z.entwurf,
      ];

      final alt = widget.order;
      final ergebnis = alt == null
          ? await _orders.create(
              customerId: _kunde!.id,
              items: posten,
              wantedBy: _wunsch,
              plannedDate: _plan,
              note: _note.text,
            )
          : await _orders.update(
              alt,
              customerId: _kunde!.id,
              items: posten,
              wantedBy: _wunsch,
              plannedDate: _plan,
              note: _note.text,
            );
      if (mounted) Navigator.of(context).pop(ergebnis);
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'OrderEdit._save');
      _snack('Fehler: $e', err: true);
      if (mounted) setState(() => _speichert = false);
    }
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: err ? Colors.red : null),
    );
  }

  InputDecoration _deco(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      );

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t,
            style: const TextStyle(
                color: _peach, fontSize: 14, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_istNeu ? 'Neue Bestellung' : 'Bestellung'),
      ),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                _section('Kunde'),
                OutlinedButton.icon(
                  onPressed: _pickKunde,
                  icon: const Icon(Icons.person_outline, size: 18),
                  label: Text(_kunde?.name ?? 'Kunde auswählen'),
                ),
                const SizedBox(height: 18),

                _section('Was'),
                for (var i = 0; i < _zeilen.length; i++) _zeilenKarte(i),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _zeilen.add(_neueZeile())),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Zeile dazu'),
                  ),
                ),
                const SizedBox(height: 10),

                _section('Wann'),
                // Zwei Termine, weil sie Verschiedenes sagen: die Zusage an
                // den Kunden und der eigene Plan. Beide dürfen leer bleiben.
                _terminZeile(
                  'Spätestens',
                  _wunsch,
                  'wann will der Kunde sie haben?',
                  () => _pickDatum(wunsch: true),
                  () => setState(() => _wunsch = null),
                ),
                const SizedBox(height: 8),
                _terminZeile(
                  'Geplant',
                  _plan,
                  'wann willst du liefern?',
                  () => _pickDatum(wunsch: false),
                  () => setState(() => _plan = null),
                ),
                const SizedBox(height: 18),

                _section('Notiz'),
                TextField(
                  controller: _note,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _deco('Notiz',
                      hint: 'z.B. holt selbst ab, klingelt hinten'),
                ),
                DictateButton(
                  controller: _note,
                  prompt: 'Notiz zur Bestellung',
                  accent: _peach,
                ),
                const SizedBox(height: 22),

                ElevatedButton.icon(
                  onPressed: _speichert ? null : _save,
                  icon: const Icon(Icons.check),
                  label: Text(_speichert ? 'Speichert …' : 'Speichern'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _peach,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _terminZeile(String label, DateTime? datum, String hint,
      VoidCallback waehlen, VoidCallback loeschen) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: waehlen,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                datum == null
                    ? '$label: $hint'
                    : '$label: ${AppUtils.formatDate(datum)}',
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        if (datum != null)
          IconButton(
            onPressed: loeschen,
            icon: const Icon(Icons.close, size: 18, color: _muted),
            tooltip: 'Termin löschen',
          ),
      ],
    );
  }

  /// Was nach **allen anderen** offenen Bestellungen noch frei ist –
  /// `null`, wenn es dazu nichts zu sagen gibt.
  ///
  /// Nichts zu sagen gibt es in zwei Fällen, und in beiden wäre ein Satz
  /// hier nur Lärm: Der Posten wird im Lager nicht geführt (dann steht das
  /// schon in der Zeile darüber), oder keine andere Bestellung will diese
  /// Sorte in dieser Größe (dann ist „frei" dieselbe Zahl wie „da", und
  /// dieselbe Zahl zweimal ist kein Hinweis).
  ({bool warnt, String text})? _freiHinweis(_Zeile zeile) {
    final anzahl = zeile.anzahl;
    if (anzahl <= 0) return null;
    final topf =
        JarAvailability.poolFor(_toepfe, zeile.variety, zeile.jarSizeG);
    if (topf == null || !topf.isTracked || topf.promised == 0) return null;

    final frei = topf.free!;
    if (frei < anzahl) {
      return (warnt: true, text: topf.warnungFuer(anzahl));
    }
    return (
      warnt: false,
      text: 'nach den anderen Bestellungen: ${topf.freeLabel}'
    );
  }

  Widget _zeilenKarte(int index) {
    final zeile = _zeilen[index];
    // Die Auskunft gilt der Zeile, wie sie gerade dasteht – beim Tippen zieht
    // sie mit.
    final deckung =
        OrderService.coverage([zeile.entwurf], _bestand).single;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Zeile ${index + 1}',
                      style: const TextStyle(
                          fontSize: 10,
                          color: _muted,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5)),
                ),
                if (_zeilen.length > 1)
                  IconButton(
                    onPressed: () => setState(() {
                      _zeilen.removeAt(index).dispose();
                    }),
                    icon: const Icon(Icons.delete_outline,
                        size: 18, color: _muted),
                    tooltip: 'Zeile weg',
                  ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in HoneyVarieties.all)
                  ChoiceChip(
                    label: Text(HoneyVarieties.labelOf(s),
                        style: const TextStyle(fontSize: 11)),
                    selected: zeile.variety == s,
                    onSelected: (_) => setState(() => zeile.variety = s),
                    selectedColor: _peach,
                    labelStyle: TextStyle(
                      color: zeile.variety == s ? Colors.white : null,
                      fontWeight:
                          zeile.variety == s ? FontWeight.w600 : null,
                    ),
                  ),
              ],
            ),
            if (zeile.variety == HoneyVarieties.other) ...[
              const SizedBox(height: 10),
              TextField(
                controller: zeile.varietyName,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: _deco('Sortenname', hint: 'z.B. Phacelia'),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final g in _groessen)
                        ChoiceChip(
                          label: Text(JarSizes.labelOf(g),
                              style: const TextStyle(fontSize: 11)),
                          selected: zeile.jarSizeG == g,
                          onSelected: (_) =>
                              setState(() => zeile.jarSizeG = g),
                          selectedColor: _peach,
                          labelStyle: TextStyle(
                            color:
                                zeile.jarSizeG == g ? Colors.white : null,
                            fontWeight:
                                zeile.jarSizeG == g ? FontWeight.w600 : null,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 86,
                  child: TextField(
                    controller: zeile.jars,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: _deco('Gläser'),
                  ),
                ),
              ],
            ),
            if (zeile.anzahl > 0) ...[
              const SizedBox(height: 8),
              // Hinweis, kein Hindernis: bestellt wird, was der Kunde will,
              // und abgefüllt wird danach. Dass es noch nicht da ist, ist
              // genau die Auskunft, die man beim Aufschreiben braucht.
              Text(
                deckung.isShort
                    ? '${deckung.stockLabel} – es fehlen '
                        '${deckung.missing.toStringAsFixed(0)}'
                    : deckung.stockLabel,
                style: TextStyle(
                  fontSize: 11,
                  color: deckung.isShort ? _warn : _muted,
                  fontWeight: deckung.isShort ? FontWeight.w600 : null,
                ),
              ),
              // Und die Zahl, die die Zeile darüber nicht kennt: was nach
              // **allen** anderen offenen Bestellungen noch frei ist. Die
              // Zeile darüber kann „60 von 12 da" sagen, während drei
              // andere Bestellungen dieselben 60 längst verplant haben.
              if (_freiHinweis(zeile) case final hinweis?) ...[
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                        hinweis.warnt
                            ? Icons.warning_amber_rounded
                            : Icons.local_shipping_outlined,
                        size: 13,
                        color: hinweis.warnt ? _warn : _muted),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        hinweis.text,
                        style: TextStyle(
                          fontSize: 11,
                          color: hinweis.warnt ? _warn : _muted,
                          fontWeight:
                              hinweis.warnt ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
