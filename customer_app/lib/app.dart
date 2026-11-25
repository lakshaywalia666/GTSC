import 'package:flutter/material.dart';

import 'core/store.dart';
import 'core/scope.dart';
import 'screens/auth.dart';
import 'screens/shop.dart';
import 'screens/library.dart';
import 'ui/design.dart';

class GtscApp extends StatefulWidget {
  final Store? store;
  const GtscApp({super.key, this.store});
  @override
  State<GtscApp> createState() => _GtscAppState();
}

class _GtscAppState extends State<GtscApp> {
  late final Store store = widget.store ?? Store();
  @override
  void initState() {
    super.initState();
    store.initialize();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    store: store,
    child: MaterialApp(
      title: 'GTSC — Naturally extraordinary',
      debugShowCheckedModeBanner: false,
      initialRoute:
          Uri.base.queryParameters.containsKey('id') ||
              Uri.base.path == '/verify'
          ? '/verify'
          : '/',
      routes: {
        '/verify': (_) => VerifyScreen(initial: Uri.base.queryParameters['id']),
      },
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: paper,
        fontFamily: 'DMSans',
        colorScheme: ColorScheme.fromSeed(
          seedColor: forest,
          surface: paper,
          primary: forest,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: paper,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          foregroundColor: ink,
        ),
        dividerColor: line,
        splashFactory: InkSparkle.splashFactory,
      ),
      home: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          if (store.loading) {
            return const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
              ),
            );
          }
          if (store.error != null) {
            return Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: QuietEmpty(
                      title: 'A moment of patience.',
                      copy: store.error!,
                      action: 'Try again',
                      onPressed: store.initialize,
                    ),
                  ),
                ),
              ),
            );
          }
          if (store.user == null && !store.browsing) {
            return const WelcomeScreen();
          }
          if (store.user != null &&
              (store.user!['name'] ?? '').toString().trim().isEmpty) {
            return const ProfileSetup();
          }
          return const CustomerShell();
        },
      ),
    ),
  );
}

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});
  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int selected = 0;
  bool initialized = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!initialized) {
      initialized = true;
      final store = StoreScope.of(context);
      selected = store.destination;
      final report = store.resumeReport;
      if (report != null && store.user != null) {
        store.resumeReport = null;
        if (!store.reports.any((r) => r['number'] == report)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddReportScreen(initial: report),
                ),
              );
            }
          });
        }
      }
      if (store.resumeBag) {
        store.resumeBag = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BagScreen()),
            );
          }
        });
      }
    }
  }

  void select(int i) => setState(() => selected = i);
  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    const labels = ['Discover', 'Shop', 'Reports', 'Orders', 'Account'];
    final pages = <Widget>[
      DiscoverScreen(onShop: () => select(1), onReports: () => select(2)),
      const ShopScreen(),
      const ReportsScreen(),
      const OrdersScreen(),
      AccountScreen(onOrders: () => select(3), onReports: () => select(2)),
    ];
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: wide ? 80 : null,
        titleSpacing: wide ? 48 : null,
        bottom: wide
            ? const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1),
              )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.diamond_outlined, size: 27),
            const SizedBox(width: 10),
            const Text(
              'GTSC',
              style: TextStyle(
                fontSize: 24,
                letterSpacing: 4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          if (wide)
            ...List.generate(
              5,
              (i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: selected == i
                        ? const Color(0xffe9eee5)
                        : Colors.transparent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 17,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  onPressed: () => select(i),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      color: selected == i ? forest : muted,
                      fontWeight: selected == i
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Verify report',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VerifyScreen()),
            ),
            icon: const Icon(Icons.fact_check_outlined, size: 22),
          ),
          IconButton(
            tooltip: 'Shopping bag',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BagScreen()),
            ),
            icon: Badge(
              isLabelVisible: store.bagCount > 0,
              label: Text('${store.bagCount}'),
              backgroundColor: forest,
              child: const Icon(Icons.shopping_bag_outlined, size: 23),
            ),
          ),
          SizedBox(width: wide ? 38 : 9),
        ],
      ),
      body: Column(
        children: [
          if (store.preview)
            Container(
              width: double.infinity,
              color: const Color(0xffeaece4),
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: const Text(
                'LOCAL PREVIEW · SAMPLE COLLECTION',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 7, letterSpacing: 1.3, color: muted),
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOut,
              child: KeyedSubtree(
                key: ValueKey(selected),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: selected == 0 || selected == 1
                          ? (wide ? 1280 : 1160)
                          : (wide ? 1100 : 880),
                    ),
                    child: pages[selected],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : SafeArea(
              top: false,
              child: Container(
                decoration: const BoxDecoration(
                  color: paper,
                  border: Border(top: BorderSide(color: line)),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: List.generate(5, (i) {
                    const labels = [
                      'Discover',
                      'Shop',
                      'Reports',
                      'Orders',
                      'Account',
                    ];
                    const symbols = [
                      Icons.home_outlined,
                      Icons.grid_view_outlined,
                      Icons.description_outlined,
                      Icons.inventory_2_outlined,
                      Icons.person_outline,
                    ];
                    return Expanded(
                      child: Semantics(
                        selected: selected == i,
                        child: InkWell(
                          onTap: () => select(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  symbols[i],
                                  size: 22,
                                  color: selected == i ? forest : muted,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  labels[i],
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: selected == i ? forest : muted,
                                    fontWeight: selected == i
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
    );
  }
}
