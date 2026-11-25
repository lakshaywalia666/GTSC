import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/design.dart';
import '../ui/desktop_layout.dart';
import '../core/report_save_native.dart'
    if (dart.library.js_interop) '../core/report_save_web.dart';
import 'owner_store.dart';
import 'owner_forms.dart';
import 'owner_settings.dart';

class OwnerScope extends InheritedNotifier<OwnerStore> {
  const OwnerScope({super.key, required OwnerStore store, required super.child})
    : super(notifier: store);
  static OwnerStore of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<OwnerScope>()!.notifier!;
}

class OwnerApp extends StatefulWidget {
  final OwnerStore? store;
  const OwnerApp({super.key, this.store});
  @override
  State<OwnerApp> createState() => _OwnerAppState();
}

class _OwnerAppState extends State<OwnerApp> {
  late final store = widget.store ?? OwnerStore();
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
  Widget build(BuildContext context) => OwnerScope(
    store: store,
    child: MaterialApp(
      title: 'GTSC Studio',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'DMSans',
        scaffoldBackgroundColor: paper,
        colorScheme: ColorScheme.fromSeed(seedColor: forest, surface: paper),
        appBarTheme: const AppBarTheme(
          backgroundColor: paper,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: AnimatedBuilder(
        animation: store,
        builder: (_, _) => store.loading
            ? const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(strokeWidth: 1.5),
                ),
              )
            : store.user == null
            ? const OwnerSignIn()
            : const OwnerShell(),
      ),
    ),
  );
}

class OwnerSignIn extends StatefulWidget {
  const OwnerSignIn({super.key});
  @override
  State<OwnerSignIn> createState() => _OwnerSignInState();
}

class _OwnerSignInState extends State<OwnerSignIn> {
  final email = TextEditingController(),
      password = TextEditingController(),
      code = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> login(bool sample) async {
    setState(() => busy = true);
    try {
      final store = OwnerScope.of(context);
      if (store.challenge != null && !sample) {
        await store.verifyOwner(code.text);
      } else {
        await store.login(
          email: email.text.trim(),
          password: password.text,
          sample: sample,
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = OwnerScope.of(c);
    final wide = MediaQuery.sizeOf(c).width >= 900;
    return Scaffold(
      body: SafeArea(
        child: AccessFrame(
          mobileMaxWidth: 470,
          title: 'A considered store.\nIn your hands.',
          copy: 'A dedicated space to manage the collection, issue reports and care for every order.',
          label: 'The owner studio',
          child: ListView(
            shrinkWrap: wide,
            physics: wide ? const NeverScrollableScrollPhysics() : null,
            padding: const EdgeInsets.all(30),
            children: [
              if (!wide) ...[
                const SizedBox(height: 35),
                const Icon(Icons.diamond_outlined, size: 42, color: gold),
                const SizedBox(height: 25),
                eyebrow('GTSC · Owner studio'),
                const SizedBox(height: 20),
                Text('A considered store.\nIn your hands.', style: display(43)),
                const SizedBox(height: 22),
                const Text(
                  'Manage the collection, issue reports, verify receipts and send every order on its way.',
                  style: TextStyle(color: muted, height: 1.8, fontSize: 12),
                ),
                const SizedBox(height: 30),
              ] else ...[
                eyebrow('GTSC · Owner studio'),
                const SizedBox(height: 20),
                Text(
                  s.challenge == null ? 'Welcome back.' : 'Check your email.',
                  style: display(36),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your store, securely in your hands.',
                  style: TextStyle(fontSize: 13, color: muted, height: 1.7),
                ),
                const SizedBox(height: 28),
              ],
              if (s.challenge == null) ...[
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: field('Owner email'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: password,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: field('Owner password'),
                ),
                const SizedBox(height: 22),
              ] else ...[
                const Text(
                  'Check your owner email for a six-digit code.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.8),
                ),
                const SizedBox(height: 17),
                if (s.previewCode != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 15),
                    child: Text(
                      'LOCAL DEMO CODE: ${s.previewCode}',
                      style: const TextStyle(
                        color: forest,
                        fontSize: 16,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                TextField(
                  controller: code,
                  decoration: field('Owner email verification code'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              PrimaryButton(
                s.challenge == null
                    ? 'Continue securely'
                    : 'Verify & open my studio',
                busy: busy,
                onPressed: () => login(false),
              ),
              if (s.challenge != null)
                TextButton(
                  onPressed: () {
                    s.resetChallenge();
                    password.clear();
                    code.clear();
                    setState(() => error = null);
                  },
                  child: const Text('Use a different sign-in'),
                ),
              if (s.demo) ...[
                const SizedBox(height: 14),
                PrimaryButton(
                  'Explore the owner demo',
                  secondary: true,
                  busy: busy,
                  onPressed: () => login(true),
                ),
                const SizedBox(height: 12),
                const Text(
                  'LOCAL DEMO · SAMPLE DATA · NO REAL PAYMENTS',
                  style: TextStyle(fontSize: 8, color: muted),
                ),
              ],
              if (error != null || s.error != null) ...[
                const SizedBox(height: 20),
                Text(
                  error ?? s.error!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                    height: 1.7,
                  ),
                ),
                TextButton(
                  onPressed: s.initialize,
                  child: const Text('Retry connection'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class OwnerShell extends StatefulWidget {
  const OwnerShell({super.key});
  @override
  State<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends State<OwnerShell> {
  int page = 0;
  String reportQuery = '';
  static const names = ['Overview', 'Products', 'Orders', 'Reports', 'More'];
  static const icons = [
    Icons.space_dashboard_outlined,
    Icons.diamond_outlined,
    Icons.inventory_2_outlined,
    Icons.description_outlined,
    Icons.tune,
  ];
  void open(String kind, [Map<String, dynamic>? row]) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => OwnerEditor(kind: kind, row: row),
    ),
  );
  @override
  Widget build(BuildContext c) {
    final s = OwnerScope.of(c);
    final wide = MediaQuery.sizeOf(c).width >= 900;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: wide ? 76 : null,
        titleSpacing: wide ? 28 : null,
        bottom: wide
            ? const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1, color: line),
              )
            : null,
        title: const Text(
          'GTSC  /  STUDIO',
          style: TextStyle(letterSpacing: 3, fontSize: 19),
        ),
        actions: [
          if (wide)
            const Padding(
              padding: EdgeInsets.only(right: 24),
              child: Center(
                child: Text(
                  'OWNER WORKSPACE',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1.8,
                    color: muted,
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Refresh studio',
            onPressed: () async {
              try {
                await s.refresh();
              } catch (e) {
                if (c.mounted) notice(c, e.toString());
              }
            },
            icon: const Icon(Icons.refresh, size: 21),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              try {
                await s.logout();
              } catch (e) {
                if (c.mounted) notice(c, e.toString());
              }
            },
            icon: const Icon(Icons.logout, size: 21),
          ),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            Container(
              width: 220,
              decoration: const BoxDecoration(
                border: Border(right: BorderSide(color: line)),
              ),
              child: NavigationRail(
                extended: true,
                minExtendedWidth: 218,
                backgroundColor: paper,
                indicatorColor: const Color(0xffe5eadf),
                selectedIndex: page,
                onDestinationSelected: (i) => setState(() => page = i),
                leading: const Padding(
                  padding: EdgeInsets.fromLTRB(24, 32, 24, 24),
                  child: Text(
                    'MANAGE YOUR STORE',
                    style: TextStyle(
                      fontSize: 9,
                      letterSpacing: 1.3,
                      color: muted,
                    ),
                  ),
                ),
                destinations: List.generate(
                  5,
                  (i) => NavigationRailDestination(
                    icon: Icon(icons[i], size: 22),
                    label: Text(names[i], style: const TextStyle(fontSize: 13)),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Column(
              children: [
                if (s.demo)
                  Container(
                    width: double.infinity,
                    color: const Color(0xffeae8de),
                    padding: const EdgeInsets.all(6),
                    child: const Text(
                      'LOCAL OWNER DEMO · CHANGES SAVE TO THE DEMO STORE',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 8,
                        letterSpacing: 1,
                        color: muted,
                      ),
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1050),
                      child: RefreshIndicator(
                        onRefresh: s.refresh,
                        child: ListView(
                          padding: EdgeInsets.all(wide ? 34 : 24),
                          children: [
                            eyebrow('The working collection'),
                            const SizedBox(height: 18),
                            Text(
                              page == 0
                                  ? 'Good things, thoughtfully managed.'
                                  : names[page],
                              style: display(wide ? 45 : 37),
                            ),
                            const SizedBox(height: 25),
                            ...content(s),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: page == 1 || page == 3
          ? FloatingActionButton.extended(
              onPressed: () => open(page == 1 ? 'products' : 'reports'),
              backgroundColor: forest,
              foregroundColor: paper,
              icon: const Icon(Icons.add),
              label: Text(page == 1 ? 'Add product' : 'Build report'),
            )
          : null,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: page,
              onDestinationSelected: (i) => setState(() => page = i),
              destinations: List.generate(
                5,
                (i) => NavigationDestination(
                  icon: Icon(icons[i]),
                  label: names[i],
                ),
              ),
            ),
    );
  }

  List<Widget> content(OwnerStore s) {
    if (page == 0) {
      return [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            metric(
              'Payment reviews',
              s.dashboard['payment_reviews'],
              () => setState(() => page = 2),
            ),
            metric(
              'Ready to fulfil',
              s.dashboard['orders_to_pack'],
              () => setState(() => page = 2),
            ),
            metric(
              'Products',
              s.dashboard['products'],
              () => setState(() => page = 1),
            ),
            metric(
              'Draft reports',
              s.dashboard['draft_reports'],
              () => setState(() => page = 3),
            ),
          ],
        ),
        const SizedBox(height: 26),
        PrimaryButton(
          'Add a piece from the gallery',
          onPressed: () => open('products'),
        ),
        const SizedBox(height: 13),
        PrimaryButton(
          'Build a gemstone report',
          secondary: true,
          onPressed: () => open('reports'),
        ),
        const SizedBox(height: 22),
        const Text(
          'Payments need a bank check before confirmation. Tracking links are entered by your team.',
          style: TextStyle(color: muted, fontSize: 12, height: 1.8),
        ),
        const SizedBox(height: 20),
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OwnerSettingsScreen()),
          ),
          child: const Text('UPI, email & delivery settings ↗'),
        ),
      ];
    }
    if (page == 1) {
      return [
        ...s.products.map(
          (p) => card(
            title: p['name'],
            subtitle:
                '${p['category']} · ${rupees(p['price_paise'])} · ${p['stock']} available',
            tag: p['published'] == true ? 'PUBLISHED' : 'DRAFT',
            action: () => open('products', p),
          ),
        ),
        const SizedBox(height: 90),
      ];
    }
    if (page == 3) {
      if (MediaQuery.sizeOf(context).width >= 900) {
        final query = reportQuery.trim().toLowerCase();
        final reports = s.reports
            .where(
              (r) =>
                  query.isEmpty ||
                  '${r['number']} ${r['variety']} ${r['status']}'
                      .toLowerCase()
                      .contains(query),
            )
            .toList();
        return [
          Row(
            children: [
              Text(
                '${reports.length} reports',
                style: const TextStyle(fontSize: 14, color: muted),
              ),
              const Spacer(),
              SizedBox(
                width: 290,
                child: TextField(
                  decoration: field(
                    'Find a report',
                    hint: 'Number, gemstone or status',
                  ),
                  onChanged: (value) => setState(() => reportQuery = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xfffffefa),
              border: Border.all(color: line),
            ),
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          'REPORT / GEMSTONE',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1,
                            color: muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'STATUS',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1,
                            color: muted,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 180,
                        child: Text(
                          'ACTIONS',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1,
                            color: muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: line),
                for (final r in reports) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r['variety']}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${r['number']}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              color: r['status'] == 'active'
                                  ? const Color(0xffe9eee1)
                                  : tile,
                              child: Text(
                                '${r['status']}'.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 9,
                                  letterSpacing: .5,
                                  color: forest,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 180,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (r['status'] == 'draft')
                                IconButton(
                                  tooltip: 'Edit draft',
                                  onPressed: () => open('reports', r),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 19,
                                  ),
                                ),
                              IconButton(
                                tooltip: 'Preview PDF',
                                onPressed: () async {
                                  try {
                                    await savePdf(
                                      await s.reportPreview(r['id']),
                                      '${r['number']}.pdf',
                                    );
                                  } catch (e) {
                                    if (mounted) notice(context, e.toString());
                                  }
                                },
                                icon: const Icon(
                                  Icons.file_download_outlined,
                                  size: 19,
                                ),
                              ),
                              if (r['status'] == 'draft')
                                IconButton(
                                  tooltip: 'Review & issue',
                                  onPressed: () => reviewReport(s, r, false),
                                  icon: const Icon(
                                    Icons.verified_outlined,
                                    size: 19,
                                  ),
                                ),
                              if (r['status'] == 'active')
                                IconButton(
                                  tooltip: 'Revoke',
                                  onPressed: () => reviewReport(s, r, true),
                                  icon: const Icon(
                                    Icons.block_outlined,
                                    size: 19,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: line),
                ],
                if (reports.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Text(
                      'No reports match your search.',
                      style: TextStyle(color: muted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 90),
        ];
      }
      return [
        ...s.reports.map(
          (r) => Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(19),
            decoration: BoxDecoration(
              border: Border.all(color: line),
              color: Colors.white,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r['status'].toString().toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9,
                    color: gold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 9),
                Text(r['variety'], style: display(27)),
                const SizedBox(height: 8),
                Text(
                  r['number'],
                  style: const TextStyle(fontSize: 11, color: muted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    if (r['status'] == 'draft')
                      TextButton(
                        onPressed: () => open('reports', r),
                        child: const Text('Edit draft'),
                      ),
                    TextButton(
                      onPressed: () async {
                        try {
                          await savePdf(
                            await s.reportPreview(r['id']),
                            '${r['number']}.pdf',
                          );
                        } catch (e) {
                          if (mounted) notice(context, e.toString());
                        }
                      },
                      child: const Text('Preview PDF'),
                    ),
                    if (r['status'] == 'draft')
                      TextButton(
                        onPressed: () => reviewReport(s, r, false),
                        child: const Text('Review & issue'),
                      ),
                    if (r['status'] == 'active')
                      TextButton(
                        onPressed: () => reviewReport(s, r, true),
                        child: const Text('Revoke'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 90),
      ];
    }
    if (page == 2) {
      return [
        Text('Receipts to check', style: display(29)),
        const SizedBox(height: 15),
        if (!s.payments.any((p) => p['status'] == 'pending'))
          const Text(
            'No receipts are waiting for a bank check.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ...s.payments
            .where((p) => p['status'] == 'pending')
            .map(
              (p) => card(
                title: p['order']['number'],
                subtitle:
                    '${rupees(p['expected_paise'])} · UPI reference ${p['reference']}',
                tag: 'AWAITING BANK CHECK',
                action: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PaymentReviewScreen(payment: p),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 25),
        Text('Orders & delivery', style: display(29)),
        const SizedBox(height: 15),
        ...s.orders.map(
          (o) => card(
            title: o['number'],
            subtitle: '${o['address']['name']} · ${rupees(o['total_paise'])}',
            tag: o['status'].toString().replaceAll('_', ' ').toUpperCase(),
            action: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => TrackingScreen(order: o)),
            ),
          ),
        ),
      ];
    }
    return [
      card(
        title: 'UPI, email & delivery',
        subtitle: 'Update business settings without an app rebuild.',
        action: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const OwnerSettingsScreen()),
        ),
      ),
      card(
        title: 'Categories',
        subtitle: 'Organise the collection and control visibility.',
        action: () => showManager(s, 'categories'),
      ),
      card(
        title: 'Coupons & vouchers',
        subtitle: 'Create percentage offers or fixed-value codes.',
        action: () => showManager(s, 'coupons'),
      ),
    ];
  }

  Widget metric(String title, dynamic value, VoidCallback tap) => SizedBox(
    width: 220,
    child: InkWell(
      onTap: tap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${value ?? 0}', style: display(42)),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontSize: 11, color: muted)),
          ],
        ),
      ),
    ),
  );
  Widget card({
    required String title,
    required String subtitle,
    String? tag,
    required VoidCallback action,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: line),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      onTap: action,
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          '${tag == null ? '' : '$tag\n'}$subtitle',
          style: const TextStyle(color: muted, fontSize: 11, height: 1.8),
        ),
      ),
      trailing: const Icon(Icons.north_east, size: 18),
    ),
  );
  void showManager(OwnerStore s, String kind) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: Text(
            kind == 'categories' ? 'Categories' : 'Coupons & vouchers',
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            PrimaryButton(
              kind == 'categories' ? 'Add category' : 'Create coupon',
              onPressed: () => open(kind),
            ),
            const SizedBox(height: 25),
            AnimatedBuilder(
              animation: s,
              builder: (_, _) => Column(
                children: (kind == 'categories' ? s.categories : s.coupons)
                    .map(
                      (r) => card(
                        title: (r['name'] ?? r['code']).toString(),
                        subtitle: kind == 'categories'
                            ? (r['active'] == true ? 'Visible' : 'Hidden')
                            : '${r['type'] == 'percent' ? '${r['value']}%' : rupees(r['value'])} · ${r['active'] == true ? 'Active' : 'Disabled'}',
                        action: () => open(kind, r),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Future<void> reviewReport(
    OwnerStore s,
    Map<String, dynamic> report,
    bool revoke,
  ) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(revoke ? 'Revoke this report?' : 'Issue this report?'),
        content: Text(
          revoke
              ? 'Public verification will show this report as revoked and remove its download.'
              : 'Confirm that the gemstone details, date and photograph have been checked. Issued report details are locked. ${s.demo ? 'The PDF will carry a demonstration watermark.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep reviewing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(revoke ? 'Revoke report' : 'Issue report'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await s.request(
        '/reports/${report['id']}/${revoke ? 'status' : 'issue'}',
        body: revoke ? {'status': 'revoked'} : {'reviewed': true},
      );
      await s.refresh();
      if (mounted) {
        notice(
          context,
          revoke
              ? 'Report revoked.'
              : 'Report issued and available for public verification.',
        );
      }
    } catch (e) {
      if (mounted) notice(context, e.toString());
    }
  }
}
