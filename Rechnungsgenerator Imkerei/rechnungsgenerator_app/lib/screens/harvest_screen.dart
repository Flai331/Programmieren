import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart'
    show SharePlus, ShareParams, XFile;

import '../models/company_model.dart';
import '../models/hive_action_model.dart';
import '../models/hive_model.dart';
import '../services/database_service.dart';
import '../services/harvest_year_service.dart';
import '../services/pdf_harvest_service.dart';
import '../utils/app_utils.dart';
import 'hive_edit_screen.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _gold = Color(0xFFf6d365);
const _ok = Color(0xFF4ade80);
const _warn = Color(0xFFff6b6b);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Die Erntebilanz: was die Völker gebracht haben, je Volk und je Stand.
///
/// **Hier wird nichts eingegeben.** Jede Zahl steht schon als Maßnahme
/// „Honigernte" am Volk; gerechnet wird in [HarvestYearService].
class HarvestScreen extends StatefulWidget {
  const HarvestScreen({super.key});

  @override
  State<HarvestScreen> createState() => _HarvestScreenState();
}

class _HarvestScreenState extends State<HarvestScreen> {
  final DatabaseService _db = DatabaseService();

  List<HiveModel> _voelker = const [];
  List<HiveActionModel> _massnahmen = const [];
  List<int> _jahre = const [];
  CompanyModel? _firma;
  bool _laedt = true;
  bool _druckt = false;

  late int _jahr = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final voelker = await _db.getAllHives();
    final massnahmen = await _db.getAllHiveActions();
    final firmen = await _db.getAllCompanies();
    if (!mounted) return;
    setState(() {
      _voelker = voelker;
      _massnahmen = massnahmen;
      _firma = firmen.isEmpty ? null : firmen.first;
      _jahre = HarvestYearService.years(massnahmen);
      // Ein Jahr ohne Ernte wäre eine leere Seite ohne Erklärung: dann das
      // jüngste, in dem geerntet wurde.
      if (_jahre.isNotEmpty && !_jahre.contains(_jahr)) _jahr = _jahre.first;
      _laedt = false;
    });
  }

  HarvestYear get _bilanz => HarvestYearService.of(
        hives: _voelker,
        actions: _massnahmen,
        year: _jahr,
      );

  Future<void> _drucken() async {
    if (_druckt) return;
    setState(() => _druckt = true);
    try {
      final doc = await PdfHarvestService().build(
        year: _bilanz,
        company: _firma,
      );
      final bytes = await doc.save();
      final tmp = await getTemporaryDirectory();
      final datei = File('${tmp.path}/Erntebilanz-$_jahr.pdf');
      await datei.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(datei.path, mimeType: 'application/pdf')],
        subject: 'Erntebilanz $_jahr',
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF-Fehler: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _druckt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_laedt) {
      return Scaffold(
        appBar: AppBar(title: const Text('Erntebilanz')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final j = _bilanz;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Erntebilanz'),
        actions: [
          IconButton(
            tooltip: 'Als PDF',
            onPressed: _druckt || j.isEmpty ? null : _drucken,
            icon: _druckt
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _laden,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_jahre.length > 1) ...[
              const Text('Jahr', style: TextStyle(fontSize: 12, color: _muted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final jahr in _jahre)
                    ChoiceChip(
                      label:
                          Text('$jahr', style: const TextStyle(fontSize: 12)),
                      selected: jahr == _jahr,
                      onSelected: (_) => setState(() => _jahr = jahr),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (j.isEmpty) ...[
              Text(
                _jahre.isEmpty
                    ? 'Noch keine Ernte eingetragen. Am Volk eine Maßnahme '
                        '„Honigernte" mit der Menge in kg erfassen – sie steht '
                        'danach hier.'
                    : 'In $_jahr ist an keinem Volk geerntet.',
                style:
                    const TextStyle(fontSize: 13, color: _muted, height: 1.45),
              ),
              ..._beiseite(j),
            ] else ...[
              _summe(j),
              const SizedBox(height: 16),
              _staende(j),
              const SizedBox(height: 16),
              _voelkerListe(j),
            ],
            const SizedBox(height: 16),
            const Text(
              'Der Stand einer Ernte ist der, an dem das Volk am Erntetag '
              'stand – aus dem Wanderbuch abgelesen, nicht der Platz von '
              'heute. Ein Volk, dessen nächster Umzug noch keine Herkunft '
              'hat, bringt seine Kilo in die Jahressumme, aber zu keinem '
              'Stand.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }

  /// Die Kopfzahlen des Jahres.
  Widget _summe(HarvestYear j) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AppUtils.formatNumber(j.kg)} kg',
              style: const TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w700, color: _gold),
            ),
            const SizedBox(height: 2),
            Text(
              'aus ${j.harvestedCount} '
              '${j.harvestedCount == 1 ? 'Volk' : 'Völkern'} · '
              '${j.times}-mal geschleudert',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 10),
            _zeile('im Schnitt je Volk',
                '${AppUtils.formatNumber(j.averageKg!)} kg'),
            _zeile(
              'von … bis',
              '${AppUtils.formatNumber(j.weakestKg!)} – '
                  '${AppUtils.formatNumber(j.bestKg!)} kg',
            ),
            if (j.previousKg != null)
              _zeile(
                'Vorjahr ${AppUtils.formatNumber(j.previousKg!)} kg',
                _unterschiedSatz(j.difference!),
                farbe: j.difference! == 0
                    ? _muted
                    : (j.difference! > 0 ? _ok : _warn),
              ),
            if (j.notHarvestedCount > 0)
              _hinweis(
                j.notHarvestedCount == 1
                    ? '1 Volk brachte in diesem Jahr nichts.'
                    : '${j.notHarvestedCount} Völker brachten in diesem Jahr '
                        'nichts.',
                _muted,
              ),
            ..._beiseite(j),
          ],
        ),
      );

  /// Was nirgends mitzählt, steht trotzdem da.
  ///
  /// Sonst sähe die Summe neben der Zahl der Ernten nach einem Rechenfehler
  /// aus – und im leeren Jahr stünde „keine Ernte", obwohl eine in Eimern
  /// erfasst ist. Darum steht dieser Block in **beiden** Fällen.
  List<Widget> _beiseite(HarvestYear j) => [
        if (j.unknownApiaryKg > 0)
          _hinweis(
            '${AppUtils.formatNumber(j.unknownApiaryKg)} kg lassen sich '
            'keinem Stand zuordnen.',
            _gold,
          ),
        if (j.otherUnitCount > 0)
          _hinweis(
            j.otherUnitCount == 1
                ? '1 Ernte steht in einer anderen Einheit als Kilo und '
                    'zählt nirgends mit.'
                : '${j.otherUnitCount} Ernten stehen in einer anderen '
                    'Einheit als Kilo und zählen nirgends mit.',
            _gold,
          ),
        if (j.withoutAmountCount > 0)
          _hinweis(
            j.withoutAmountCount == 1
                ? '1 Ernte hat keine Menge und zählt nirgends mit.'
                : '${j.withoutAmountCount} Ernten haben keine Menge und '
                    'zählen nirgends mit.',
            _gold,
          ),
      ];

  Widget _zeile(String links, String rechts, {Color farbe = _muted}) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(links, style: const TextStyle(fontSize: 12)),
            ),
            const SizedBox(width: 8),
            Text(rechts, style: TextStyle(fontSize: 12, color: farbe)),
          ],
        ),
      );

  Widget _hinweis(String text, Color farbe) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text,
            style: TextStyle(fontSize: 11, color: farbe, height: 1.35)),
      );

  Widget _staende(HarvestYear j) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Je Stand',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (j.apiaries.isEmpty)
            const Text('Zu keiner Ernte steht ein Stand.',
                style: TextStyle(fontSize: 12, color: _muted))
          else
            for (final s in j.apiaries)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.hive_outlined,
                            size: 15, color: _peach),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(s.label,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis),
                        ),
                        Text('${AppUtils.formatNumber(s.kg)} kg',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _gold)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.hiveCount} '
                      '${s.hiveCount == 1 ? 'Volk' : 'Völker'} · '
                      '${s.times}-mal geschleudert'
                      '${_vergleich(s.previousKg, s.difference)}',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              ),
        ],
      );

  Widget _voelkerListe(HarvestYear j) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Je Volk',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final z in j.rows)
            InkWell(
              onTap: () => _volkOeffnen(z.hive),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(z.hive.displayLabel,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis),
                        ),
                        Text(
                          z.harvested
                              ? '${AppUtils.formatNumber(z.kg)} kg'
                              : 'nicht geerntet',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                z.harvested ? FontWeight.w600 : FontWeight.w400,
                            color: z.harvested ? _gold : _muted,
                          ),
                        ),
                      ],
                    ),
                    if (z.harvested || z.previousKg != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (z.harvested) '${z.times}-mal',
                          if (z.harvested)
                            AppUtils.formatDate(z.harvests.first.date),
                        ].join(' · ') +
                            _vergleich(z.previousKg, z.difference),
                        style: const TextStyle(fontSize: 11, color: _muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );

  /// „ · Vorjahr 42 kg, 3 kg mehr" – leer, wenn es kein Vorjahr gibt.
  String _vergleich(double? vorjahr, double? unterschied) {
    if (vorjahr == null || unterschied == null) return '';
    return ' · Vorjahr ${AppUtils.formatNumber(vorjahr)} kg, '
        '${_unterschiedSatz(unterschied)}';
  }

  /// Gleich viel ist eine Auskunft und kein fehlender Unterschied.
  String _unterschiedSatz(double wert) {
    if (wert == 0) return 'gleich viel';
    return '${AppUtils.formatNumber(wert.abs())} kg '
        '${wert > 0 ? 'mehr' : 'weniger'}';
  }

  Future<void> _volkOeffnen(HiveModel volk) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HiveEditScreen(hiveId: volk.id)),
    );
    if (!mounted) return;
    setState(() => _laedt = true);
    await _laden();
  }
}
