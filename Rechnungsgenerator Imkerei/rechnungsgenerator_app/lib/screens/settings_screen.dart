import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../build_info.dart';
import '../services/services.dart';
import '../models/models.dart';
import '../utils/utils.dart';
import '../utils/db_read_issues.dart';
import '../utils/feedback_service.dart';
import '../utils/file_storage.dart';
import 'catalog_screen.dart';
import 'bloom_calendar_screen.dart';
import 'apiaries_screen.dart';
import 'harvest_screen.dart';
import 'travel_log_screen.dart';
import 'places_screen.dart';
import 'senders_screen.dart';
import 'files_screen.dart';
import 'company_screen.dart';
import 'honey_stock_screen.dart';
import 'report_list_screen.dart';
import 'import_screen.dart';
import 'label_maker_screen.dart';
import 'backup_screen.dart';
import 'purchase_list_screen.dart';
import 'scan_screen.dart';
import 'stl_maker_screen.dart';
import 'stock_screen.dart';
import 'supply_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _gold = Color(0xFFf6d365);

  CompanyModel? _company;

  /// Die Abfrage nach der Firma ist durch – ob sie eine gefunden hat oder
  /// nicht.
  ///
  /// Ohne dieses Feld hieße `_company == null` zweierlei: „wird noch geladen"
  /// und „es gibt keine". Die Karte nahm immer das erste an und zeigte ein
  /// Rädchen, das sich nie beruhigte, solange keine Firmendaten angelegt
  /// waren.
  bool _companyLoaded = false;

  late TextEditingController _patternCtrl;

  /// Die Kartongrößen als Text: `250:20, 500:12, 1000:6`.
  late TextEditingController _kartonCtrl;
  late TextEditingController _zielGewichtCtrl;
  late TextEditingController _futterCtrl;
  bool _patternSaving = false;

  /// Läuft das Zurücksetzen der Test-App gerade?
  bool _zuruecksetzenBusy = false;
  String _patternPreview = '';

  /// Was am eingegebenen Format nicht stimmt. Leer heißt: in Ordnung.
  List<String> _patternProblems = const [];

  // ── Aktualisierung ──
  final UpdateService _updates = UpdateService();

  /// Prüfen oder Laden läuft. Sperrt den Knopf, damit nicht zwei Läufe
  /// gleichzeitig unterwegs sind.
  bool _updateBusy = false;

  /// Die gefundene neuere Fassung, falls es eine gibt.
  UpdateInfo? _updateFound;

  /// Klartext für die Anzeige — auch und gerade, wenn es nicht geklappt hat.
  String? _updateMessage;

  /// Anteil des Ladens zwischen 0 und 1, null wenn nicht geladen wird.
  double? _updateProgress;

  /// Das schon geladene Paket. Wichtig für den häufigsten Stolperstein:
  /// Fehlt die Installationserlaubnis, schickt Android in die
  /// Einstellungen — und danach soll das Tippen installieren, nicht
  /// vierzig Megabyte erneut holen.
  String? _updateFile;

  // ── Wärmeschrank-Stecker ──
  final TapoService _tapo = TapoService();

  late TextEditingController _tapoHostCtrl;

  /// Mail und Passwort des TP-Link-Kontos – nur, um daraus die Hashes zu
  /// rechnen. Das Passwort wird nicht gespeichert und steht deshalb auch
  /// nach dem Speichern nicht wieder im Feld.
  final TextEditingController _tapoMailCtrl = TextEditingController();
  final TextEditingController _tapoPassCtrl = TextEditingController();

  bool _tapoBusy = false;

  /// Was beim letzten Prüfen herauskam, im Klartext. Null heißt: noch nicht
  /// geprüft.
  String? _tapoMessage;
  bool _tapoOk = false;

  @override
  void initState() {
    super.initState();
    _tapoHostCtrl = TextEditingController(text: _tapo.host);
    // Das Format steht seit v8 in den App-Einstellungen und nicht mehr an der
    // Firma: so lässt es sich einstellen, bevor Firmendaten angelegt sind,
    // und das Speichern der Firmendaten kann es nicht mehr überschreiben.
    // Der Dienst hat beim App-Start geladen und antwortet ohne Warten — die
    // Karte hat damit gar nichts mehr, worauf sie warten müsste.
    _patternCtrl = TextEditingController(
      text: PersonalizationService().text(
          AppTexts.invoiceNumberPattern, InvoiceNumberGenerator.defaultPattern),
    );
    // Steht nichts gespeichert, zeigt das Feld die Vorgabe – und zwar in
    // demselben Format, das es liest. Ein leeres Feld hieße „keine
    // Kartonzahlen", und das stimmte nicht.
    _kartonCtrl = TextEditingController(
      text: PersonalizationService()
          .text(AppTexts.cartonSizes, CartonSizes.asText),
    );
    // Hier **kein** Ausweichen auf eine Vorgabe: Es gibt keine. Ein leeres
    // Feld heißt, dass kein Zielgewicht eingetragen ist, und genau das soll
    // dastehen.
    _zielGewichtCtrl = TextEditingController(
      text: PersonalizationService().text(AppTexts.hiveTargetWeights, ''),
    );
    // Auch hier keine Vorgabe: Wieviel ein Kilo Futter bringt, hängt am
    // Mittel, und eine Zahl, die niemand eingetragen hat, würde zum
    // Einkaufszettel.
    _futterCtrl = TextEditingController(
      text: PersonalizationService().text(AppTexts.feedYield, ''),
    );
    _recomputePreview();
    _patternCtrl.addListener(_updatePreview);
    FeedbackService.logScreenLoad('Settings');
    _loadCompany();
  }

  @override
  void dispose() {
    _patternCtrl.removeListener(_updatePreview);
    _patternCtrl.dispose();
    _kartonCtrl.dispose();
    _zielGewichtCtrl.dispose();
    _futterCtrl.dispose();
    _tapoHostCtrl.dispose();
    _tapoMailCtrl.dispose();
    _tapoPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCompany() async {
    final companies = await FeedbackService.measure(
        'Einstellungen: Firma laden', DatabaseService().getAllCompanies);
    if (!mounted) return;
    setState(() {
      _companyLoaded = true;
      _company = companies.isNotEmpty ? companies.first : null;
    });
    // Hält die Uhr an, die initState mit logScreenLoad gestartet hat. Damit
    // steht im Protokoll, wie lange dieser Reiter vom Antippen bis zur
    // Anzeige gebraucht hat — nicht nur, wie lange die Abfrage lief.
    FeedbackService.logScreenReady('Settings');
  }

  /// Vorschau und Hinweise neu rechnen — ohne `setState`, damit das auch aus
  /// `initState` heraus geht.
  void _recomputePreview() {
    final eingabe = _patternCtrl.text.trim();
    final format =
        eingabe.isEmpty ? InvoiceNumberGenerator.defaultPattern : eingabe;
    // Die Vorschau zeigt, was wirklich auf der Rechnung stünde — bei einem
    // untauglichen Format also die Vorgabe. Dass ausgewichen wurde, sagen die
    // Hinweise darunter.
    _patternPreview =
        InvoiceNumberGenerator.preview(format, customerName: 'Mustermann');
    _patternProblems = InvoiceNumberGenerator.problems(format);
  }

  void _updatePreview() {
    if (!mounted) return;
    setState(_recomputePreview);
  }

  Future<void> _savePattern() async {
    final pattern = _patternCtrl.text.trim();
    if (pattern.isEmpty) return;
    setState(() => _patternSaving = true);
    try {
      await PersonalizationService()
          .setText(AppTexts.invoiceNumberPattern, pattern);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Rechnungsnummer-Format gespeichert'),
          backgroundColor: Color(0xFF4ade80),
        ),
      );
      FeedbackService.logUserAction('Rechnungsnummer-Pattern gespeichert',
          context: {'pattern': pattern});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler: $e'),
          backgroundColor: Color(0xFFff6b7a),
        ),
      );
    } finally {
      if (mounted) setState(() => _patternSaving = false);
    }
  }

  void _insertVariable(String variable) {
    final ctrl = _patternCtrl;
    final sel = ctrl.selection;
    final text = ctrl.text;
    final newText = sel.isValid
        ? text.replaceRange(sel.start, sel.end, variable)
        : text + variable;
    ctrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: sel.isValid ? sel.start + variable.length : newText.length,
      ),
    );
  }

  // ── Wärmeschrank ───────────────────────────────────────────────

  /// Die drei Stundenzahlen. Geändert wird hier, gerechnet am Eimer.
  Widget _buildWarmerCard() => Card(
        child: Column(
          children: [
            _zahlZeile(
              titel: 'Beim ersten Mal',
              wert: HoneyWarmer.firstHours,
              name: AppNumbers.warmerFirstHours,
              vorgabe: HoneyWarmer.defaultFirstHours,
            ),
            const Divider(height: 1),
            _zahlZeile(
              titel: 'Wenn er schon einmal drin war',
              wert: HoneyWarmer.repeatHours,
              name: AppNumbers.warmerRepeatHours,
              vorgabe: HoneyWarmer.defaultRepeatHours,
            ),
            const Divider(height: 1),
            _zahlZeile(
              titel: 'Zu lange drin ab',
              wert: HoneyWarmer.maxHours,
              name: AppNumbers.warmerMaxHours,
              vorgabe: HoneyWarmer.defaultMaxHours,
            ),
          ],
        ),
      );

  /// Die Grenze, bis zu der ein Rest als Tara und Rückstellprobe durchgeht.
  /// Entscheidet nur über die Vorbelegung des Hakens im Abfüll-Dialog.
  Widget _buildRemainderCard() => Card(
        child: _zahlZeile(
          titel: 'Rest gilt als Tara bis',
          wert: BucketRemainder.grams,
          name: AppNumbers.remainderG,
          vorgabe: BucketRemainder.defaultG,
          einheit: 'g',
          einheitLang: 'Gramm',
          max: 25000,
        ),
      );

  /// Die Frist für eine fehlende Rechnung. Gerechnet wird an der
  /// Bestellliste und auf dem Start-Bildschirm.
  Widget _buildOrderCard() => Card(
        child: _zahlZeile(
          titel: 'Rechnung fehlt – drängt ab',
          wert: OrderInvoiceDeadline.days,
          name: AppNumbers.invoiceGraceDays,
          vorgabe: OrderInvoiceDeadline.defaultDays,
          einheit: 'Tage',
          einheitLang: 'Tage',
          max: 365,
        ),
      );

  /// Die beiden Fristen des Mahnwesens.
  ///
  /// Zwei Zahlen und nicht eine: Die erste Erinnerung richtet sich nach der
  /// Fälligkeit der Rechnung, die nächste Stufe nach der vorigen Mahnung –
  /// siehe [DunningSchedule].
  Widget _buildDunningCard() => Card(
        child: Column(
          children: [
            _zahlZeile(
              titel: 'Erinnern ab Fälligkeit',
              wert: DunningSchedule.graceDays,
              name: AppNumbers.dunningGraceDays,
              vorgabe: DunningSchedule.defaultGraceDays,
              einheit: 'Tage',
              einheitLang: 'Tage',
              min: DunningSchedule.minGraceDays,
              max: DunningSchedule.maxDays,
            ),
            const Divider(height: 1),
            _zahlZeile(
              titel: 'Abstand zur nächsten Stufe',
              wert: DunningSchedule.stepDays,
              name: AppNumbers.dunningStepDays,
              vorgabe: DunningSchedule.defaultStepDays,
              einheit: 'Tage',
              einheitLang: 'Tage',
              min: DunningSchedule.minStepDays,
              max: DunningSchedule.maxDays,
            ),
          ],
        ),
      );

  /// Die drei Texte: Zahlungserinnerung, 1. und 2. Mahnung.
  Widget _buildDunningTextsCard() => Card(
        child: Column(
          children: [
            for (final stufe in DunningStage.values) ...[
              if (stufe != DunningStage.values.first)
                const Divider(height: 1),
              ListTile(
                dense: true,
                title: Text(stufe.label,
                    style: const TextStyle(fontSize: 13)),
                subtitle: Text(
                  PersonalizationService()
                          .text(DunningTemplates.keyOf(stufe), '')
                          .trim()
                          .isEmpty
                      ? 'Vorgabe'
                      : 'eigener Text',
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF8a8a94)),
                ),
                trailing: const Icon(Icons.edit, size: 18),
                onTap: () => _editMahnText(stufe),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Text(
                'Platzhalter: ${DunningTemplates.placeholders.join(', ')}. '
                'Ein leeres Feld bedeutet die Vorgabe.',
                style: const TextStyle(
                    fontSize: 11, color: Color(0xFF8a8a94)),
              ),
            ),
          ],
        ),
      );

  /// Einen Mahntext bearbeiten.
  ///
  /// Vorbelegt mit dem, was gerade gilt – auch wenn das die Vorgabe ist:
  /// Ein leeres Feld wäre kein Anfang, und abändern ist leichter als neu
  /// tippen. Leer gemacht gilt wieder die Vorgabe.
  Future<void> _editMahnText(DunningStage stufe) async {
    final ctrl = TextEditingController(text: DunningTemplates.of(stufe));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(stufe.label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                maxLines: 12,
                minLines: 6,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              for (final platzhalter
                  in DunningTemplates.placeholderHelp.entries)
                Text(
                  '${platzhalter.key} – ${platzhalter.value}',
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF8a8a94)),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Speichern')),
        ],
      ),
    );
    if (ok != true) return;

    final text = ctrl.text.trim();
    await PersonalizationService()
        .setText(DunningTemplates.keyOf(stufe), text);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text.isEmpty
            ? '${stufe.label}: wieder die Vorgabe'
            : '${stufe.label} gespeichert'),
      ),
    );
    FeedbackService.logUserAction('Mahntext gespeichert',
        context: {'stufe': stufe.name, 'eigen': '${text.isNotEmpty}'});
  }

  /// Wieviele Gläser je Glasgröße in einen Karton gehen.
  ///
  /// Ein Textfeld und nicht drei Zahlenzeilen: Welche Glasgrößen es gibt,
  /// steht nirgends fest ([JarSizes] lebt von dem, was benutzt wird), und
  /// drei Zeilen für drei Größen wären vier, sobald eine vierte Größe
  /// dazukommt.
  Widget _buildCartonCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _kartonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Gläser je Karton',
                  hintText: '250:20, 500:12, 1000:6',
                  helperText: 'Glasgröße in Gramm, Doppelpunkt, Anzahl',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 13),
                // Der Hinweis darunter sagt, was gelesen wird – also muss
                // er beim Tippen mitlaufen. Erst beim Speichern wäre er
                // genau dann falsch, wenn man ihn braucht.
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text(
                _kartonHinweis(),
                style: const TextStyle(
                    fontSize: 11, color: Color(0xFF8a8a94)),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _kartonSpeichern,
                  child: const Text('Speichern'),
                ),
              ),
            ],
          ),
        ),
      );

  /// Was aus dem Feld gelesen würde – damit ein Tippfehler auffällt, bevor
  /// gespeichert wird.
  ///
  /// Es nennt die Größen, die **gerade** durchkommen, und nicht die, die
  /// im Feld stehen: Eine Zeile „500:abc" sieht im Feld richtig aus und
  /// fällt beim Lesen heraus.
  String _kartonHinweis() {
    final gelesen = CartonSizes.parse(_kartonCtrl.text);
    if (_kartonCtrl.text.trim().isEmpty) {
      return 'Leer bedeutet die Vorgabe: '
          '${CartonSizes.standard.entries.map((e) => '${JarSizes.labelOf(e.key)} → ${e.value}').join(', ')}.';
    }
    if (gelesen.isEmpty) {
      return 'Daraus lässt sich keine Kartongröße lesen – '
          'dann stehen die Mengen nur in Gläsern da.';
    }
    final teile = (gelesen.keys.toList()..sort())
        .map((g) => '${JarSizes.labelOf(g)} → ${gelesen[g]}')
        .join(', ');
    return 'Gelesen wird: $teile. Größen ohne Zahl stehen nur in Gläsern.';
  }

  /// Das Zielgewicht der Völker – was im Herbst auf der Waage stehen soll.
  ///
  /// Ein Textfeld und nicht eine Zahlenzeile je Art: Welche Arten es gibt,
  /// steht nirgends fest ([HiveKinds] ist freier Text). Eine Zahl ohne Art
  /// gilt für alle Völker, zu deren Art nichts eigenes dasteht – ohne sie
  /// wäre die Einstellung an jedem Volk wirkungslos, an dem keine Art
  /// eingetragen ist.
  Widget _buildHiveWeightCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _zielGewichtCtrl,
                decoration: const InputDecoration(
                  labelText: 'Zielgewicht in kg',
                  hintText: '20, Ableger:12, MiniPlus:6',
                  helperText: 'Zahl allein gilt für alle · Art, '
                      'Doppelpunkt, Zahl',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 13),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text(
                _zielGewichtHinweis(),
                style: const TextStyle(
                    fontSize: 11, color: Color(0xFF8a8a94)),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _zielGewichtSpeichern,
                  child: const Text('Speichern'),
                ),
              ),
            ],
          ),
        ),
      );

  /// Wieviel Stockgewicht ein Kilo Futtermittel bringt.
  ///
  /// Damit rechnet der Futterbedarf aus Kilo Gewicht Kilo Futter. Steht
  /// nichts da, bleibt es bei Kilo Gewicht – und das sagt der Bildschirm
  /// dort auch, statt eine Zahl zu erfinden.
  Widget _buildFeedYieldCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _futterCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Futterausbeute in kg Gewicht je kg Futter',
                  hintText: '0,75',
                  helperText: 'Was ein Kilo deines Futters am Volk bringt',
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 13),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Text(
                _futterHinweis(),
                style: const TextStyle(
                    fontSize: 11, color: Color(0xFF8a8a94)),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _futterSpeichern,
                  child: const Text('Speichern'),
                ),
              ),
            ],
          ),
        ),
      );

  /// Was aus dem Feld gelesen würde, mit einem Beispiel zum Nachrechnen.
  String _futterHinweis() {
    if (_futterCtrl.text.trim().isEmpty) {
      return 'Leer heißt: Im Futterbedarf steht nur das fehlende Stockgewicht '
          'in kg, keine Futtermenge – die wird nicht geraten.';
    }
    final gelesen = FeedYield.parse(_futterCtrl.text);
    if (gelesen == null) {
      return 'Daraus lässt sich keine Ausbeute lesen – erlaubt sind '
          '${AppUtils.formatNumber(FeedYield.min)} bis '
          '${AppUtils.formatNumber(FeedYield.max)}.';
    }
    final fuerZehn = 10 / gelesen;
    return 'Gelesen wird ${AppUtils.formatNumber(gelesen)} — für 10 kg '
        'Gewicht sind das ${AppUtils.formatNumber(fuerZehn)} kg Futter.';
  }

  Future<void> _futterSpeichern() async {
    final text = _futterCtrl.text.trim();
    try {
      await PersonalizationService().setText(AppTexts.feedYield, text);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Futterausbeute gespeichert'),
          backgroundColor: Color(0xFF4ade80),
        ),
      );
      FeedbackService.logUserAction('Futterausbeute gespeichert',
          context: {'text': text});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler: $e'),
          backgroundColor: const Color(0xFFff6b7a),
        ),
      );
    }
  }

  /// Was aus dem Feld gelesen würde – damit ein Tippfehler auffällt, bevor
  /// gespeichert wird. Es nennt, was **gerade** durchkommt, nicht, was im
  /// Feld steht.
  String _zielGewichtHinweis() {
    if (_zielGewichtCtrl.text.trim().isEmpty) {
      return 'Leer heißt: kein Ziel. Am Volk steht dann nur, was gewogen '
          'wurde – geraten wird nichts.';
    }
    final gelesen = HiveTargetWeights.parse(_zielGewichtCtrl.text);
    if (gelesen.general == null && gelesen.byKind.isEmpty) {
      return 'Daraus lässt sich kein Zielgewicht lesen – '
          'erlaubt sind ${AppUtils.formatNumber(HiveTargetWeights.min)} '
          'bis ${AppUtils.formatNumber(HiveTargetWeights.max)} kg.';
    }
    final teile = <String>[
      if (gelesen.general != null)
        'alle → ${AppUtils.formatNumber(gelesen.general!)} kg',
      for (final art in gelesen.byKind.keys.toList()..sort())
        '$art → ${AppUtils.formatNumber(gelesen.byKind[art]!)} kg',
    ];
    final fehlt = gelesen.general == null
        ? ' Völker anderer Art bekommen kein Ziel.'
        : '';
    return 'Gelesen wird: ${teile.join(', ')}.$fehlt';
  }

  Future<void> _zielGewichtSpeichern() async {
    final text = _zielGewichtCtrl.text.trim();
    try {
      await PersonalizationService()
          .setText(AppTexts.hiveTargetWeights, text);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Zielgewicht gespeichert'),
          backgroundColor: Color(0xFF4ade80),
        ),
      );
      FeedbackService.logUserAction('Zielgewicht gespeichert',
          context: {'text': text});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler: $e'),
          backgroundColor: const Color(0xFFff6b7a),
        ),
      );
    }
  }

  Future<void> _kartonSpeichern() async {
    final text = _kartonCtrl.text.trim();
    try {
      await PersonalizationService().setText(AppTexts.cartonSizes, text);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✓ Gläser je Karton gespeichert'),
          backgroundColor: Color(0xFF4ade80),
        ),
      );
      FeedbackService.logUserAction('Kartongrößen gespeichert',
          context: {'text': text});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fehler: $e'),
          backgroundColor: const Color(0xFFff6b7a),
        ),
      );
    }
  }

  /// Eine einstellbare Zahl als Zeile.
  ///
  /// Stand dreimal für Stunden da; mit der Rechnungsfrist kam eine vierte
  /// Zahl in einer anderen Einheit dazu, und zwei fast gleiche Zeilen
  /// laufen auseinander. Darum eine Zeile mit einer Einheit.
  Widget _zahlZeile({
    required String titel,
    required int wert,
    required String name,
    required int vorgabe,
    String einheit = 'h',
    String einheitLang = 'Stunden',
    int min = 1,
    int max = 500,
  }) =>
      ListTile(
        dense: true,
        title: Text(titel, style: const TextStyle(fontSize: 13)),
        subtitle: Text(
          wert == vorgabe
              ? 'Vorgabe'
              : 'geändert, Vorgabe $vorgabe $einheit',
          style: const TextStyle(fontSize: 10, color: Color(0xFF8a8a94)),
        ),
        trailing: Text('$wert $einheit',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700)),
        onTap: () => _editZahl(
          titel: titel,
          name: name,
          wert: wert,
          vorgabe: vorgabe,
          einheit: einheit,
          einheitLang: einheitLang,
          min: min,
          max: max,
        ),
      );

  Future<void> _editZahl({
    required String titel,
    required String name,
    required int wert,
    required int vorgabe,
    required String einheit,
    required String einheitLang,
    required int min,
    required int max,
  }) async {
    final ctrl = TextEditingController(text: '$wert');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: einheitLang,
                isDense: true,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 8),
            Text('Vorgabe: $vorgabe $einheit',
                style: const TextStyle(
                    fontSize: 10, color: Color(0xFF8a8a94))),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Speichern')),
        ],
      ),
    );
    if (ok != true) return;

    final neu = int.tryParse(ctrl.text.trim());
    // Die untere Grenze ist nicht überall eins: Bei der Mahnfrist sind null
    // Tage eine Ansage – wer am Fälligkeitstag selbst erinnern will, soll
    // das können.
    if (neu == null || neu < min || neu > max) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Zwischen $min und $max $einheitLang, bitte als '
                'ganze Zahl')),
      );
      return;
    }
    await PersonalizationService().setNumber(name, neu.toDouble());
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$titel: $neu $einheit')));
  }

  // ── Wärmeschrank-Stecker (Tapo) ────────────────────────────────

  /// Die Einrichtung des Steckers – und die Diagnose, die aus einem
  /// „geht nicht" ein „schalte X ein" macht.
  Widget _buildTapoCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _tapoHostCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Adresse des Steckers',
                  hintText: '192.168.1.42',
                  helperText: 'Steht in der Tapo-App unter den '
                      'Geräteinformationen. Am besten im Router eine feste '
                      'Adresse vergeben – eine wandernde Adresse ist der '
                      'häufigste Grund, warum es eines Tages nicht mehr geht.',
                  helperMaxLines: 4,
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _tapoMailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'TP-Link-Konto: Mail',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _tapoPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'TP-Link-Konto: Passwort',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Dieselbe Mail und dasselbe Passwort wie in der Tapo-App. '
                'Das Passwort wird nicht gespeichert – nur ein Hash daraus, '
                'mit dem man an den Stecker im eigenen WLAN kommt, aber '
                'nicht in dein Konto. Darum steht es nach dem Speichern auch '
                'nicht wieder im Feld.',
                style: TextStyle(
                    fontSize: 10, color: Color(0xFF8a8a94), height: 1.35),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _tapoBusy ? null : _saveAndCheckTapo,
                      icon: _tapoBusy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.wifi_tethering, size: 18),
                      label: const Text('Verbindung prüfen'),
                    ),
                  ),
                  if (_tapo.isConfigured) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _tapoBusy ? null : _forgetTapo,
                      child: const Text('Entfernen'),
                    ),
                  ],
                ],
              ),
              if (_tapoMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _tapoMessage!,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: _tapoOk
                        ? const Color(0xFF4ade80)
                        : const Color(0xFFff6b7a),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              const Text(
                'Eine Meldung, sobald der Stecker angeht, kann die Tapo-App '
                'selbst – und zwar von überall, auch wenn du nicht im WLAN '
                'bist: Tapo-App → Smart → + → Automation, Auslöser „Status '
                'der Steckdose ändert sich", Aktion „Benachrichtigung '
                'senden". BeeBrain kann das nicht ersetzen: es müsste dafür '
                'neben dem Schrank stehen. Was BeeBrain dafür kann, und die '
                'Tapo-App nicht: dem Stecker beim Einstellen des Eimers '
                'sagen, wann er sich selbst abschalten soll.',
                style: TextStyle(
                    fontSize: 10, color: Color(0xFF8a8a94), height: 1.4),
              ),
            ],
          ),
        ),
      );

  /// Speichern und gleich nachsehen, ob es wirklich geht.
  ///
  /// Beides in einem Griff, weil das eine ohne das andere nichts wert ist:
  /// Eine gespeicherte Adresse, die niemand geprüft hat, fällt erst am
  /// Wärmeschrank auf.
  Future<void> _saveAndCheckTapo() async {
    final adresse = _tapoHostCtrl.text.trim();
    final mail = _tapoMailCtrl.text.trim();
    final passwort = _tapoPassCtrl.text;
    final neuerZugang = mail.isNotEmpty && passwort.isNotEmpty;

    if (adresse.isEmpty || (!neuerZugang && !_tapo.isConfigured)) {
      setState(() {
        _tapoOk = false;
        _tapoMessage = 'Adresse, Mail und Passwort – dieselben wie in der '
            'Tapo-App.';
      });
      return;
    }

    setState(() => _tapoBusy = true);
    if (neuerZugang) {
      await _tapo.save(host: adresse, mail: mail, password: passwort);
    } else {
      // Nur die Adresse hat sich geändert; die Hashes liegen schon.
      await PersonalizationService().setText(AppTexts.tapoHost, adresse);
    }
    // Das Passwort nicht im Feld stehen lassen: gespeichert ist es nicht,
    // und ein Feld, das etwas anderes behauptet, lügt.
    _tapoPassCtrl.clear();

    final zustand = await _tapo.read();
    if (!mounted) return;
    setState(() {
      _tapoBusy = false;
      _tapoOk = zustand.ok;
      _tapoMessage = zustand.ok
          ? _tapoFound(zustand.value!)
          : zustand.message;
    });
    FeedbackService.logUserAction('Tapo-Stecker geprüft',
        context: {'erfolg': '${zustand.ok}'});
  }

  /// Was gefunden wurde. Modell und Firmware stehen dabei, weil sie die
  /// nächste Frage beantworten: ob dieses Gerät das Protokoll überhaupt
  /// noch spricht.
  String _tapoFound(TapoState stecker) {
    final abschaltung = stecker.shutdownAt == null
        ? 'ohne eigene Abschaltung'
        : 'schaltet sich von allein ab';
    return '✓ Gefunden: ${stecker.model} · Firmware ${stecker.firmware} · '
        'gerade ${stecker.on ? 'an' : 'aus'}, $abschaltung'
        '${_tapo.protokoll == null ? '' : ' · ${_tapo.protokoll}'}';
  }

  Future<void> _forgetTapo() async {
    await _tapo.forget();
    _tapoHostCtrl.clear();
    _tapoMailCtrl.clear();
    _tapoPassCtrl.clear();
    if (!mounted) return;
    setState(() {
      _tapoOk = false;
      _tapoMessage = 'Entfernt. Die Uhr am Eimer läuft weiter – sie hat den '
          'Stecker nie gebraucht.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Test-App ──────────────────────────────────────────
            // Steht ganz oben, weil es der Grund ist, warum diese App
            // überhaupt auf dem Handy liegt. In der echten App gibt es
            // diesen Abschnitt nicht – `kIstTestApp` entscheidet das beim
            // Bau, nicht zur Laufzeit.
            if (kIstTestApp) ...[
              _testKarte(),
              const SizedBox(height: 32),
            ],

            // ── Verbindungsstatus ─────────────────────────────────
            const Text(
              'Verbindungsstatus',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Consumer<ConnectivityService>(
              builder: (context, connectivity, _) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: connectivity.isOnline
                                    ? const Color(0xFF4ade80)
                                    : const Color(0xFFff6b7a),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              connectivity.isOnline ? 'Online' : 'Offline',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          connectivity.isOnline
                              ? 'Die App ist mit dem Internet verbunden'
                              : 'Alles liegt auf diesem Gerät. Das Netz braucht BeeBrain nur, um nach einer neuen Fassung zu sehen.',
                          style: const TextStyle(color: Color(0xFF8a8a94)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 32),

            // ── Rechnungsnummern ──────────────────────────────────
            const Text(
              'Rechnungsnummern',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildInvoiceNumberCard(),
            const SizedBox(height: 32),

            // ── Unternehmenseinstellungen ─────────────────────────
            const Text(
              'Unternehmenseinstellungen',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            // Klartext statt Schweigen: ohne Firmendaten hat jede Rechnung
            // keinen Absender. Bisher stand hier nur ein Knopf, und dass er
            // noch nie gedrückt wurde, sagte niemand.
            if (_companyLoaded && _company == null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _gold.withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _gold.withAlpha(120)),
                ),
                child: const Text(
                  'Firmendaten sind noch nicht angelegt — eine Rechnung hätte '
                  'damit keinen Absender. Das Rechnungsnummer-Format oben '
                  'lässt sich trotzdem schon einstellen.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
                ),
              ),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const CompanyScreen()),
                  );
                  // Nach der Rückkehr neu nachsehen: sonst stünde der Hinweis
                  // noch da, obwohl die Firmendaten gerade angelegt wurden.
                  await _loadCompany();
                },
                icon: const Icon(Icons.business),
                label: const Text('Firmendaten'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Kommt ein Beleg von einer anderen Anschrift als dem Betrieb – '
              'ein zweiter Standort, ein Verein –, steht die in einer eigenen '
              'Liste und lässt sich an der Rechnung und am Brief auswählen. '
              'Konto und Steuernummer bleiben dabei die des Betriebs.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SendersScreen()),
                  );
                },
                icon: const Icon(Icons.markunread_mailbox_outlined),
                label: const Text('Absenderanschriften'),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const ImportScreen()),
                  );
                },
                icon: const Icon(Icons.download_outlined),
                label: const Text('Daten aus dem Rechnungsgenerator '
                    'übernehmen'),
              ),
            ),
            const SizedBox(height: 12),
            // Die Sicherung steht neben dem Übernehmen, nicht neben dem
            // Löschen: Beides bringt Daten in die App oder aus ihr heraus.
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BackupScreen()),
                  );
                },
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Sichern und zurücklesen'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Lager ─────────────────────────────────────────────
            // Die Navigationsleiste trägt schon neun Ziele; ein zehntes
            // wäre nicht mehr lesbar. Das Lager ist deshalb von hier und
            // über die Dashboard-Kachel erreichbar.
            const Text(
              'Lager',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Honig in Eimern mit Zustand und Lagerplatz, dazu Gläser, '
              'Futter, Mittelwände und Behandlungsmittel mit '
              'Mindestbestand. Was davon dazugekauft wird, kommt über die '
              'Einkäufe herein – mit Beleg, Preis und Vorsteuer.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const HoneyStockScreen()),
                  );
                },
                icon: const Icon(Icons.hive_outlined),
                label: const Text('Honiglager'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const StockScreen()),
                  );
                },
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Gläser und Material'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const PurchaseListScreen()),
                  );
                },
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Einkäufe'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SupplyScreen()),
                  );
                },
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('Futter und Einkauf'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Ablage ────────────────────────────────────────────
            // Kein zehnter Tab: Die Leiste unten ist voll, und was man
            // einmal hinterlegt und dann im Winter wieder braucht, gehört
            // nicht neben die Eimer.
            const Text(
              'Ablage',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Druckvorlagen, Bescheinigungen und was sonst aufbewahrt '
              'werden soll – in Mappen, zum Ansehen und Drucken. Die '
              'Datei wird kopiert; das Original bleibt, wo es ist. Die '
              'Kopie liegt in der App: Kein anderes Programm kommt an '
              'sie – ${FileStorage.lossNote}.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FilesScreen()),
                  );
                },
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Dateien'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Verzeichnisse ─────────────────────────────────────
            const Text(
              'Verzeichnisse',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Was die App zur Auswahl stellt: Zustände am Eimer, '
              'Honigsorten, Lager-Kategorien, Buchungsgründe und Maßnahmen '
              'am Volk. Beschriftungen, Reihenfolge und Farben sind deine; '
              'eigene Einträge kannst du dazunehmen.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const CatalogScreen()),
                  );
                },
                icon: const Icon(Icons.list_alt_outlined),
                label: const Text('Auswahllisten anpassen'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Orte ──────────────────────────────────────────────
            const Text(
              'Orte',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wo etwas liegt („Keller Regal") und wo gearbeitet wird '
              '(Wärmeschrank, Melitherm, Abfüllplatz). Ein Aufkleber auf '
              'einem Ort führt in den Ablauf, der dort ansteht. Die Nummer '
              'des Fachs gehört nicht in den Namen – die wird am Eimer '
              'getippt.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const PlacesScreen()),
                  );
                },
                icon: const Icon(Icons.place_outlined),
                label: const Text('Orte pflegen'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Bienenstände ──────────────────────────────────────
            const Text(
              'Bienenstände',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wo die Völker stehen. Je Stand die Adresse oder die '
              'Koordinaten zum Hinfinden, wem das Land gehört und was '
              'abgesprochen ist. Am Stand steht, wer dort steht und was '
              'gerade blüht. Der Aufstellungsort („Reihe 2") gehört nicht '
              'in den Namen – der wird am Volk gewählt und trägt das '
              'Kürzel.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const ApiariesScreen()),
                  );
                },
                icon: const Icon(Icons.hive_outlined),
                label: const Text('Bienenstände pflegen'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const TravelLogScreen()),
                  );
                },
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Wanderbuch'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const HarvestScreen()),
                  );
                },
                icon: const Icon(Icons.scale_outlined),
                label: const Text('Erntebilanz'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Blühkalender ──────────────────────────────────────
            const Text(
              'Blühkalender',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wann welche Tracht an welchem Stand blüht. Die App bringt '
              'keine Blütezeiten mit – in deiner Lage blüht es anders als '
              'im Lehrbuch. Du trägst einen Zeitraum ein, und was du '
              'draußen siehst, berichtigt ihn über die Jahre. Was gerade '
              'blüht, steht auch im Saisonplan bei den Arbeiten an dem '
              'Stand.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const BloomCalendarScreen()),
                  );
                },
                icon: const Icon(Icons.local_florist_outlined),
                label: const Text('Blühkalender öffnen'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Völker ────────────────────────────────────────────
            const Text(
              'Völker',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wieviel ein Volk im Herbst wiegen soll. Daneben steht am '
              'Volk, was zuletzt gewogen wurde (Maßnahme „Wiegen") und was '
              'noch fehlt. Was ein Volk braucht, hängt an Beute und '
              'Wabenmaß – darum wird die Zahl eingetragen und nicht '
              'gerechnet.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildHiveWeightCard(),
            const SizedBox(height: 10),
            _buildFeedYieldCard(),
            const SizedBox(height: 32),

            // ── Wärmeschrank ──────────────────────────────────────
            const Text(
              'Wärmeschrank',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wie lange ein Eimer im Wärmeschrank steht. Beim ersten Mal '
              'länger, danach genügt weniger – die Uhr am Eimer rechnet '
              'damit. „Zu lange drin ab" ist die zweite Meldung: Bei 40 °C '
              'über Tage steigt der HMF, und Diastase und Invertase gehen '
              'kaputt.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildWarmerCard(),
            const SizedBox(height: 20),
            const Text(
              'Stecker am Wärmeschrank (Tapo)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ist ein Tapo-Stecker eingerichtet, schaltet „Timer starten" '
              'den Schrank mit ein und schreibt die Abschaltzeit in den '
              'Stecker selbst: Der Schrank geht dann von allein aus – ohne '
              'Handy, ohne WLAN, ohne Cloud.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildTapoCard(),
            const SizedBox(height: 20),
            const Text(
              'Wann ein Eimer leer ist',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wird der Eimer mitgewogen und bleibt eine Rückstellprobe '
              'zurück, kommen weniger Kilo heraus, als eingewogen wurden – '
              'leer ist er trotzdem. Bleibt beim Abfüllen höchstens diese '
              'Menge übrig, ist der Haken „Eimer ist leer" schon gesetzt. '
              'Gebucht wird der Rest nie als abgefüllt.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildRemainderCard(),
            const SizedBox(height: 32),

            // ── Bestellungen ──────────────────────────────────────
            const Text(
              'Bestellungen',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Eine ausgelieferte Bestellung bleibt offen, bis eine Rechnung '
              'daraus wird – sie trägt dann die Marke „Rechnung fehlt". Nach '
              'dieser Frist färbt sich der Hinweis rot.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildOrderCard(),
            const SizedBox(height: 12),
            const Text(
              'Bestellt wird in Gläsern, geliefert in Kartons. Damit beide '
              'Zahlen nebeneinander stehen können, braucht jede Glasgröße '
              'ihre Kartongröße – ein 1-kg-Karton fasst weniger Stück als '
              'ein 250-g-Karton. Für eine Größe ohne Zahl stehen die '
              'Mengen nur in Gläsern da; geraten wird nichts.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildCartonCard(),
            const SizedBox(height: 32),

            // ── Mahnwesen ─────────────────────────────────────────
            const Text(
              'Mahnwesen',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Eine gestellte Rechnung wird nach ihrem Zahlungsziel '
              'überfällig – das steht an der Rechnung selbst. Die erste '
              'Erinnerung rechnet von diesem Tag an, jede weitere Stufe '
              'vom Tag der vorigen Mahnung. Nach der 2. Mahnung ist in der '
              'App Schluss.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildDunningCard(),
            const SizedBox(height: 12),
            const Text(
              'Die Texte, die beim Mahnen vorgeschlagen werden. Vor dem '
              'Verschicken stehen sie noch einmal da und lassen sich '
              'ändern.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildDunningTextsCard(),
            const SizedBox(height: 32),

            // ── Fehlerberichte ────────────────────────────────────
            const Text(
              'Fehlerberichte',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Gemeldete Fehler werden auf dem Gerät abgelegt und gehen per '
              'Mail an ${FeedbackService.supportEmail}. Von hier aus lassen '
              'sie sich jederzeit erneut senden, teilen oder kopieren.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const ReportListScreen()),
                  );
                },
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('Abgelegte Berichte'),
              ),
            ),
            const SizedBox(height: 32),

            // ── Scannen ───────────────────────────────────────────
            const Text(
              'Scannen',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Einen QR-Code fotografieren oder einen Chip anlegen – die App '
              'geht dann zu dem, was dahintersteckt: Volk, Eimer oder Ort. '
              'Eine unbekannte Nummer wird beim ersten Scan einmal '
              'zugeordnet. Derselbe Knopf steht auf dem Start-Bildschirm.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ScanScreen()),
                  );
                },
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scannen'),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Noch kein Aufkleber am Wärmeschrank? Hier entsteht einer – '
              'Name, was dort getan wird, drucken. Scannen musst du dafür '
              'nichts.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const LabelMakerScreen()),
                  );
                },
                icon: const Icon(Icons.qr_code_2),
                label: const Text('Aufkleber machen'),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Hält Papier nicht lange genug – am Stand, am Eimer im '
              'Kühlraum, am Wärmeschrank? Dann ein Schild zum 3D-Drucken.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const StlMakerScreen()),
                  );
                },
                icon: const Icon(Icons.view_in_ar_outlined),
                label: const Text('Schild drucken (3D)'),
              ),
            ),
            const SizedBox(height: 32),

            // ── App-Information ───────────────────────────────────
            const Text(
              'App-Information',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('Anwendung', kAppName),
                    const SizedBox(height: 8),
                    _buildInfoRow('Version', kAppVersion),
                    const SizedBox(height: 8),
                    _buildInfoRow('Build', '#$kBuildNumber'),
                    const SizedBox(height: 8),
                    _buildInfoRow('Datenbankversion',
                        DatabaseService.schemaVersion.toString()),
                    const SizedBox(height: 8),
                    // Womit sich entscheiden lässt, ob ein Paket ohne die
                    // 32-Bit-Bibliotheken auf dieses Handy passt. Bis
                    // Build 75 wurde das angenommen – jetzt steht es da.
                    _buildInfoRow('Gerät', DeviceAbi.label),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // ── Aktualisierung ────────────────────────────────────
            const Text(
              'Aktualisierung',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'BeeBrain sieht auf Knopfdruck nach, ob eine neuere Fassung '
              'veröffentlicht ist, lädt sie und übergibt sie Android zur '
              'Installation. Von selbst passiert das nie — am Bienenstand '
              'wäre ein überraschender Download eine Zumutung.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 12),
            _buildUpdateCard(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ── Test-App ───────────────────────────────────────────────────

  /// Der Knopf, der alles löscht. Gibt es nur in der Test-Fassung.
  Widget _testKarte() => Card(
        color: const Color(0x14ff6b7a),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.science_outlined, color: Color(0xFFff6b7a)),
                  SizedBox(width: 8),
                  Text('Test-App',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Hier darfst du alles ausprobieren. Diese App hat ihren '
                'eigenen Datenbestand – was du hier anlegst oder löschst, '
                'berührt deine echte BeeBrain nicht.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _zuruecksetzenBusy ? null : _zuruecksetzen,
                  icon: _zuruecksetzenBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.restart_alt),
                  label: Text(_zuruecksetzenBusy
                      ? 'Wird gelöscht …'
                      : 'Alles löschen und von vorn anfangen'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFff6b7a),
                      foregroundColor: Colors.white),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Ein Lesefehler in der Datenbank lässt sich am Gerät nicht '
                'herbeiführen — und ohne einen ist nicht zu sehen, ob der '
                'Streifen auf dem Start-Bildschirm tut, was er soll. Darum '
                'dieser Knopf: Er legt einen Vermerk an, so wie ein echter '
                'Lesefehler es täte. An den Daten ändert er nichts.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _leseFehlerVortaeuschen,
                  icon: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: const Text('Lesefehler vortäuschen'),
                ),
              ),
            ],
          ),
        ),
      );

  /// Einen Lesefehler vortäuschen — nur in der Test-App.
  ///
  /// Der Vermerk sieht aus wie einer von [DatabaseService.readList]: eine
  /// Zeile im Honiglager, die sich nicht lesen ließ. Damit sind Streifen,
  /// Seite und Abhaken am Gerät zu prüfen, ohne die Datenbank zu beschädigen.
  void _leseFehlerVortaeuschen() {
    DbReadIssues.note(
      operation: 'getAllHoneyBuckets',
      table: 'honey_buckets',
      message: 'Vorgetäuscht über den Knopf in der Test-App — '
          'an den Daten ist nichts verändert.',
      rowId: 'test-${DateTime.now().millisecondsSinceEpoch}',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Vermerkt. Auf dem Start-Bildschirm steht jetzt der '
          'Streifen.'),
    ));
  }

  /// Zurück auf Werkseinstellung: alles weg, Vorgaben neu.
  Future<void> _zuruecksetzen() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wirklich alles löschen?'),
        content: const Text(
          'Völker, Maßnahmen, Eimer, Lager, Bestellungen, Rechnungen, '
          'Briefe, Kunden, Artikel, Dateien und Fotos verschwinden. Auch '
          'die Einstellungen: Firmendaten, Rechnungsnummern-Format, '
          'Wärmeschrank, Stecker, Verzeichnisse.\n\n'
          'Die App steht danach da wie frisch installiert. Deine echte '
          'BeeBrain ist davon nicht betroffen.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Alles löschen',
                style: TextStyle(color: Color(0xFFff6b7a))),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _zuruecksetzenBusy = true);
    try {
      await FactoryReset().run();
      // Der Stecker-Zugang liegt auch im Speicher des Dienstes – ohne das
      // stünde die Verbindung noch da, obwohl die Zeile weg ist.
      await _tapo.forget();
      if (!mounted) return;
      _patternCtrl.text = InvoiceNumberGenerator.defaultPattern;
      _kartonCtrl.text = CartonSizes.asText;
      _zielGewichtCtrl.text = '';
      _futterCtrl.text = '';
      _tapoHostCtrl.text = '';
      _tapoMailCtrl.text = '';
      _tapoPassCtrl.text = '';
      _recomputePreview();
      await _loadCompany();
      if (!mounted) return;
      setState(() => _zuruecksetzenBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Alles gelöscht – die App ist wie frisch '
              'installiert.')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _zuruecksetzenBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Konnte nicht gelöscht werden: $e')));
    }
  }

  // ── Aktualisierungs-Karte ──────────────────────────────────────
  Widget _buildUpdateCard() {
    final gefunden = _updateFound;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (gefunden != null) ...[
              Row(
                children: [
                  const Icon(Icons.system_update_outlined,
                      color: Color(0xFF22c55e)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Build #${gefunden.buildNumber} steht bereit'
                      ' · ${gefunden.readableSize}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              if (gefunden.notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  gefunden.notes,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF8a8a94)),
                ),
              ],
              const SizedBox(height: 12),
            ],

            if (_updateMessage != null) ...[
              Text(
                _updateMessage!,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
            ],

            if (_updateProgress != null) ...[
              LinearProgressIndicator(value: _updateProgress),
              const SizedBox(height: 6),
              Text(
                '${((_updateProgress ?? 0) * 100).round()} % von '
                '${gefunden?.readableSize ?? ''}',
                style: const TextStyle(
                    fontSize: 12, color: Color(0xFF8a8a94)),
              ),
              const SizedBox(height: 12),
            ],

            SizedBox(
              width: double.infinity,
              child: gefunden == null
                  ? ElevatedButton.icon(
                      onPressed: _updateBusy ? null : _checkForUpdate,
                      icon: _updateBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh),
                      label: Text(_updateBusy
                          ? 'Wird nachgesehen …'
                          : 'Nach neuer Fassung sehen'),
                    )
                  : ElevatedButton.icon(
                      onPressed: _updateBusy ? null : _downloadAndInstall,
                      icon: Icon(_updateFile == null
                          ? Icons.download_outlined
                          : Icons.install_mobile_outlined),
                      label: Text(
                        _updateBusy
                            ? 'Wird geladen …'
                            : _updateFile == null
                                ? 'Herunterladen und installieren'
                                : 'Installieren',
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkForUpdate() async {
    setState(() {
      _updateBusy = true;
      _updateMessage = null;
      _updateFound = null;
      _updateFile = null;
    });

    try {
      // Erst das Gerät fragen: Ohne Verbindung einen ehrlichen Satz, statt
      // zwanzig Sekunden auf einen Zeitablauf zu warten.
      if (!await ConnectivityService().checkConnection()) {
        if (!mounted) return;
        setState(() => _updateMessage =
            'Keine Internetverbindung. Zum Nachsehen braucht BeeBrain '
            'einmal Netz — im Keller also später.');
        return;
      }

      final ergebnis = await _updates.check();
      if (!mounted) return;
      setState(() {
        if (ergebnis.status == UpdateStatus.available) {
          _updateFound = ergebnis.info;
        } else if (ergebnis.status == UpdateStatus.upToDate) {
          _updateMessage = 'BeeBrain ist aktuell (Build #$kBuildNumber).';
        } else {
          _updateMessage =
              ergebnis.detail ?? 'Die Prüfung hat nicht geklappt.';
        }
      });
    } finally {
      if (mounted) setState(() => _updateBusy = false);
    }
  }

  Future<void> _downloadAndInstall() async {
    final fassung = _updateFound;
    if (fassung == null) return;

    // Liegt das Paket vom vorigen Versuch **vollständig** da, nicht erneut
    // laden. Dass es nur daliegt, genügt nicht: ein halbes Paket ginge sonst
    // bei jedem Tippen wieder an den Installer, und der sagt jedes Mal
    // dasselbe („App wurde nicht installiert"), ohne den Grund zu nennen.
    final schonDa = _updateFile;
    if (schonDa != null && await _updates.fileIsComplete(schonDa, fassung)) {
      if (!mounted) return;
      setState(() {
        _updateBusy = true;
        _updateMessage = null;
      });
      await _installFile(schonDa);
      return;
    }

    setState(() {
      _updateBusy = true;
      _updateMessage = null;
      _updateProgress = 0;
    });

    final pfad = await _updates.download(
      fassung,
      onProgress: (anteil, geladen, gesamt) {
        if (!mounted) return;
        // Nur bei jedem ganzen Prozent neu zeichnen. Sonst baut sich die
        // Oberfläche bei vierzig Megabyte hunderte Male neu auf.
        final bisher = _updateProgress ?? 0;
        if (anteil < 1 && (anteil - bisher).abs() < 0.01) return;
        setState(() => _updateProgress = anteil);
      },
    );

    if (!mounted) return;
    if (pfad == null) {
      setState(() {
        _updateBusy = false;
        _updateProgress = null;
        _updateMessage = 'Das Herunterladen ist abgebrochen. Die halbe Datei '
            'wurde gelöscht; mit stabilerem Netz noch einmal versuchen.';
      });
      return;
    }

    setState(() {
      _updateProgress = null;
      _updateFile = pfad;
    });
    await _installFile(pfad);
  }

  Future<void> _installFile(String pfad) async {
    final ergebnis = await _updates.install(pfad);
    if (!mounted) return;
    setState(() {
      _updateBusy = false;
      _updateProgress = null;
      if (ergebnis == InstallOutcome.started) {
        _updateMessage = 'Android übernimmt und fragt gleich um Erlaubnis. '
            'Deine Daten bleiben dabei erhalten.';
      } else if (ergebnis == InstallOutcome.permissionNeeded) {
        _updateMessage = 'BeeBrain darf noch keine Apps installieren. Die '
            'Einstellung dafür ist jetzt offen — erlauben, zurückkommen und '
            'hier noch einmal tippen. Das Paket ist schon geladen.';
      } else if (ergebnis == InstallOutcome.unsupported) {
        _updateMessage = 'Installieren geht nur auf Android.';
      } else {
        _updateMessage = 'Die Installation ließ sich nicht starten. Das '
            'Paket liegt im Zwischenspeicher und lässt sich auch über die '
            'Dateien-App öffnen.';
      }
    });
  }

  // ── Rechnungsnummer-Karte ──────────────────────────────────────
  /// Die Karte „Rechnungsnummern".
  ///
  /// Hier stand ein Rädchen, solange `_company == null` war — und gesetzt
  /// wurde `_company` nur, wenn die Datenbank eine Firma hergab. Ohne
  /// angelegte Firmendaten drehte es sich deshalb für immer: es wartete auf
  /// etwas, das nie kommen konnte.
  ///
  /// Jetzt gibt es hier gar kein Warten mehr. Das Format kommt aus dem
  /// [PersonalizationService], der beim App-Start geladen hat und ohne
  /// Verzögerung antwortet. Kein Rädchen, kein Ladezustand, keine Firma.
  Widget _buildInvoiceNumberCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pattern-Eingabe
            const Text(
              'Format-Vorlage',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _patternCtrl,
              decoration: InputDecoration(
                hintText: InvoiceNumberGenerator.defaultPattern,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.restore),
                  tooltip: 'Zurücksetzen',
                  onPressed: () {
                    _patternCtrl.text =
                        InvoiceNumberGenerator.defaultPattern;
                  },
                ),
              ),
            ),

            // Was am Format nicht stimmt. Der Generator weicht in dem Fall auf
            // die Vorgabe aus, damit nie geschweifte Klammern auf einem Beleg
            // landen — aber stillschweigend soll das nicht passieren.
            if (_patternProblems.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFff6b7a).withAlpha(30),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFff6b7a)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final hinweis in _patternProblems)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text('⚠ $hinweis',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFFff6b7a))),
                      ),
                    const Text(
                      'Solange das so ist, wird die Vorgabe benutzt.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF8a8a94)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Verfügbare Variablen (Chips)
            const Text(
              'Verfügbare Variablen — antippen zum Einfügen:',
              style: TextStyle(fontSize: 11, color: Color(0xFF8a8a94)),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: InvoiceNumberGenerator.variables.map((v) {
                return ActionChip(
                  label: Text(
                    v.variable,
                    style: const TextStyle(
                        fontSize: 11, fontFamily: 'monospace'),
                  ),
                  tooltip: '${v.description} → ${v.example}',
                  backgroundColor: _gold.withAlpha(40),
                  side: const BorderSide(color: Colors.transparent),
                  onPressed: () => _insertVariable(v.variable),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Live-Vorschau
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_gold.withAlpha(30), _peach.withAlpha(30)],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _peach.withAlpha(80)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Vorschau (nächste Rechnung):',
                    style: TextStyle(fontSize: 11, color: Color(0xFF8a8a94)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _patternPreview.isEmpty
                        ? '—'
                        : _patternPreview,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _peach,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Variablen-Legende
            _buildVariableLegend(),
            const SizedBox(height: 16),

            // Speichern-Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _patternSaving ? null : _savePattern,
                icon: _patternSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: const Color(0xFF1a0e08)),
                      )
                    : const Icon(Icons.save),
                label:
                    Text(_patternSaving ? 'Speichern…' : 'Format speichern'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVariableLegend() {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text(
        'Alle Variablen',
        style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
      ),
      children: InvoiceNumberGenerator.variables
          .map(
            (v) => Padding(
              padding:
                  const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 130,
                    child: Text(
                      v.variable,
                      style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${v.description}  →  ${v.example}',
                      style: const TextStyle(
                          fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Beide Seiten bekommen Platz: Bei großer Schrift darf der Wert
        // nicht aus dem Bild laufen, und die Beschriftung nicht überdeckt werden.
        Expanded(
          child: Text(label, style: const TextStyle(color: Color(0xFF8a8a94))),
        ),
        Expanded(
          child: Text(value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
