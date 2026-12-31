import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/guided_test_service.dart';
import '../services/home_widget_service.dart';
import '../services/opened_document_service.dart';
import '../services/personalization_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/feedback_actions.dart';
import 'screen_builders.dart';
import 'screens.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver
    implements ScreenHost {
  /// Welcher Bildschirm gerade offen ist – als Schlüssel, nicht als
  /// Nummer: Die Leiste ist frei belegbar, und eine Nummer zeigte nach dem
  /// Umsortieren auf etwas anderes.
  String _offen = ScreenRegistry.start;

  static const Color _peach = Color(0xFFfda085);
  static const Color _gold  = Color(0xFFf6d365);

  /// Status-Filter für die Rechnungsliste, wenn sie über eine Dashboard-Kachel
  /// geöffnet wird ('all' | 'draft' | 'sent' | 'paid').
  String _invoiceFilter = 'all';

  @override
  String get invoiceFilter => _invoiceFilter;

  /// Zu einem Bildschirm gehen.
  ///
  /// Steht er in der Leiste, wird umgeschaltet. Steht er dort nicht, wird
  /// er geöffnet – sonst führte eine Kachel auf dem Startbildschirm ins
  /// Leere, bloß weil der Imker den Reiter aus der Leiste genommen hat.
  @override
  void goToScreen(String key, {String? invoiceStatusFilter}) {
    final leiste = ScreenPlaces.bar;
    if (invoiceStatusFilter != null) _invoiceFilter = invoiceStatusFilter;
    if (leiste.contains(key)) {
      setState(() => _offen = key);
      FeedbackService.logUserAction('Tab gewechselt (Dashboard)',
          context: {'bildschirm': key, 'filter': ?invoiceStatusFilter});
      return;
    }
    final bildschirm = ScreenBuilders.build(key, this);
    if (bildschirm == null) return;
    FeedbackService.logUserAction('Bildschirm geöffnet (Dashboard)',
        context: {'bildschirm': key});
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => bildschirm));
  }

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('MainNavigation');
    WidgetsBinding.instance.addObserver(this);
    // Das Band des geführten Durchgangs liegt außerhalb jedes
    // Bildschirms und käme sonst nirgendwo hin. Hier hat es den, der
    // Reiter umschalten und Bildschirme öffnen kann.
    GuidedTestService.instance.setHost(this);
    // Kam der Start von einem Schnellknopf auf dem Startbildschirm, wartet
    // dort ein Tipp. Erst nach dem ersten Bild, damit der Navigator steht.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widgetTipp();
      _geoeffneteDatei();
    });
  }

  @override
  void dispose() {
    GuidedTestService.instance.removeHost(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lief die App schon, kommt sie vom Schnellknopf nur nach vorn – ohne
    // diese Stelle bliebe der Tipp liegen.
    if (state == AppLifecycleState.resumed) {
      _widgetTipp();
      // Dasselbe für eine Datei aus „Öffnen mit": Lief die App schon,
      // kommt sie nur nach vorn, und die Datei bliebe sonst liegen.
      _geoeffneteDatei();
    }
  }

  /// Wird gerade eine von außen angetippte Datei behandelt?
  bool _dateiLaeuft = false;

  /// Eine Datei einlösen, die der Imker außerhalb von BeeBrain angetippt
  /// hat.
  ///
  /// Eingespielt wird hier nichts: Die Datei geht auf den Bildschirm, der
  /// zu ihr gehört, und dort entscheidet der Imker — bei einer Sicherung
  /// nach derselben Rückfrage wie sonst auch.
  Future<void> _geoeffneteDatei() async {
    if (_dateiLaeuft) return;
    const dienst = OpenedDocumentService();
    final datei = await dienst.take();
    if (datei == null || !mounted) return;
    final text = await dienst.readText(datei);
    if (!mounted) return;
    if (text == null) {
      _sagen('„${datei.name}" war nicht lesbar.');
      return;
    }
    _dateiLaeuft = true;
    try {
      switch (OpenedDocumentService.kindOf(text)) {
        case OpenedKind.backup:
          FeedbackService.logUserAction('Sicherung von außen geöffnet');
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BackupScreen(startText: text)));
        case OpenedKind.template:
          FeedbackService.logUserAction('Vorlage von außen geöffnet');
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ImportScreen(startText: text)));
        case OpenedKind.unknown:
          // Kein Bildschirm: Keiner von beiden könnte etwas damit
          // anfangen, und einer, der nur eine Fehlermeldung zeigt, ist
          // ein Umweg.
          _sagen('„${datei.name}" ist weder eine BeeBrain-Sicherung noch '
              'eine Vorlage aus dem Rechnungsgenerator.');
      }
    } finally {
      _dateiLaeuft = false;
    }
  }

  void _sagen(String satz) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(satz)));
  }

  /// Läuft gerade eine Schnellrechnung aus dem Widget?
  ///
  /// Sonst legte ein zweiter Tipp eine zweite Schnellrechnung über die
  /// erste, und man müsste zweimal zurück.
  bool _tippLaeuft = false;

  /// Einen wartenden Tipp vom Startbildschirm einlösen.
  ///
  /// Angelegt wird dabei nichts: Die Schnellrechnung geht mit Kunde und
  /// Posten schon darauf auf, und der Imker legt sie dort an.
  Future<void> _widgetTipp() async {
    if (_tippLaeuft) return;
    final tipp = await HomeWidgetService.takeTap();
    if (tipp == null || !mounted) return;
    FeedbackService.logUserAction('Schnellknopf im Widget');
    _tippLaeuft = true;
    try {
      await _schnellrechnung(
        startCustomerId: tipp.customerId,
        startItemKey: tipp.itemKey,
        startQuantity: tipp.quantity,
      );
    } finally {
      _tippLaeuft = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Die Leiste kann sich ändern, während die App läuft – auf „Wo was
    // steht", der selbst über dieser Leiste liegt.
    return ValueListenableBuilder<int>(
      valueListenable: PersonalizationService.revision,
      builder: (context, _, _) => _geruest(context, ScreenPlaces.bar),
    );
  }

  Widget _geruest(BuildContext context, List<String> leiste) {
    // Der zuletzt offene Bildschirm kann aus der Leiste genommen worden
    // sein. Dann ist der Start der Platz, an dem man sicher landet.
    final offen = leiste.contains(_offen) ? _offen : ScreenRegistry.start;
    final inhalt = ScreenBuilders.build(offen, this);

    return Scaffold(
      appBar: AppBar(
        title: Text(ScreenPlaces.labelOf(offen)),
        actions: const [FeedbackActions()],
      ),
      body: inhalt,
      // Der Knopf „Neu" gehört zu den Rechnungen. Die Völker haben einen
      // eigenen.
      floatingActionButton:
          offen == ScreenRegistry.invoices ? _buildFab(context) : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(
              fontSize: 10,
              height: 1.0,
              fontWeight: FontWeight.w500,
            ),
          ),
          // Beschriftungen einzeilig halten
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
        child: NavigationBar(
          selectedIndex: leiste.indexOf(offen),
          indicatorColor: _peach.withAlpha(51), // 20% per design system
          onDestinationSelected: (int index) {
            final gewaehlt = leiste[index];
            setState(() {
              _offen = gewaehlt;
              // Direkt über die Leiste: ungefilterte Liste der Rechnungen
              // zeigen, damit der Filter einer Startkachel nicht hängen
              // bleibt.
              _invoiceFilter = 'all';
            });
            FeedbackService.logScreenLoad(ScreenPlaces.labelOf(gewaehlt));
            FeedbackService.logUserAction('Tab gewechselt',
                context: {'bildschirm': gewaehlt});
          },
          destinations: [
            for (final schluessel in leiste)
              NavigationDestination(
                icon: Icon(ScreenRegistry.of(schluessel)?.icon ??
                    Icons.circle_outlined),
                selectedIcon: Icon(ScreenRegistry.of(schluessel)?.selectedIcon ??
                    Icons.circle),
                label: ScreenPlaces.barLabelOf(schluessel),
              ),
          ],
        ),
      ),
    );
  }

  void _showCreateChooser(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.bolt_outlined, color: _peach),
              title: const Text('Schnellrechnung'),
              subtitle: const Text(
                'Kunde, die üblichen Posten antippen, fertig',
                style: TextStyle(fontSize: 11, color: Color(0xFF8a8a94)),
              ),
              onTap: () {
                Navigator.pop(ctx);
                FeedbackService.logUserAction('Schnellrechnung (FAB)');
                _schnellrechnung();
              },
            ),
            ListTile(
              leading: const Icon(Icons.receipt_outlined, color: _peach),
              title: const Text('Neue Rechnung'),
              onTap: () {
                Navigator.pop(ctx);
                FeedbackService.logUserAction('Neue Rechnung (FAB)');
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const InvoiceEditScreen(documentType: 'invoice'),
                ));
              },
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined, color: _peach),
              title: const Text('Neues Angebot'),
              onTap: () {
                Navigator.pop(ctx);
                FeedbackService.logUserAction('Neues Angebot (FAB)');
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const InvoiceEditScreen(documentType: 'quote'),
                ));
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.shopping_basket_outlined, color: _peach),
              title: const Text('Neue Bestellung'),
              // Der Merkzettel, nicht der Rechnungs-Editor: Kunde, Sorte,
              // Menge, Termin. Die alten Bestell-Belege bleiben über die
              // Belegliste erreichbar.
              onTap: () {
                Navigator.pop(ctx);
                FeedbackService.logUserAction('Neue Bestellung (FAB)');
                _neueBestellung();
              },
            ),
            ListTile(
              leading: const Icon(Icons.mail_outline, color: _peach),
              title: const Text('Neuer Brief'),
              onTap: () {
                Navigator.pop(ctx);
                FeedbackService.logUserAction('Neuer Brief (FAB)');
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const LetterEditScreen(),
                ));
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// Die Schnellrechnung – und danach die Nachricht, dass sie steht.
  ///
  /// Der Beleg wird nicht gleich geöffnet: Am Hoftor ist er mit der
  /// Barzahlung fertig, und wer ihn doch braucht, hat den Knopf in der
  /// Nachricht.
  Future<void> _schnellrechnung({
    String? startCustomerId,
    String? startItemKey,
    double? startQuantity,
  }) async {
    final navigator = Navigator.of(context);
    final beleg = await navigator.push<InvoiceModel>(
      MaterialPageRoute(
        builder: (_) => QuickInvoiceScreen(
          startCustomerId: startCustomerId,
          startItemKey: startItemKey,
          startQuantity: startQuantity,
        ),
      ),
    );
    if (beleg == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✓ Rechnung ${beleg.invoiceNumber} · '
            '${AppUtils.formatCurrency(beleg.total)}'),
        action: SnackBarAction(
          label: 'Öffnen',
          onPressed: () => navigator.push(
            MaterialPageRoute(
              builder: (_) => InvoiceEditScreen(invoiceId: beleg.id),
            ),
          ),
        ),
      ),
    );
  }

  /// Eine Bestellung aufschreiben – und danach in die Liste, in der sie
  /// steht.
  ///
  /// Der Plus-Knopf hängt am Rechnungen-Tab. Ohne diesen Weg landet man nach
  /// dem Speichern wieder auf der Rechnungsliste, in der ein Merkzettel
  /// nichts zu suchen hat: Es sieht aus, als wäre nichts gespeichert worden,
  /// und man schreibt dieselbe Bestellung ein zweites Mal auf.
  Future<void> _neueBestellung() async {
    final navigator = Navigator.of(context);
    final angelegt = await navigator.push<OrderModel>(
      MaterialPageRoute(builder: (_) => const OrderEditScreen()),
    );
    // Abgebrochen heißt abgebrochen: dann bleibt man, wo man war.
    if (angelegt == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✓ Bestellung gespeichert')),
    );
    await navigator.push(
      MaterialPageRoute(builder: (_) => const OrdersScreen()),
    );
  }

  Widget _buildFab(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_gold, _peach],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _peach.withAlpha(89), // 35% per design system
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: FloatingActionButton.extended(
        backgroundColor: Colors.transparent,
        elevation: 0,
        highlightElevation: 0,
        onPressed: () => _showCreateChooser(context),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Neu',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
