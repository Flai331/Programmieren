import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/dunning_service.dart';
import '../utils/app_utils.dart';

/// Was der Imker im Mahn-Dialog entschieden hat.
class DunningChoice {
  final DunningStage stage;

  /// Der Text, wie er dasteht – mit allem, was der Imker noch geändert hat.
  final String text;

  /// Soll die Rechnung mit hinausgehen? Falsch heißt: von Hand erledigt.
  final bool send;

  final String note;

  const DunningChoice({
    required this.stage,
    required this.text,
    required this.send,
    this.note = '',
  });
}

/// Der Dialog zum Mahnen: Stufe, Text, Weg.
///
/// Der Text steht **vor** dem Verschicken da und lässt sich ändern. Eine
/// Mahnung ist ein Brief an einen Kunden, den der Imker kennt – „ich habe
/// dir letzte Woche noch am Stand gesagt" gehört hinein, und das weiß keine
/// Vorlage.
Future<DunningChoice?> showDunningPrompt(
  BuildContext context, {
  required DunningCase fall,
  required DunningStage stage,
  required String customer,
  String? email,
}) =>
    showDialog<DunningChoice>(
      context: context,
      builder: (_) => _DunningPrompt(
        fall: fall,
        stage: stage,
        customer: customer,
        email: email,
      ),
    );

/// Was an dieser Rechnung schon hinausgegangen ist – mit Datum, Weg und
/// Notiz.
///
/// Der eigene Weg dorthin ist nötig, weil die Notiz („am Telefon zugesagt
/// für Freitag") sonst nirgends wieder zu lesen wäre: Nach der 2. Mahnung
/// öffnet sich der Mahn-Dialog nicht mehr.
///
/// Gibt die Stufe zurück, die der Imker **zurücknehmen** will – oder null.
/// Zurücknehmen muss möglich sein: Ein Fehlgriff würde sonst für immer
/// stehen, und die Rechnung käme nie wieder zu der Stufe, die eigentlich
/// ansteht.
Future<PaymentReminderModel?> showDunningHistory(
  BuildContext context, {
  required DunningCase fall,
}) =>
    showDialog<PaymentReminderModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rechnung ${fall.invoice.invoiceNumber}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fällig war sie am '
                '${AppUtils.formatDate(fall.invoice.dueDate)} – '
                '${fall.overdueLabel}.',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              if (fall.sent.isEmpty)
                const Text('Noch nichts verschickt.',
                    style: TextStyle(
                        fontSize: 12, color: Color(0xFF8a8a94)))
              else
                for (final stufe in fall.sent)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${stufe.stage.label} · '
                                '${AppUtils.formatDate(stufe.sentAt)} · '
                                '${stufe.route.label}',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600),
                              ),
                              if (stufe.note.isNotEmpty)
                                Text(stufe.note,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF8a8a94))),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Zurücknehmen',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.undo, size: 18),
                          onPressed: () => Navigator.pop(ctx, stufe),
                        ),
                      ],
                    ),
                  ),
              const Divider(),
              Text(
                fall.nextStage == null
                    ? 'Nach der 2. Mahnung ist in der App Schluss – was '
                        'danach kommt, ist ein Mahnverfahren.'
                    : '${fall.nextStage!.label} steht ab '
                        '${AppUtils.formatDate(fall.nextDueAt!)} an.',
                style: const TextStyle(
                    fontSize: 12, color: Color(0xFF8a8a94)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Schließen'),
          ),
        ],
      ),
    );

class _DunningPrompt extends StatefulWidget {
  final DunningCase fall;
  final DunningStage stage;
  final String customer;
  final String? email;

  const _DunningPrompt({
    required this.fall,
    required this.stage,
    required this.customer,
    this.email,
  });

  @override
  State<_DunningPrompt> createState() => _DunningPromptState();
}

class _DunningPromptState extends State<_DunningPrompt> {
  late final TextEditingController _text;
  late final TextEditingController _notiz;
  bool _senden = true;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(
      text: DunningService.textFor(widget.fall, widget.stage,
          customer: widget.customer),
    );
    _notiz = TextEditingController();
  }

  @override
  void dispose() {
    _text.dispose();
    _notiz.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adresse = (widget.email ?? '').trim();
    return AlertDialog(
      title: Text(widget.stage.label),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rechnung ${widget.fall.invoice.invoiceNumber} an '
              '${widget.customer} – ${widget.fall.overdueLabel}.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              maxLines: 12,
              minLines: 6,
              keyboardType: TextInputType.multiline,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Text',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              // Ohne das bliebe der Knopf grau, nachdem der Imker den Text
              // wieder hineingeschrieben hat.
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            // Zwei Wege und nicht drei: Entweder die Mahnung geht hinaus,
            // oder der Imker hat sie selbst erledigt. Ein dritter Knopf
            // „nur merken" wäre dasselbe wie der zweite, nur mit einem
            // anderen Wort.
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: true,
                  label: Text('Verschicken'),
                  icon: Icon(Icons.mail_outline, size: 18),
                ),
                ButtonSegment(
                  value: false,
                  label: Text('Von Hand'),
                  icon: Icon(Icons.phone_outlined, size: 18),
                ),
              ],
              selected: {_senden},
              onSelectionChanged: (s) => setState(() => _senden = s.first),
            ),
            const SizedBox(height: 8),
            Text(
              _senden
                  ? (adresse.isEmpty
                      ? 'Beim Kunden steht keine E-Mail-Adresse – es geht '
                          'über das Teilen-Blatt, die Rechnung liegt im '
                          'Anhang.'
                      : 'Als Mail an $adresse, die Rechnung im Anhang.')
                  : 'Angerufen, am Stand angesprochen – die Stufe wird nur '
                      'vermerkt, es geht nichts hinaus.',
              style: const TextStyle(fontSize: 11, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notiz,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Notiz (kommt nicht mit hinaus)',
                hintText: 'am Telefon zugesagt für Freitag',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _text.text.trim().isEmpty
              ? null
              : () => Navigator.pop(
                    context,
                    DunningChoice(
                      stage: widget.stage,
                      text: _text.text.trim(),
                      send: _senden,
                      note: _notiz.text.trim(),
                    ),
                  ),
          child: Text(_senden ? 'Verschicken' : 'Vermerken'),
        ),
      ],
    );
  }
}
