import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/home_widget_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/feedback_actions.dart';
import 'screens.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({Key? key}) : super(key: key);

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  static const Color _peach = Color(0xFFfda085);
  static const Color _gold  = Color(0xFFf6d365);

  static const List<String> _titles = [
    'Dashboard',
    'Völker',
    'Rechnungen',
    'Kunden',
    'Artikel',
    'Vorlagen',
    'Briefe',
    'Statistiken',
    'Einstellungen',
  ];

  /// Status-Filter für die Rechnungsliste, wenn sie über eine Dashboard-Kachel
  /// geöffnet wird ('all' | 'draft' | 'sent' | 'paid').
  String _invoiceFilter = 'all';

  void _goToTab(int index, {String? invoiceStatusFilter}) {
    setState(() {
      _selectedIndex = index;
      if (invoiceStatusFilter != null) _invoiceFilter = invoiceStatusFilter;
    });
    FeedbackService.logUserAction('Tab gewechselt (Dashboard)',
        context: {
          'tab': index.toString(),
          'filter': ?invoiceStatusFilter,
        });
  }

  List<Widget> get _screens => [
        DashboardScreen(onNavigate: _goToTab),
        const BeeYearScreen(),
        InvoiceListScreen(
          // Der Key erzwingt einen frischen State, wenn das Dashboard einen
          // anderen Filter anfordert.
          key: ValueKey('invoices-$_invoiceFilter'),
          initialFilter: _invoiceFilter,
        ),
        const AddressBookScreen(),
        const ArticlesScreen(),
        const TemplatesScreen(),
        const LetterListScreen(),
        const StatisticsScreen(),
        const SettingsScreen(),
      ];

  late final List<NavigationDestination> _destinations = const [
    NavigationDestination(
      icon: Icon(Icons.dashboard_outlined),
      selectedIcon: Icon(Icons.dashboard),
      label: 'Start',
    ),
    NavigationDestination(
      icon: Icon(Icons.hive_outlined),
      selectedIcon: Icon(Icons.hive),
      label: 'Völker',
    ),
    NavigationDestination(
      icon: Icon(Icons.receipt_outlined),
      selectedIcon: Icon(Icons.receipt),
      label: 'Rechng.',
    ),
    NavigationDestination(
      icon: Icon(Icons.contacts_outlined),
      selectedIcon: Icon(Icons.contacts),
      label: 'Kunden',
    ),
    NavigationDestination(
      icon: Icon(Icons.shopping_bag_outlined),
      selectedIcon: Icon(Icons.shopping_bag),
      label: 'Artikel',
    ),
    NavigationDestination(
      icon: Icon(Icons.design_services_outlined),
      selectedIcon: Icon(Icons.design_services),
      label: 'Vorlagen',
    ),
    NavigationDestination(
      icon: Icon(Icons.mail_outline),
      selectedIcon: Icon(Icons.mail),
      label: 'Briefe',
    ),
    NavigationDestination(
      icon: Icon(Icons.bar_chart_outlined),
      selectedIcon: Icon(Icons.bar_chart),
      label: 'Stats',
    ),
    NavigationDestination(
      icon: Icon(Icons.settings_outlined),
      selectedIcon: Icon(Icons.settings),
      label: 'Mehr',
    ),
  ];

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('MainNavigation');
    WidgetsBinding.instance.addObserver(this);
    // Kam der Start von einem Schnellknopf auf dem Startbildschirm, wartet
    // dort ein Tipp. Erst nach dem ersten Bild, damit der Navigator steht.
    WidgetsBinding.instance.addPostFrameCallback((_) => _widgetTipp());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lief die App schon, kommt sie vom Schnellknopf nur nach vorn – ohne
    // diese Stelle bliebe der Tipp liegen.
    if (state == AppLifecycleState.resumed) _widgetTipp();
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: const [FeedbackActions()],
      ),
      body: _screens[_selectedIndex],
      // FAB nur auf Rechnungen-Tab (Index 2). Völker (Index 1) hat eigenen FAB.
      floatingActionButton: _selectedIndex == 2 ? _buildFab(context) : null,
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
          // Labels einzeilig halten
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          indicatorColor: _peach.withAlpha(51), // 20% per design system
          onDestinationSelected: (int index) {
            setState(() {
              _selectedIndex = index;
              // Direkt über die Navigationsleiste: ungefilterte Liste der
              // Rechnungen zeigen, damit der Filter einer Dashboard-Kachel
              // nicht hängen bleibt.
              _invoiceFilter = 'all';
            });
            FeedbackService.logScreenLoad(_titles[index]);
            FeedbackService.logUserAction('Tab gewechselt',
                context: {'tab': index.toString()});
          },
          destinations: _destinations,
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
