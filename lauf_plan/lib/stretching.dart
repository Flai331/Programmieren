import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'animations.dart';
import 'main.dart';
import 'plan_data.dart';

// Tägliches Dehnen: ein geführter Timer durch alle Übungen, ohne Tippen
// dazwischen. Erledigte Tage stehen als Datumsliste in 'stretch_days'.

class StretchLog {
  static const _key = 'stretch_days';
  final SharedPreferences p;
  StretchLog(this.p);

  Set<String> get days => {...?p.getStringList(_key)};
  bool done(DateTime d) => days.contains(isoDate(d));

  Future<void> set(DateTime d, bool v) {
    final all = days;
    v ? all.add(isoDate(d)) : all.remove(isoDate(d));
    return p.setStringList(_key, all.toList()..sort());
  }

  /// Wie oft in den letzten [n] Tagen bis einschließlich [today]?
  int countLast(int n, DateTime today) =>
      [for (var i = 0; i < n; i++) today.subtract(Duration(days: i))].where(done).length;
}

class StretchCard extends StatelessWidget {
  final StretchLog log;
  final VoidCallback onChanged;
  const StretchCard({super.key, required this.log, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final today = todayDate();
    final done = log.done(today);
    return Card(
      elevation: 0,
      color: cs.tertiaryContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 4, right: 12),
        leading: Checkbox(
          value: done,
          onChanged: (v) async {
            await log.set(today, v ?? false);
            onChanged();
          },
        ),
        title: Text('Heute 10 Min. dehnen', style: TextStyle(color: cs.onTertiaryContainer)),
        subtitle: Text('${log.countLast(7, today)} von 7 Tagen geschafft',
            style: TextStyle(color: cs.onTertiaryContainer)),
        trailing: FilledButton.tonalIcon(
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start'),
          onPressed: () async {
            final ok = await Navigator.push<bool>(
                context, MaterialPageRoute(builder: (_) => const StretchScreen()));
            // Datum erst beim Speichern bestimmen (Start kurz vor Mitternacht).
            if (ok == true) await log.set(todayDate(), true);
            onChanged();
          },
        ),
      ),
    );
  }
}

class StretchStep {
  final Exercise exercise;
  final int round; // ab 1
  final int prepare; // Sekunden zum Einrichten davor
  const StretchStep(this.exercise, this.round, this.prepare);
}

List<StretchStep> stretchSteps(List<Exercise> list) => [
      for (final e in list)
        for (var r = 1; r <= e.timer!.rounds; r++)
          StretchStep(e, r, r == 1 ? 10 : e.timer!.rest),
    ];

class StretchScreen extends StatefulWidget {
  const StretchScreen({super.key});
  @override
  State<StretchScreen> createState() => _StretchScreenState();
}

class _StretchScreenState extends State<StretchScreen> {
  final steps = stretchSteps(dailyStretches);
  int index = 0;
  bool preparing = true;
  bool running = true;
  late int remaining = steps.first.prepare;
  Timer? ticker;

  bool get finished => index >= steps.length;

  @override
  void initState() {
    super.initState();
    keepScreenOn(true);
    ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    ticker?.cancel();
    keepScreenOn(false);
    super.dispose();
  }

  void _signal() {
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
  }

  void _tick() {
    if (!mounted || !running || finished) return;
    setState(() {
      remaining--;
      if (remaining > 0) return;
      _signal();
      if (preparing) {
        preparing = false;
        remaining = steps[index].exercise.timer!.work;
      } else {
        _goTo(index + 1);
      }
    });
  }

  void _goTo(int i) {
    index = i.clamp(0, steps.length);
    preparing = true;
    if (!finished) remaining = steps[index].prepare;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    if (finished) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dehnen')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.check_circle, size: 96, color: cs.primary),
              const SizedBox(height: 16),
              Text('Fertig gedehnt!', style: tt.headlineSmall),
              const SizedBox(height: 24),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Für heute abhaken')),
            ]),
          ),
        ),
      );
    }
    final step = steps[index];
    final e = step.exercise;
    final anim = animFor(e);
    final bg = preparing ? cs.tertiaryContainer : cs.primaryContainer;
    final fg = preparing ? cs.onTertiaryContainer : cs.onPrimaryContainer;
    final side = sideName(step.round);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
          backgroundColor: bg,
          foregroundColor: fg,
          title: Text('Dehnen ${index + 1}/${steps.length}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(children: [
            LinearProgressIndicator(value: index / steps.length, minHeight: 6),
            const SizedBox(height: 16),
            Text(e.name,
                textAlign: TextAlign.center, style: tt.headlineSmall?.copyWith(color: fg)),
            if (anim != null) Expanded(child: ExerciseAnimation(anim: anim)) else const Spacer(),
            Text(e.detail, textAlign: TextAlign.center, style: tt.bodyLarge?.copyWith(color: fg)),
            const SizedBox(height: 12),
            Text(preparing ? 'Gleich: $side' : side,
                style: tt.headlineSmall?.copyWith(color: fg)),
            FittedBox(
              child: Text(fmt(remaining),
                  style: tt.displayLarge?.copyWith(
                      color: fg, fontSize: 88, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 12),
            Row(children: [
              IconButton.outlined(
                  tooltip: 'Zurück',
                  icon: const Icon(Icons.skip_previous),
                  onPressed: () => setState(() => _goTo(index - 1))),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                    onPressed: () => setState(() => running = !running),
                    child: Text(running ? 'Pause' : 'Weiter')),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                  tooltip: 'Überspringen',
                  icon: const Icon(Icons.skip_next),
                  onPressed: () => setState(() => _goTo(index + 1))),
            ]),
          ]),
        ),
      ),
    );
  }
}
