import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/scope.dart';
import '../core/report_download.dart';
import '../core/store.dart' show apiBase;
import '../ui/design.dart';
import 'shop.dart';
import 'upi_payment.dart';

class ReportCard extends StatelessWidget {
  final Map<String, dynamic> report;
  const ReportCard(this.report, {super.key});
  @override
  Widget build(BuildContext context) {
    final r = report;
    return Container(
      margin: const EdgeInsets.only(bottom: 17),
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        color: const Color(0xfffffefa),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Icon(Icons.description_outlined, size: 23, color: gold),
              Container(
                color: r['status'] == 'active'
                    ? const Color(0xffe9eee1)
                    : const Color(0xfff5e4df),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  (r['status'] ?? 'unknown').toString().toUpperCase(),
                  style: TextStyle(
                    fontSize: 8,
                    letterSpacing: 1,
                    color: r['status'] == 'active' ? forest : Colors.red,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 19),
          Text('${r['variety']}', style: display(30)),
          const SizedBox(height: 9),
          Text(
            '${r['number']}',
            style: const TextStyle(
              fontSize: 10,
              color: muted,
              letterSpacing: .5,
            ),
          ),
          if (r['status'] == 'active' && r['photo_url'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: GemReportPhoto(
                path: r['photo_url'],
                number: '${r['number']}',
              ),
            ),
          const SizedBox(height: 23),
          Wrap(
            spacing: 15,
            runSpacing: 18,
            children: [
              for (final e in {
                'Species': r['species'],
                'Weight': r['weight'],
                'Colour': r['color'],
                'Cut': r['cut'],
                'Dimensions': r['dimensions'],
                'Issued': reportDateLabel(r['issued_at']),
              }.entries)
                if (e.value != null && e.value.toString().isNotEmpty)
                  SizedBox(
                    width: 125,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.key.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 8,
                            letterSpacing: 1,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${e.value}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
          if (r['comments'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Text(
                '${r['comments']}',
                style: const TextStyle(fontSize: 10, color: muted, height: 1.8),
              ),
            ),
          if (r['status'] == 'revoked')
            const Padding(
              padding: EdgeInsets.only(top: 15),
              child: Text(
                'This report has been revoked. Contact GTSC before relying on it.',
                style: TextStyle(fontSize: 11, color: Colors.red),
              ),
            ),
          if (r['status'] == 'active' &&
              (r['pdf_url'] != null ||
                  r['certificate_url'] != null ||
                  StoreScope.of(context).demo))
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: TextButton(
                onPressed: () async {
                  try {
                    await downloadReport(StoreScope.of(context), r);
                  } catch (e) {
                    if (context.mounted) notice(context, e.toString());
                  }
                },
                child: const Text('Download PDF ↧'),
              ),
            ),
        ],
      ),
    );
  }
}

class GemReportPhoto extends StatefulWidget {
  final String path, number;
  const GemReportPhoto({super.key, required this.path, required this.number});

  @override
  State<GemReportPhoto> createState() => _GemReportPhotoState();
}

class _GemReportPhotoState extends State<GemReportPhoto> {
  int revision = 0;

  @override
  Widget build(BuildContext context) {
    final image = NetworkImage(
      Uri.parse(apiBase).resolve(widget.path).toString(),
    );
    return SizedBox(
      width: double.infinity,
      height: 190,
      child: Image(
        key: ValueKey('${widget.path}:$revision'),
        image: image,
        fit: BoxFit.contain,
        semanticLabel: 'Gemstone photograph for report ${widget.number}',
        loadingBuilder: (_, child, progress) => progress == null
            ? child
            : const Center(child: CircularProgressIndicator(strokeWidth: 1.5)),
        errorBuilder: (_, _, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.image_not_supported_outlined, color: muted),
              const SizedBox(height: 8),
              const Text(
                'The gemstone photo could not load.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
              TextButton(
                onPressed: () async {
                  await image.evict();
                  if (mounted) setState(() => revision++);
                },
                child: const Text('Retry photo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.user == null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          eyebrow('Public verification. Personal collection.'),
          const SizedBox(height: 20),
          Text('Know your stone.', style: display(43)),
          const SizedBox(height: 18),
          const Text(
            'View and download available reports without signing in. Sign in only when you want to add a report to your account.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 25),
          PrimaryButton(
            'Verify a report',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VerifyScreen()),
            ),
          ),
          const SizedBox(height: 15),
          PrimaryButton(
            'Sign in to my collection',
            secondary: true,
            onPressed: () => requireSignIn(context, section: 2),
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: s.refreshAccount,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          eyebrow('Your personal collection'),
          const SizedBox(height: 18),
          Text('Every stone.\nEvery story.', style: display(43)),
          const SizedBox(height: 15),
          const Text(
            'Your GTSC reports, together in one place.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            'Add an existing report',
            secondary: true,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AddReportScreen()),
            ),
          ),
          const SizedBox(height: 20),
          if (s.reports.isEmpty)
            QuietEmpty(
              title: 'Your collection starts here.',
              copy: 'Reports assigned to your account will appear here. You can also request to add a report you own.',
              action: 'Verify a report',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const VerifyScreen()),
              ),
              icon: Icons.description_outlined,
            )
          else
            ...s.reports.map(ReportCard.new),
          if (s.claims.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Under review', style: display(27)),
            const SizedBox(height: 15),
            ...s.claims.map(
              (r) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(border: Border.all(color: line)),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        r['number'],
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    Text(
                      r['status'].toString().toUpperCase(),
                      style: const TextStyle(fontSize: 8, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VerifyScreen()),
            ),
            child: const Text('Verify another report ↗'),
          ),
        ],
      ),
    );
  }
}

class VerifyScreen extends StatefulWidget {
  final String? initial;
  const VerifyScreen({super.key, this.initial});
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  late final number = TextEditingController(text: widget.initial);
  Map<String, dynamic>? result;
  bool busy = false;
  String? error;
  bool checkedInitial = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!checkedInitial &&
        widget.initial != null &&
        widget.initial!.isNotEmpty) {
      checkedInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) verify();
      });
    }
  }

  @override
  void dispose() {
    number.dispose();
    super.dispose();
  }

  Future<void> verify() async {
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final r = await StoreScope.of(context).lookup(number.text);
      if (mounted) setState(() => result = r);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).width >= 900
      ? desktop(context)
      : Scaffold(
          appBar: AppBar(
            title: const Text(
              'Report verification',
              style: TextStyle(fontSize: 14),
            ),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(25),
                children: [
                  eyebrow('Confidence in every facet'),
                  const SizedBox(height: 20),
                  Text('Know your stone.', style: display(43)),
                  const SizedBox(height: 16),
                  const Text(
                    'Enter the number printed on your GTSC certificate, or scan its QR code.',
                    style: TextStyle(fontSize: 12, color: muted, height: 1.8),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: number,
                    maxLength: 50,
                    decoration: field('Report number'),
                    textCapitalization: TextCapitalization.characters,
                    onSubmitted: (_) => verify(),
                  ),
                  const SizedBox(height: 10),
                  PrimaryButton('Verify report', busy: busy, onPressed: verify),
                  const SizedBox(height: 13),
                  PrimaryButton(
                    'Scan a GTSC QR code',
                    secondary: true,
                    onPressed: () async {
                      final value = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(builder: (_) => const ScanScreen()),
                      );
                      if (value != null && mounted) {
                        number.text = value;
                        verify();
                      }
                    },
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 24),
                  if (result != null) ...[
                    ReportCard(result!),
                    PrimaryButton(
                      StoreScope.of(context).user == null
                          ? 'Sign in to add to my account'
                          : 'Add to my account',
                      secondary: true,
                      onPressed: () {
                        if (StoreScope.of(context).user == null) {
                          requireSignIn(
                            context,
                            section: 2,
                            report: result!['number'],
                          );
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AddReportScreen(initial: result!['number']),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                  if (StoreScope.of(context).preview)
                    const Text(
                      'Sample report: GTSC-DEMO-1001',
                      style: TextStyle(fontSize: 10, color: muted),
                    ),
                ],
              ),
            ),
          ),
        );

  Widget desktop(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 76,
      title: const Text(
        'GTSC  /  Report verification',
        style: TextStyle(fontSize: 16, letterSpacing: .5),
      ),
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1),
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1240),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(40, 40, 40, 35),
          children: [
            eyebrow('Confidence in every facet'),
            const SizedBox(height: 18),
            Text('Know your stone.', style: display(56)),
            const SizedBox(height: 16),
            const Text(
              'The details behind your gemstone, directly from the GTSC report register.',
              style: TextStyle(fontSize: 14, color: muted),
            ),
            const SizedBox(height: 34),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 320,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xfffffefa),
                      border: Border.all(color: line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Find a report', style: display(28)),
                        const SizedBox(height: 14),
                        const Text(
                          'Use the number printed on your certificate.',
                          style: TextStyle(
                            fontSize: 13,
                            color: muted,
                            height: 1.8,
                          ),
                        ),
                        const SizedBox(height: 22),
                        TextField(
                          controller: number,
                          maxLength: 50,
                          decoration: field('Report number'),
                          onSubmitted: (_) => verify(),
                        ),
                        const SizedBox(height: 12),
                        PrimaryButton(
                          'Verify report',
                          busy: busy,
                          onPressed: verify,
                        ),
                        const SizedBox(height: 12),
                        PrimaryButton(
                          'Scan a GTSC QR code',
                          secondary: true,
                          onPressed: () async {
                            final value = await Navigator.push<String>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ScanScreen(),
                              ),
                            );
                            if (value != null && mounted) {
                              number.text = value;
                              verify();
                            }
                          },
                        ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Text(
                              error!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        const Text(
                          'No sign-in is needed to verify or download an available report.',
                          style: TextStyle(
                            fontSize: 12,
                            color: muted,
                            height: 1.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 32),
                Expanded(
                  child: result == null
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 35,
                            vertical: 70,
                          ),
                          color: const Color(0xffeff1e9),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.description_outlined,
                                size: 48,
                                color: gold,
                              ),
                              const SizedBox(height: 22),
                              Text('A clearer picture.', style: display(34)),
                              const SizedBox(height: 16),
                              const Text(
                                'Your report details will appear here.\nStart with the number on your GTSC certificate.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: muted,
                                  height: 1.8,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          children: [
                            ReportCard(result!),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: SizedBox(
                                width: 300,
                                child: PrimaryButton(
                                  StoreScope.of(context).user == null
                                      ? 'Sign in to add to my account'
                                      : 'Add to my account',
                                  secondary: true,
                                  onPressed: () {
                                    if (StoreScope.of(context).user == null) {
                                      requireSignIn(
                                        context,
                                        section: 2,
                                        report: result!['number'],
                                      );
                                    } else {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AddReportScreen(
                                            initial: result!['number'],
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool used = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Scan your report', style: TextStyle(fontSize: 14)),
    ),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(23),
          child: Text(
            'Point your camera at the QR code on a GTSC report.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ),
        Expanded(
          child: MobileScanner(
            controller: controller,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: QuietEmpty(
                  title: 'Use your report number.',
                  copy: 'Camera access is unavailable. You can enter the number printed on your report instead.',
                  action: 'Enter manually',
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            onDetect: (capture) {
              if (used) return;
              for (final b in capture.barcodes) {
                var value = b.rawValue;
                if (value == null) continue;
                final uri = Uri.tryParse(value);
                if (uri != null && uri.hasScheme) {
                  if (![
                    'gtscshop.com',
                    'www.gtscshop.com',
                  ].contains(uri.host)) {
                    continue;
                  }
                  value = uri.queryParameters['id'];
                }
                if (value != null && value.isNotEmpty && value.length <= 50) {
                  used = true;
                  Navigator.pop(context, value);
                  return;
                }
              }
            },
          ),
        ),
      ],
    ),
  );
}

class AddReportScreen extends StatefulWidget {
  final String? initial;
  const AddReportScreen({super.key, this.initial});
  @override
  State<AddReportScreen> createState() => _AddReportScreenState();
}

class _AddReportScreenState extends State<AddReportScreen> {
  late final number = TextEditingController(text: widget.initial);
  bool busy = false;
  @override
  void dispose() {
    number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Add a report', style: TextStyle(fontSize: 14)),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(25),
          children: [
            eyebrow('Bring your collection together'),
            const SizedBox(height: 20),
            Text('Give its story\na home.', style: display(44)),
            const SizedBox(height: 18),
            const Text(
              'Save a GTSC report to your collection and find it here whenever you need it.',
              style: TextStyle(fontSize: 12, color: muted, height: 1.8),
            ),
            const SizedBox(height: 25),
            TextField(
              controller: number,
              maxLength: 50,
              decoration: field('Report number'),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              'Add to my account',
              busy: busy,
              onPressed: () async {
                setState(() => busy = true);
                try {
                  await StoreScope.of(context).saveReport(number.text);
                  if (context.mounted) {
                    Navigator.pop(context);
                    notice(context, 'Report added to your collection.');
                  }
                } catch (e) {
                  if (context.mounted) notice(context, e.toString());
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.user == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: QuietEmpty(
          title: 'Your orders, together.',
          copy: 'Sign in to see purchases and delivery updates from the app and website.',
          action: 'Sign in',
          onPressed: () => requireSignIn(context, section: 3),
          icon: Icons.inventory_2_outlined,
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: s.refreshAccount,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          eyebrow('From our collection to yours'),
          const SizedBox(height: 18),
          Text('Your orders.', style: display(43)),
          const SizedBox(height: 17),
          const Text(
            'Follow every thoughtful step.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 28),
          if (s.orders.isEmpty)
            QuietEmpty(
              title: 'Your next discovery awaits.',
              copy: 'Your purchases and delivery updates will appear here.',
              action: 'Explore the collection',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      Scaffold(appBar: AppBar(), body: const ShopScreen()),
                ),
              ),
              icon: Icons.inventory_2_outlined,
            )
          else
            ...s.orders.map(
              (o) => Container(
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xfffffefa),
                  border: Border.all(color: line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      o['status'].toString().replaceAll('_', ' ').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 8,
                        letterSpacing: 1.2,
                        color: forest,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(o['number'], style: display(27)),
                    const SizedBox(height: 14),
                    ...(o['items'] as List).map(
                      (i) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${i['name']} × ${i['quantity']}',
                          style: const TextStyle(fontSize: 11, color: muted),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      rupees(o['total_paise']),
                      style: const TextStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 20),
                    ...(o['events'] as List).map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 17),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Icon(Icons.circle, size: 6, color: forest),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    e['status'].toString().replaceAll('_', ' '),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    e['message'],
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: muted,
                                      height: 1.7,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (o['tracking_url'] != null)
                      TextButton(
                        onPressed: () async {
                          await launchUrl(
                            Uri.parse(o['tracking_url']),
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        child: Text('Track ${o['tracking_number']} ↗'),
                      ),
                    if (o['status'] == 'awaiting_payment')
                      PrimaryButton(
                        'Complete payment',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UpiPaymentScreen(order: o),
                          ),
                        ),
                      ),
                    TextButton(
                      onPressed: () => showService(context, o['number']),
                      child: const Text(
                        'Help with this order ↗',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showService(BuildContext context, String number) async {
  final reason = TextEditingController();
  var type = 'support';
  bool busy = false;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: paper,
    showDragHandle: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, set) => Padding(
        padding: EdgeInsets.fromLTRB(
          25,
          10,
          25,
          MediaQuery.viewInsetsOf(sheet).bottom + 28,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How can we help?', style: display(34)),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: field('Request type'),
                items: const [
                  DropdownMenuItem(
                    value: 'support',
                    child: Text('Order support'),
                  ),
                  DropdownMenuItem(
                    value: 'cancellation',
                    child: Text('Cancellation request'),
                  ),
                  DropdownMenuItem(
                    value: 'return',
                    child: Text('Return request'),
                  ),
                ],
                onChanged: (v) => type = v!,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reason,
                minLines: 3,
                maxLines: 5,
                decoration: field('Tell us a little more'),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                'Send request',
                busy: busy,
                onPressed: () async {
                  set(() => busy = true);
                  try {
                    await StoreScope.of(sheet)
                        .serviceRequest(number, type, reason.text);
                    if (sheet.mounted) Navigator.pop(sheet);
                    if (context.mounted) {
                      notice(context, 'Your request has been sent to GTSC.');
                    }
                  } catch (e) {
                    if (sheet.mounted) {
                      notice(sheet, e.toString());
                      set(() => busy = false);
                    }
                  }
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Requests are reviewed against GTSC’s policies. Refunds are confirmed separately.',
                style: TextStyle(fontSize: 10, color: muted, height: 1.7),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  reason.dispose();
}

class AccountScreen extends StatelessWidget {
  final VoidCallback onOrders, onReports;
  const AccountScreen({
    super.key,
    required this.onOrders,
    required this.onReports,
  });
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.user == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: QuietEmpty(
          title: 'Make the collection yours.',
          copy: 'Your reports, profile, and orders stay together across the app and website. Public report verification is always available.',
          action: 'Sign in',
          onPressed: () => requireSignIn(context, section: 4),
          icon: Icons.person_outline,
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(25),
      children: [
        eyebrow('A little more personal'),
        const SizedBox(height: 20),
        Text('Hello, ${s.user?['name']}.', style: display(43)),
        const SizedBox(height: 13),
        Text(
          s.user?['email'] ?? s.user?['phone'] ?? '',
          style: const TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 30),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.description_outlined, size: 22),
          title: const Text('My reports', style: TextStyle(fontSize: 13)),
          trailing: const Icon(Icons.north_east, size: 18),
          onTap: onReports,
        ),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.inventory_2_outlined, size: 22),
          title: const Text(
            'Orders & delivery',
            style: TextStyle(fontSize: 13),
          ),
          trailing: const Icon(Icons.north_east, size: 18),
          onTap: onOrders,
        ),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.favorite_border, size: 22),
          title: Text(
            'Saved pieces (${s.wishes.length})',
            style: const TextStyle(fontSize: 13),
          ),
          trailing: const Icon(Icons.north_east, size: 18),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(
                  title: const Text(
                    'Saved pieces',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                body: const ShopScreen(favourites: true),
              ),
            ),
          ),
        ),
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.edit_outlined, size: 22),
          title: const Text('Edit my name', style: TextStyle(fontSize: 13)),
          trailing: const Icon(Icons.north_east, size: 18),
          onTap: () async {
            final c = TextEditingController(text: s.user?['name']);
            await showDialog(
              context: context,
              builder: (d) => AlertDialog(
                title: Text('Make it personal.', style: display(29)),
                content: TextField(
                  controller: c,
                  maxLength: 80,
                  decoration: field('Your name'),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(d),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () async {
                      try {
                        await s.saveProfile(c.text);
                        if (d.mounted) Navigator.pop(d);
                      } catch (e) {
                        if (d.mounted) notice(d, e.toString());
                      }
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            );
            c.dispose();
          },
        ),
        const Divider(),
        const SizedBox(height: 20),
        PrimaryButton(
          'Sign out',
          secondary: true,
          onPressed: () async {
            try {
              await s.logout();
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
        const SizedBox(height: 30),
        const Text(
          'GTSC · GEM TESTING & SALES CENTER',
          style: TextStyle(fontSize: 8, letterSpacing: 1, color: muted),
        ),
        const SizedBox(height: 10),
        const Text(
          'Your profile supports sign-in, report access, and order fulfilment. Keep your verification codes private.',
          style: TextStyle(fontSize: 10, color: muted, height: 1.8),
        ),
        if (s.preview)
          const Padding(
            padding: EdgeInsets.only(top: 18),
            child: Text(
              'Local preview. Sample collection, prices, and reports. No real payments or shipments.',
              style: TextStyle(fontSize: 10, color: muted, height: 1.8),
            ),
          ),
      ],
    );
  }
}
