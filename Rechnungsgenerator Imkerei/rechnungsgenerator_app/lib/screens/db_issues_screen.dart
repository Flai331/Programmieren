import 'package:flutter/material.dart';

import '../utils/db_read_issues.dart';
import '../utils/feedback_service.dart';

/// Was beim Lesen schiefgegangen ist.
///
/// Dahin führt der Streifen auf dem Start-Bildschirm. Hier steht, welche
/// Liste betroffen war und welche Zeile — damit aus „es ist nichts da" ein
/// Satz wird, mit dem man etwas anfangen kann.
class DbIssuesScreen extends StatefulWidget {
  const DbIssuesScreen({super.key});

  @override
  State<DbIssuesScreen> createState() => _DbIssuesScreenState();
}

class _DbIssuesScreenState extends State<DbIssuesScreen> {
  static const Color _grau = Color(0xFF8a8a94);
  static const Color _rot = Color(0xFFff6b7a);

  /// Abhaken. Nicht „gelöst", sondern „gesehen": Die Zeile in der Datenbank
  /// ist danach dieselbe. Darum steht es auch so auf dem Knopf.
  void _abhaken() {
    DbReadIssues.clear();
    if (!mounted) return;
    setState(() {});
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final vermerke = DbReadIssues.all;
    final gesamt = DbReadIssues.total;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beim Lesen schiefgegangen'),
        actions: [
          if (vermerke.isNotEmpty)
            TextButton(
              onPressed: _abhaken,
              child: const Text('Abhaken'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (vermerke.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Text(
                'Nichts vermerkt. Beim Lesen aus der Datenbank ist seit dem '
                'Start der App alles durchgekommen.',
                style: TextStyle(fontSize: 13, color: _grau),
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            Text(
              'Diese Listen oder Zeilen ließen sich nicht lesen. Wo eine '
              'einzelne Zeile unleserlich war, steht der Rest der Liste '
              'trotzdem in der App — es fehlt also nur diese eine. Wo keine '
              'Zeile dasteht, ist die ganze Abfrage ausgefallen: Dann war '
              'die Liste in der App leer, obwohl Daten da sind.',
              style: const TextStyle(fontSize: 12, color: _grau),
            ),
            const SizedBox(height: 4),
            Text(
              gesamt > vermerke.length
                  ? '${vermerke.length} verschiedene, $gesamt Mal insgesamt.'
                  : '${vermerke.length} Stück.',
              style: const TextStyle(fontSize: 12, color: _grau),
            ),
            const SizedBox(height: 16),
            for (final v in vermerke) _zeile(v),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => FeedbackService.showReportDialog(context),
                icon: const Icon(Icons.bug_report_outlined, size: 18),
                label: const Text('Fehler melden'),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Im Bericht steht das Protokoll mit diesen Zeilen. Damit lässt '
              'sich nachsehen, woran es liegt.',
              style: TextStyle(fontSize: 11, color: _grau),
            ),
          ],
        ],
      ),
    );
  }

  Widget _zeile(DbReadIssue v) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                      v.isSingleRow
                          ? Icons.report_gmailerrorred_outlined
                          : Icons.cloud_off_outlined,
                      size: 16,
                      color: _rot),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      v.isSingleRow
                          ? 'Eine Zeile in „${v.table}"'
                          : 'Die ganze Liste „${v.table}"',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(_uhrzeit(v.at),
                      style: const TextStyle(fontSize: 11, color: _grau)),
                ],
              ),
              const SizedBox(height: 6),
              if (v.rowId != null)
                Text('Kennung der Zeile: ${v.rowId}',
                    style: const TextStyle(fontSize: 12)),
              Text('Beim Lesen in: ${v.operation}',
                  style: const TextStyle(fontSize: 11, color: _grau)),
              const SizedBox(height: 6),
              Text(v.message, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      );

  static String _uhrzeit(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';
}
