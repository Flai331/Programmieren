import 'package:flutter/material.dart';

import '../modelle.dart';
import '../stand.dart';

class SchichtenSeite extends StatefulWidget {
  const SchichtenSeite({super.key, required this.stand});

  final AppStand stand;

  @override
  State<SchichtenSeite> createState() => _SchichtenSeiteState();
}

class _SchichtenSeiteState extends State<SchichtenSeite> {
  String _pinsel = 'F';
  late DateTime _monat;

  @override
  void initState() {
    super.initState();
    final h = DateTime.now();
    _monat = DateTime(h.year, h.month);
  }

  void _blaettern(int d) => setState(() => _monat = DateTime(_monat.year, _monat.month + d));

  Future<void> _rhythmus() async {
    final ergebnis = await showDialog<(List<String>, DateTime, int)>(
      context: context,
      builder: (_) => const _RhythmusDialog(),
    );
    if (ergebnis == null) return;
    widget.stand.setzeMuster(ergebnis.$2, ergebnis.$1, ergebnis.$3);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rhythmus für ${ergebnis.$3} Tage eingetragen.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.stand;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Schichten'),
        actions: [IconButton(tooltip: 'Rhythmus eintragen', icon: const Icon(Icons.repeat), onPressed: _rhythmus)],
      ),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final ersterWochentag = DateTime(_monat.year, _monat.month, 1).weekday - 1;
          final tage = DateTime(_monat.year, _monat.month + 1, 0).day;
          final heute = DateTime.now();
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text('Schicht wählen und auf die Tage tippen. Unter jedem Tag steht, wann die Zeitung kommt.',
                  style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final c in schichtCodes)
                  ChoiceChip(
                    selected: _pinsel == c,
                    showCheckmark: false,
                    avatar: c == 'frei'
                        ? const Icon(Icons.circle_outlined, size: 16)
                        : CircleAvatar(backgroundColor: schichtFarben[c], radius: 7),
                    label: Text(schichtNamen[c]!),
                    onSelected: (_) => setState(() => _pinsel = c),
                  ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                IconButton(onPressed: () => _blaettern(-1), icon: const Icon(Icons.chevron_left)),
                Expanded(
                  child: Text('${monate[_monat.month - 1]} ${_monat.year}',
                      textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                ),
                IconButton(onPressed: () => _blaettern(1), icon: const Icon(Icons.chevron_right)),
              ]),
              Row(children: [
                for (final w in ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'])
                  Expanded(child: Text(w, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)),
              ]),
              const SizedBox(height: 4),
              GridView.count(
                crossAxisCount: 7,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: .62,
                children: [
                  for (var i = 0; i < ersterWochentag; i++) const SizedBox(),
                  for (var d = 1; d <= tage; d++)
                    _Tag(
                      datum: DateTime(_monat.year, _monat.month, d),
                      plan: s.planFuer(DateTime(_monat.year, _monat.month, d)),
                      istHeute: heute.year == _monat.year && heute.month == _monat.month && heute.day == d,
                      onTap: () {
                        final tag = DateTime(_monat.year, _monat.month, d);
                        s.setzeSchicht(tag, s.schichtAm(tag) == _pinsel ? 'frei' : _pinsel);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Druckzeiten und Umfang je Schicht stellst du unter Einstellungen → Zeiten & Umfang ein.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          );
        },
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.datum, required this.plan, required this.istHeute, required this.onTap});

  final DateTime datum;
  final Tagesplan plan;
  final bool istHeute;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final code = plan.heute;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: BoxDecoration(
          color: t.colorScheme.surfaceContainerLow,
          border: Border.all(color: istHeute ? t.colorScheme.error : t.colorScheme.outlineVariant, width: istHeute ? 2 : 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${datum.day}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: code == 'frei' ? null : schichtFarben[code],
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(code == 'frei' ? '–' : code,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, color: code == 'frei' ? t.colorScheme.outline : Colors.white)),
          ),
          FittedBox(
            child: Text('${plan.regel.uhrzeit}\n${plan.regel.seiten} S.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: t.colorScheme.outline, height: 1.1)),
          ),
        ]),
      ),
    );
  }
}

class _RhythmusDialog extends StatefulWidget {
  const _RhythmusDialog();

  @override
  State<_RhythmusDialog> createState() => _RhythmusDialogState();
}

class _RhythmusDialogState extends State<_RhythmusDialog> {
  final List<String> _muster = ['F', 'F', 'S', 'S', 'N', 'N', 'frei', 'frei'];
  DateTime _start = DateTime.now();
  int _tage = 56;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rhythmus eintragen'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Dein Schichtmuster wird ab dem Startdatum immer wiederholt. Antippen ändert eine Stelle.'),
          const SizedBox(height: 12),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (var i = 0; i < _muster.length; i++)
              InputChip(
                label: Text(_muster[i] == 'frei' ? '–' : _muster[i]),
                backgroundColor: _muster[i] == 'frei' ? null : schichtFarben[_muster[i]]!.withValues(alpha: .35),
                onPressed: () => setState(() =>
                    _muster[i] = schichtCodes[(schichtCodes.indexOf(_muster[i]) + 1) % schichtCodes.length]),
                onDeleted: _muster.length > 1 ? () => setState(() => _muster.removeAt(i)) : null,
              ),
            ActionChip(label: const Text('+'), onPressed: () => setState(() => _muster.add('frei'))),
          ]),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ab'),
            trailing: Text('${_start.day}.${_start.month}.${_start.year}'),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _start,
                firstDate: DateTime.now().subtract(const Duration(days: 60)),
                lastDate: DateTime.now().add(const Duration(days: 400)),
              );
              if (d != null) setState(() => _start = d);
            },
          ),
          Text('Für $_tage Tage'),
          Slider(value: _tage.toDouble(), min: 7, max: 364, divisions: 51, label: '$_tage',
              onChanged: (v) => setState(() => _tage = v.round())),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(onPressed: () => Navigator.pop(context, (_muster, _start, _tage)), child: const Text('Eintragen')),
      ],
    );
  }
}
