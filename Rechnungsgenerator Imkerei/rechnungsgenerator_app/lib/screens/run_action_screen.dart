import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/booking_service.dart';
import '../services/database_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'booking_rules_screen.dart';
import 'stock_item_screen.dart';

/// Eine Handlung ausführen: Anzahl eintippen, die Buchungen sehen, buchen.
///
/// **Der Ort, der den eigenen Handlungen vorher fehlte.** Regeln ließen sich
/// schreiben, aber nur das Abfüllen hatte einen Knopf, der sie anwendet –
/// und der sitzt am Eimer. Hier läuft alles andere: Wachs einschmelzen,
/// Kerzen ziehen, Mittelwände gießen.
///
/// Was gefragt wird, sagen die Regeln selbst: Verlangt keine Zeile eine
/// Größe, steht hier keine Größenauswahl. Siehe
/// [BookingService.needsSize].
///
/// Das Abfüllen fehlt in der Auswahl, und das ist keine Lücke: Es braucht
/// einen Eimer, aus dem der Honig kommt, und ohne den wäre die Buchung eine
/// halbe Wahrheit – Gläser im Regal, die aus nichts entstanden sind.
class RunActionScreen extends StatefulWidget {
  /// Welche Handlung beim Öffnen dasteht. Null heißt: fragen.
  final String? action;

  const RunActionScreen({super.key, this.action});

  @override
  State<RunActionScreen> createState() => _RunActionScreenState();
}

class _RunActionScreenState extends State<RunActionScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _red = Color(0xFFff6b7a);
  static const _green = Color(0xFF5ec07c);

  final _db = DatabaseService();
  final _bookings = BookingService();

  final _anzahl = TextEditingController(text: '1');

  String? _handlung;
  int? _groesse;
  String? _sorte;
  DateTime _datum = DateTime.now();

  /// Antworten auf Rückfragen: Zeilenkennung → Posten-Id.
  final Map<String, String> _gewaehlt = {};

  List<StockItemModel> _posten = [];
  List<BookingRuleModel> _regeln = [];
  bool _loading = true;
  bool _buchend = false;

  @override
  void initState() {
    super.initState();
    _handlung = widget.action;
    FeedbackService.logScreenLoad('Handlung ausführen');
    _load();
  }

  @override
  void dispose() {
    _anzahl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final posten = await _db.getAllStockItems();
    final regeln = await _db.getAllBookingRules();
    if (!mounted) return;
    setState(() {
      _posten = posten;
      _regeln = regeln;
      _loading = false;
      _vorbelegen();
    });
  }

  /// Die Handlungen, die hier laufen können: alles außer dem Abfüllen.
  List<String> get _handlungen {
    final alle = [
      for (final h in BookingActions.all)
        if (h != BookingActions.bottling) h,
    ];
    for (final z in _regeln) {
      if (z.action != BookingActions.bottling && !alle.contains(z.action)) {
        alle.add(z.action);
      }
    }
    return alle;
  }

  List<BookingRuleModel> get _zeilen => _handlung == null
      ? const []
      : _regeln.where((z) => z.action == _handlung).toList(growable: false);

  bool get _brauchtGroesse => BookingService.needsSize(_zeilen);
  bool get _brauchtSorte => BookingService.needsVariety(_zeilen);

  /// Größe und Sorte so vorbelegen, dass nichts leer bleibt, was gebraucht
  /// wird – und nichts dasteht, was nicht gebraucht wird.
  void _vorbelegen() {
    if (_brauchtGroesse) {
      final angeboten = _angeboteneGroessen;
      if (_groesse == null || !angeboten.contains(_groesse)) {
        _groesse = angeboten.contains(500) ? 500 : angeboten.first;
      }
    } else {
      _groesse = null;
    }
    if (_brauchtSorte) {
      final sorten = HoneyVarieties.all;
      if (_sorte == null || !sorten.contains(_sorte)) {
        _sorte = sorten.isEmpty ? null : sorten.first;
      }
    } else {
      _sorte = null;
    }
  }

  List<int> get _angeboteneGroessen => JarSizes.offered([
        for (final z in _zeilen) z.scopeSizeG,
        for (final p in _posten) p.jarSizeG,
      ]);

  int get _stueck => int.tryParse(_anzahl.text.trim()) ?? 0;

  List<PlannedBooking> get _liste => BookingService.plan(
        action: _handlung ?? '',
        units: _stueck,
        rules: _regeln,
        items: _posten,
        sizeG: _groesse,
        variety: _sorte,
        chosen: _gewaehlt,
      );

  Future<void> _regelnAendern() async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => BookingRulesScreen(action: _handlung),
    ));
    await _load();
  }

  Future<void> _postenAnlegen(BookingGap luecke) async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => StockItemScreen(
        initialCategory: luecke.category,
        initialVariety: luecke.variety,
        initialJarSizeG: luecke.jarSizeG,
      ),
    ));
    await _load();
  }

  Future<void> _buchen() async {
    final handlung = _handlung;
    if (handlung == null || _stueck <= 0 || _buchend) return;

    final liste = _liste;
    final buchbar = liste.where((b) => b.isBookable).length;
    if (buchbar == 0) {
      _snack('Keine Zeile lässt sich buchen – es fehlen die Posten',
          err: true);
      return;
    }

    setState(() => _buchend = true);
    try {
      final gebucht = await _bookings.run(
        action: handlung,
        units: _stueck,
        bookings: liste,
        date: _datum,
      );
      final offen = liste.length - gebucht;
      if (!mounted) return;
      Navigator.of(context).pop(true);
      _snack('✓ $gebucht Buchungen'
          '${offen > 0 ? ' · $offen ohne Posten übersprungen' : ''}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _buchend = false);
      _snack('Fehler: $e', err: true);
    }
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: err ? _red : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Handlung ausführen')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: _handlungen.isEmpty
                  ? [_keineHandlungen()]
                  : [
                      _handlungsWahl(),
                      if (_handlung != null) ...[
                        const SizedBox(height: 16),
                        _angaben(),
                        const SizedBox(height: 16),
                        _buchungen(),
                      ],
                    ],
            ),
      bottomNavigationBar: _handlung == null || _handlungen.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ElevatedButton(
                  onPressed: _stueck <= 0 || _buchend ? null : _buchen,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _peach,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(46)),
                  child: Text(_buchend ? 'Buche…' : 'Buchen'),
                ),
              ),
            ),
    );
  }

  Widget _keineHandlungen() => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Es ist noch keine eigene Handlung angelegt.',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 8),
          Text(
            'Eine Handlung ist eine Arbeit, bei der das Lager mitbucht – '
            'Wachs einschmelzen, Kerzen ziehen, Mittelwände gießen. Anlegen '
            'kannst du sie unter Einstellungen · Verzeichnisse · '
            '„Handlungen am Lager", und was dabei abgeht und entsteht, '
            'steht danach unter „Buchungsregeln".\n\n'
            'Das Abfüllen steht hier nicht: Es braucht einen Eimer und '
            'läuft darum am Honigeimer.',
            style: TextStyle(fontSize: 12, color: _muted, height: 1.5),
          ),
        ],
      );

  Widget _handlungsWahl() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Welche Handlung?',
              style: TextStyle(fontSize: 11, color: _muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in _handlungen)
                ChoiceChip(
                  label: Text(BookingActions.labelOf(h),
                      style: const TextStyle(fontSize: 11)),
                  selected: _handlung == h,
                  selectedColor: _peach.withAlpha(51),
                  onSelected: (_) => setState(() {
                    _handlung = h;
                    _gewaehlt.clear();
                    _vorbelegen();
                  }),
                ),
            ],
          ),
        ],
      );

  Widget _angaben() {
    final sorten = HoneyVarieties.all;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _anzahl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Wie viele Stück?',
            isDense: true,
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (_brauchtGroesse) ...[
          const SizedBox(height: 14),
          const Text('Welche Größe?',
              style: TextStyle(fontSize: 11, color: _muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in _angeboteneGroessen)
                ChoiceChip(
                  label: Text(JarSizes.labelOf(g),
                      style: const TextStyle(fontSize: 11)),
                  selected: _groesse == g,
                  selectedColor: _peach.withAlpha(51),
                  onSelected: (_) => setState(() => _groesse = g),
                ),
            ],
          ),
        ],
        if (_brauchtSorte) ...[
          const SizedBox(height: 14),
          const Text('Welche Sorte?',
              style: TextStyle(fontSize: 11, color: _muted)),
          const SizedBox(height: 6),
          if (sorten.isEmpty)
            const Text('Es ist keine Honigsorte eingestellt.',
                style: TextStyle(fontSize: 11, color: _red))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in sorten)
                  ChoiceChip(
                    label: Text(HoneyVarieties.labelOf(s),
                        style: const TextStyle(fontSize: 11)),
                    selected: _sorte == s,
                    selectedColor: _peach.withAlpha(51),
                    onSelected: (_) => setState(() => _sorte = s),
                  ),
              ],
            ),
        ],
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () async {
            final gewaehlt = await showDatePicker(
              context: context,
              initialDate: _datum,
              firstDate: DateTime(DateTime.now().year - 5),
              lastDate: DateTime.now().add(const Duration(days: 1)),
            );
            if (gewaehlt != null) setState(() => _datum = gewaehlt);
          },
          icon: const Icon(Icons.calendar_today_outlined,
              size: 15, color: _peach),
          label: Text(AppUtils.formatDate(_datum),
              style: const TextStyle(color: _peach, fontSize: 12)),
          style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _peach),
              minimumSize: const Size.fromHeight(40)),
        ),
      ],
    );
  }

  Widget _buchungen() {
    final liste = _liste;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Expanded füllt den Platz bis zum Knopf; ein Spacer ist damit
            // überflüssig. So läuft die Beschriftung bei großer Schrift nicht
            // in den Knopf „Regeln ändern" hinein.
            const Expanded(
              child: Text('Gebucht wird',
                  style: TextStyle(
                      fontSize: 11,
                      color: _muted,
                      fontWeight: FontWeight.w600)),
            ),
            TextButton(
              onPressed: _regelnAendern,
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              child: const Text('Regeln ändern',
                  style: TextStyle(fontSize: 11, color: _peach)),
            ),
          ],
        ),
        const SizedBox(height: 2),
        if (liste.isEmpty)
          const Text(
            'Für diese Handlung steht keine Regel – es würde nichts '
            'gebucht. Lege unter „Regeln ändern" fest, was dabei abgeht '
            'und entsteht.',
            style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
          )
        else
          for (final b in liste) _zeile(b),
      ],
    );
  }

  Widget _zeile(PlannedBooking b) {
    final farbe = !b.isBookable ? _red : (b.isInbound ? _green : _muted);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  '${b.isInbound ? '+' : '−'} '
                  '${AppUtils.formatNumber(b.quantity)}',
                  style: TextStyle(
                      fontSize: 12,
                      color: farbe,
                      fontWeight: FontWeight.w600),
                ),
              ),
              Expanded(
                child: Text(
                  b.label,
                  style: TextStyle(fontSize: 12, color: farbe),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                StockReasons.labelOf(b.reason),
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
            ],
          ),
          if (b.gap != null)
            Padding(
              padding: const EdgeInsets.only(left: 56, top: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      b.gap!.message,
                      style: const TextStyle(fontSize: 10, color: _red),
                    ),
                  ),
                  if (b.gap!.canCreate)
                    TextButton(
                      onPressed: () => _postenAnlegen(b.gap!),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 24),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      child: const Text('anlegen',
                          style: TextStyle(fontSize: 10, color: _peach)),
                    ),
                ],
              ),
            ),
          // Mehrere Posten passen: fragen statt raten – derselbe Umgang wie
          // im Abfüll-Dialog.
          if (b.isAmbiguous)
            Padding(
              padding: const EdgeInsets.only(left: 56, top: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final posten in b.candidates)
                    ActionChip(
                      label: Text(posten.displayName,
                          style: const TextStyle(fontSize: 10)),
                      onPressed: () =>
                          setState(() => _gewaehlt[b.key] = posten.id),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
