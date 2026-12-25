import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/supply_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'hive_edit_screen.dart';
import 'stock_item_screen.dart';

/// Futterbedarf und Einkaufsliste – zwei Fragen, die dieselbe Grundlage
/// haben: was die Völker brauchen und was dafür da ist.
class SupplyScreen extends StatefulWidget {
  const SupplyScreen({super.key});

  @override
  State<SupplyScreen> createState() => _SupplyScreenState();
}

class _SupplyScreenState extends State<SupplyScreen>
    with SingleTickerProviderStateMixin {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  final _supply = SupplyService();
  late final TabController _tabs;

  FeedLoad? _feed;
  SupplyLoad? _list;
  bool _loading = true;
  String? _error;

  /// Die geplante Völkerzahl. `null` heißt „noch nicht angefasst" – dann
  /// gilt die heutige, und das steht auch so da.
  int? _geplant;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Futter und Einkauf');
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load({int? jahr}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final futter = await _supply.loadFeedNeeds();
      final liste = await _supply.loadShoppingList(
        year: jahr ?? _list?.year,
        plannedHives: _geplant,
      );
      if (!mounted) return;
      setState(() {
        _feed = futter;
        _list = liste;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      // Ein stiller Fehlschlag sähe aus wie „nichts zu tun" – und das wäre
      // die falsche Auskunft.
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Futter und Einkauf'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Futterbedarf'),
            Tab(text: 'Einkaufsliste'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorState()
              : TabBarView(
                  controller: _tabs,
                  children: [_feedTab(), _listTab()],
                ),
    );
  }

  Widget _errorState() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: _red),
            const SizedBox(height: 12),
            const Text('Die Zahlen konnten nicht geladen werden.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: _muted)),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => _load(),
              child: const Text('Noch einmal'),
            ),
          ],
        ),
      );

  // ══ Futterbedarf ═══════════════════════════════════════════════

  Widget _feedTab() {
    final laden = _feed;
    if (laden == null) return const SizedBox.shrink();
    final plan = laden.plan;
    if (laden.hiveCount == 0) {
      return _hint(Icons.hive_outlined, 'Noch keine Völker',
          'Der Futterbedarf rechnet sich aus den Wiegungen der Völker. '
              'Sobald Völker angelegt und gewogen sind, steht hier eine Zahl.');
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _feedSummary(plan, laden.hiveCount),
        if (FeedYield.ratio == null) _feedYieldHint(),
        const SizedBox(height: 8),
        for (final eintrag in plan.byLocation.entries)
          _locationBlock(eintrag.key, eintrag.value),
        if (plan.unknown.isNotEmpty) _unknownBlock(plan.unknown),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _feedSummary(FeedPlan plan, int voelker) {
    final fehlt = plan.totalMissingKg;
    final futter = plan.totalFeedKg;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: _metric('Völker', '$voelker', _muted)),
                Expanded(
                    child: _metric('brauchen Futter',
                        '${plan.needing.length}',
                        plan.needing.isEmpty ? _green : _peach)),
                Expanded(
                    child: _metric('am Ziel', '${plan.doneCount}', _green)),
              ],
            ),
            if (fehlt > 0) ...[
              const Divider(height: 20),
              Text('Es fehlen ${AppUtils.formatNumber(fehlt)} kg Gewicht',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              if (futter != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                      'Dafür etwa ${AppUtils.formatNumber(futter)} kg Futter',
                      style: const TextStyle(fontSize: 14, color: _peach)),
                ),
            ],
            // Zwei verschiedene Lagen, zwei verschiedene Sätze. Früher
            // hingen beide an derselben Bedingung: Dann war der Satz
            // „Noch keine Zahl“ nie zu erreichen – ist nämlich bei jedem
            // Volk eine Zahl da und fehlt nichts, sind auch alle am Ziel –
            // und bei lauter ungewogenen Völkern stand gar nichts da.
            if (fehlt == 0 && plan.unknown.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Alle Völker sind am Ziel.',
                    style: const TextStyle(fontSize: 14, color: _green)),
              )
            else if (fehlt == 0 && plan.doneCount == 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Noch keine Zahl – es ist nichts gewogen.',
                    style: const TextStyle(fontSize: 14, color: _green)),
              ),
          ],
        ),
      ),
    );
  }

  /// Warum neben den Kilo Gewicht keine Kilo Futter stehen.
  ///
  /// Der Hinweis sagt, **wo** die Zahl eingetragen wird – ein „keine Angabe"
  /// ohne Weg wäre eine Sackgasse.
  Widget _feedYieldHint() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Card(
          color: const Color(0xFF2a2a35),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: const [
                Icon(Icons.info_outline, size: 18, color: _muted),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Wieviel Futter das ist, steht erst da, wenn in den '
                    'Einstellungen unter „Futterausbeute“ eingetragen ist, '
                    'wieviel Gewicht ein Kilo deines Futters bringt.',
                    style: TextStyle(fontSize: 13, color: _muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _locationBlock(String stand, FeedPlan plan) {
    final brauchen = plan.needing;
    if (brauchen.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, left: 4, bottom: 4),
          child: Text(
            stand.isEmpty ? 'Ohne Stand' : stand,
            style: const TextStyle(
                fontSize: 13, color: _muted, fontWeight: FontWeight.w700),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            'Zusammen ${AppUtils.formatNumber(plan.totalMissingKg)} kg',
            style: const TextStyle(fontSize: 13, color: _peach),
          ),
        ),
        for (final bedarf in brauchen) _feedRow(bedarf),
      ],
    );
  }

  Widget _feedRow(FeedNeed bedarf) {
    final gefuettert = bedarf.fedSinceLabel;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => _openHive(bedarf.hive),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bedarf.hive.displayLabel,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(bedarf.line,
                        style:
                            const TextStyle(fontSize: 13, color: _muted)),
                    if (gefuettert.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(gefuettert,
                            style: const TextStyle(
                                fontSize: 12, color: _green)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('${AppUtils.formatNumber(bedarf.missingKg!)} kg',
                  style: const TextStyle(
                      fontSize: 17,
                      color: _peach,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _unknownBlock(List<FeedNeed> offen) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16, left: 4, bottom: 4),
            child: Text('Ohne Zahl (${offen.length})',
                style: const TextStyle(
                    fontSize: 13, color: _muted, fontWeight: FontWeight.w700)),
          ),
          for (final bedarf in offen)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: () => _openHive(bedarf.hive),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bedarf.hive.displayLabel,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(bedarf.reasonMissing,
                          style:
                              const TextStyle(fontSize: 13, color: _muted)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );

  Future<void> _openHive(HiveModel volk) async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => HiveEditScreen(hiveId: volk.id),
    ));
    // Dort kann gewogen oder gefüttert worden sein.
    if (mounted) await _load();
  }

  // ══ Einkaufsliste ══════════════════════════════════════════════

  Widget _listTab() {
    final laden = _list;
    if (laden == null) return const SizedBox.shrink();
    if (laden.years.isEmpty) {
      return _hint(Icons.shopping_basket_outlined, 'Noch kein Verbrauch',
          'Die Liste rechnet aus dem, was in einem Jahr verbraucht wurde. '
              'Sobald Futter, Behandlungsmittel oder Material am Volk '
              'abgebucht sind, steht hier etwas.');
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _listHeader(laden),
        const SizedBox(height: 8),
        for (final zeile in laden.lines) _supplyRow(zeile),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _listHeader(SupplyLoad laden) {
    final kaufen = laden.lines.where((z) => z.hasNeed).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              SupplyForecast.basisLine(
                year: laden.year!,
                hiveCount: laden.hiveCount,
                plannedHives: laden.plannedHives,
              ),
              style: const TextStyle(
                  fontSize: 13, color: _muted, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _yearPicker(laden)),
                const SizedBox(width: 10),
                Expanded(child: _plannedPicker(laden)),
              ],
            ),
            const Divider(height: 22),
            Text(
                kaufen == 0
                    ? 'Es reicht alles.'
                    // „Posten“ heißt im Plural genauso – eine Fallunter-
                    // scheidung wäre zweimal dasselbe Wort.
                    : '$kaufen Posten nachkaufen',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: kaufen == 0 ? _green : _peach)),
            if (kaufen > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(SupplyForecast.costLine(laden.lines),
                    style: const TextStyle(fontSize: 13, color: _muted)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _yearPicker(SupplyLoad laden) => DropdownButtonFormField<int>(
        initialValue: laden.year,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Verbrauch aus',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        items: [
          for (final jahr in laden.years)
            DropdownMenuItem(value: jahr, child: Text('$jahr')),
        ],
        onChanged: (jahr) {
          if (jahr == null) return;
          _load(jahr: jahr);
        },
      );

  Widget _plannedPicker(SupplyLoad laden) => TextFormField(
        initialValue: '${laden.plannedHives}',
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Völker geplant',
          isDense: true,
          border: OutlineInputBorder(),
        ),
        onFieldSubmitted: (text) {
          final zahl = int.tryParse(text.trim());
          // Null Völker sind kein Plan, sondern ein Tippfehler – und eine
          // Liste für null Völker wäre überall 0.
          if (zahl == null || zahl < 1) return;
          setState(() => _geplant = zahl);
          _load();
        },
      );

  Widget _supplyRow(SupplyLine zeile) {
    final kaufen = zeile.toBuy;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push<bool>(MaterialPageRoute(
            builder: (_) => StockItemScreen(itemId: zeile.item.id),
          ));
          if (mounted) await _load();
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(zeile.item.displayName,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(zeile.basis.label,
                        style:
                            const TextStyle(fontSize: 12, color: _muted)),
                    const SizedBox(height: 2),
                    Text(zeile.line,
                        style: TextStyle(
                            fontSize: 13,
                            color: zeile.hasNeed ? _peach : _green)),
                  ],
                ),
              ),
              if (zeile.hasNeed) ...[
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(AppUtils.formatQuantity(kaufen!, zeile.unit),
                        style: const TextStyle(
                            fontSize: 16,
                            color: _peach,
                            fontWeight: FontWeight.w700)),
                    if (zeile.cost != null)
                      Text(AppUtils.formatCurrency(zeile.cost!),
                          style: const TextStyle(
                              fontSize: 12, color: _muted)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ══ Gemeinsames ════════════════════════════════════════════════

  Widget _metric(String label, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10, color: _muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 16, color: color, fontWeight: FontWeight.w700)),
        ],
      );

  Widget _hint(IconData icon, String titel, String text) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: _muted.withValues(alpha: 0.5)),
            const SizedBox(height: 14),
            Text(titel,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: _muted)),
          ],
        ),
      );
}
