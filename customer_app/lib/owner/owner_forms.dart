import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../ui/design.dart';
import 'owner_app.dart';

class OwnerEditor extends StatefulWidget {
  final String kind;
  final Map<String, dynamic>? row;
  const OwnerEditor({super.key, required this.kind, this.row});
  @override
  State<OwnerEditor> createState() => _OwnerEditorState();
}

class _OwnerEditorState extends State<OwnerEditor> {
  final form = GlobalKey<FormState>();
  final inputs = <String, TextEditingController>{};
  final gallery = <int>[];
  String? category;
  String shape = 'oval', couponType = 'percent';
  bool active = true, published = false, featured = false, busy = false;
  int? photoId;
  Map<String, dynamic> get row => widget.row ?? {};
  TextEditingController control(String key, [String initial = '']) =>
      inputs.putIfAbsent(key, () => TextEditingController(text: initial));
  String text(String key) => control(key).text.trim();
  int money(String key) => ((double.tryParse(text(key)) ?? 0) * 100).round();
  String price(dynamic value) =>
      value == null ? '' : ((value as num) / 100).toStringAsFixed(2);
  @override
  void initState() {
    super.initState();
    for (final key in [
      'name',
      'description',
      'stock',
      'color_hex',
      'number',
      'species',
      'variety',
      'weight',
      'color',
      'cut',
      'dimensions',
      'comments',
      'customer_email',
      'code',
      'sort_order',
    ]) {
      control(key, row[key]?.toString() ?? '');
    }
    if (widget.kind == 'products') {
      control('price', price(row['price_paise']));
      category = row['category'];
      shape = row['shape'] ?? 'oval';
      published = row['published'] == true;
      featured = row['featured'] == true;
      gallery.addAll(List<int>.from(row['gallery_ids'] ?? []));
      final specs = Map<String, dynamic>.from(row['specifications'] ?? {});
      control('weight').text = specs['Weight'] ?? '';
      control('origin', specs['Origin'] ?? '');
      control('treatment', specs['Treatment'] ?? '');
      control('report_number', row['report_number'] ?? '');
      if (text('color_hex').isEmpty) control('color_hex').text = '#16765E';
      if (text('stock').isEmpty) control('stock').text = '1';
    }
    if (widget.kind == 'reports') {
      control(
        'issued_at',
        row['issued_at']?.toString().substring(0, 10) ??
            DateTime.now().toIso8601String().substring(0, 10),
      );
      photoId = row['photo_id'];
    }
    if (widget.kind == 'coupons') {
      couponType = row['type'] ?? 'percent';
      active = row['active'] != false;
      control(
        'value',
        row['value'] == null
            ? ''
            : couponType == 'percent'
            ? '${row['value']}'
            : price(row['value']),
      );
      control('minimum', price(row['min_subtotal_paise'] ?? 0));
      control('maximum', price(row['max_discount_paise']));
      control('uses', row['usage_limit']?.toString() ?? '');
      control('per_customer', row['per_customer_limit']?.toString() ?? '1');
      control('ends_at', row['ends_at']?.toString().substring(0, 10) ?? '');
    }
    if (widget.kind == 'categories') {
      active = row['active'] != false;
      if (text('sort_order').isEmpty) control('sort_order').text = '0';
    }
  }

  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget fieldInput(
    String key,
    String label, {
    bool required = true,
    bool integer = false,
    bool amount = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: TextFormField(
      controller: control(key),
      decoration: field(label),
      minLines: lines,
      maxLines: lines,
      keyboardType: integer || amount
          ? const TextInputType.numberWithOptions(decimal: true)
          : lines > 1
          ? TextInputType.multiline
          : TextInputType.text,
      inputFormatters: integer
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      validator: (v) {
        final value = (v ?? '').trim();
        if (required && value.isEmpty) return 'Please fill this in.';
        if (value.isEmpty) return null;
        if (amount && !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) {
          return 'Use an amount with up to two decimal places.';
        }
        if (key == 'color_hex' &&
            !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
          return 'Use a hex colour such as #16765E.';
        }
        return null;
      },
    ),
  );
  Future<void> pickPhotos({bool single = false}) async {
    final s = OwnerScope.of(context);
    setState(() => busy = true);
    try {
      final picker = ImagePicker();
      final picked = widget.kind == 'reports' || single
          ? [
              await picker.pickImage(
                source: ImageSource.gallery,
                maxWidth: 1600,
                maxHeight: 1600,
                imageQuality: 88,
              ),
            ].whereType<XFile>().toList()
          : await picker.pickMultiImage(
              maxWidth: 1600,
              maxHeight: 1600,
              imageQuality: 88,
            );
      for (final image in picked.take(
        widget.kind == 'reports' ? 1 : 5 - gallery.length,
      )) {
        final asset = await s.upload(image);
        if (!mounted) return;
        setState(() {
          if (widget.kind == 'reports') {
            photoId = asset['id'];
          } else {
            gallery.add(asset['id']);
          }
        });
      }
    } catch (e) {
      if (mounted) notice(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget photos() {
    final s = OwnerScope.of(context);
    final ids = widget.kind == 'reports' ? [?photoId] : gallery;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: List.generate(widget.kind == 'reports' ? 1 : 5, (index) {
            final id = ids.elementAtOrNull(index);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(
                    children: [
                      if (id == null)
                        Positioned.fill(
                          child: OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => pickPhotos(single: true),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              side: const BorderSide(color: line),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 26,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.kind == 'reports'
                                      ? 'Gem photo'
                                      : 'Add photo ${index + 1}',
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 100,
                          height: 100,
                          color: tile,
                          child: Image.network(
                            s.url('/api/v1/owner/media/$id'),
                            headers: s.headers,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.image_outlined),
                          ),
                        ),
                      if (id != null)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: IconButton(
                            tooltip: widget.kind == 'reports'
                                ? 'Remove gemstone photo'
                                : 'Remove photo ${index + 1}',
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    if (widget.kind == 'reports') {
                                      photoId = null;
                                    } else {
                                      gallery.remove(id);
                                    }
                                  }),
                            icon: const Icon(Icons.close, size: 18),
                            style: IconButton.styleFrom(backgroundColor: paper),
                          ),
                        ),
                      if (id != null && widget.kind == 'products' && index > 0)
                        Positioned(
                          left: 0,
                          bottom: 0,
                          child: IconButton(
                            tooltip: 'Use photo ${index + 1} as cover',
                            style: IconButton.styleFrom(backgroundColor: paper),
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    gallery.remove(id);
                                    gallery.insert(0, id);
                                  }),
                            icon: const Icon(
                              Icons.star_border,
                              size: 17,
                              color: gold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.kind == 'reports'
                      ? 'Report photograph'
                      : index == 0
                      ? 'Cover photo'
                      : 'Photo ${index + 1}',
                  style: const TextStyle(fontSize: 9, color: muted),
                ),
              ],
            );
          }),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          widget.kind == 'reports'
              ? 'Choose gemstone photo'
              : 'Add photos from gallery',
          secondary: true,
          busy: busy,
          onPressed: widget.kind == 'products' && ids.length >= 5
              ? null
              : pickPhotos,
        ),
        const SizedBox(height: 10),
        Text(
          widget.kind == 'reports'
              ? 'JPG, PNG or WebP · the photo is included in the report.'
              : 'Up to 5 photos. The cover appears in the collection; customers can swipe through the rest.',
          style: const TextStyle(color: muted, fontSize: 10),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final s = OwnerScope.of(context);
    setState(() => busy = true);
    try {
      Map<String, dynamic> data;
      switch (widget.kind) {
        case 'products':
          if (category == null) throw Exception('Choose a category first.');
          data = {
            'name': text('name'),
            'category': category,
            'description': text('description'),
            'price_paise': money('price'),
            'stock': int.tryParse(text('stock')) ?? 0,
            'expected_stock': row['stock'],
            'color_hex': text('color_hex'),
            'shape': shape,
            'published': published,
            'featured': featured,
            'gallery_ids': gallery,
            'specifications': {
              'Weight': text('weight'),
              'Origin': text('origin'),
              'Treatment': text('treatment'),
            },
            'report_number': text('report_number').isEmpty
                ? null
                : text('report_number').toUpperCase(),
          };
        case 'reports':
          data = {
            for (final key in [
              'number',
              'issued_at',
              'species',
              'variety',
              'weight',
              'color',
              'cut',
              'dimensions',
              'comments',
              'customer_email',
            ])
              key: text(key).isEmpty ? null : text(key),
            'photo_id': photoId,
          };
        case 'categories':
          data = {
            'name': text('name'),
            'sort_order': int.tryParse(text('sort_order')) ?? 0,
            'active': active,
          };
        default:
          final expiry = text('ends_at');
          final parsed = expiry.isEmpty ? null : DateTime.tryParse(expiry);
          if (expiry.isNotEmpty && parsed == null) {
            throw Exception('Use YYYY-MM-DD for the expiry date.');
          }
          data = {
            'code': text('code').toUpperCase(),
            'type': couponType,
            'value': couponType == 'percent'
                ? (int.tryParse(text('value')) ?? 0)
                : money('value'),
            'min_subtotal_paise': money('minimum'),
            'max_discount_paise': text('maximum').isEmpty
                ? null
                : money('maximum'),
            'usage_limit': int.tryParse(text('uses')),
            'per_customer_limit': int.tryParse(text('per_customer')) ?? 1,
            'starts_at': row['starts_at'],
            'ends_at': parsed
                ?.add(const Duration(days: 1))
                .toUtc()
                .toIso8601String(),
            'active': active,
          };
      }
      await s.save(widget.kind, data, id: row['id']);
      if (mounted) {
        Navigator.pop(context);
        notice(
          context,
          widget.kind == 'reports'
              ? 'Report draft saved. Preview it before issuing.'
              : 'Saved to your store.',
        );
      }
    } catch (e) {
      if (mounted) notice(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = OwnerScope.of(context);
    final kind = widget.kind;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${row.isEmpty ? 'New' : 'Edit'} ${kind == 'products'
              ? 'product'
              : kind == 'reports'
              ? 'report draft'
              : kind == 'categories'
              ? 'category'
              : 'coupon'}',
          style: const TextStyle(fontSize: 15),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(25),
              children: [
                eyebrow('Your studio'),
                const SizedBox(height: 18),
                Text(
                  kind == 'products'
                      ? 'A new story\nfor the collection.'
                      : kind == 'reports'
                      ? 'Every detail,\ncarefully recorded.'
                      : kind == 'categories'
                      ? 'Give it a place.'
                      : 'An invitation\nto discover.',
                  style: display(40),
                ),
                const SizedBox(height: 26),
                if (kind == 'products') ...[
                  photos(),
                  fieldInput('name', 'Product name'),
                  DropdownButtonFormField<String>(
                    initialValue: s.categories.any((c) => c['name'] == category)
                        ? category
                        : null,
                    decoration: field('Category'),
                    items: s.categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c['name'].toString(),
                            child: Text(c['name']),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => category = v,
                    validator: (v) => v == null ? 'Choose a category.' : null,
                  ),
                  const SizedBox(height: 18),
                  fieldInput('price', 'Price in ₹', amount: true),
                  fieldInput('stock', 'Available stock', integer: true),
                  fieldInput('description', 'Description', lines: 4),
                  ExpansionTile(
                    title: const Text(
                      'Gemstone details',
                      style: TextStyle(fontSize: 13),
                    ),
                    children: [
                      fieldInput(
                        'weight',
                        'Weight or bead size',
                        required: false,
                      ),
                      fieldInput('origin', 'Origin', required: false),
                      fieldInput('treatment', 'Treatment', required: false),
                      fieldInput(
                        'report_number',
                        'Linked issued report number',
                        required: false,
                      ),
                      fieldInput('color_hex', '3D preview colour'),
                      DropdownButtonFormField(
                        initialValue: shape,
                        decoration: field('3D preview shape'),
                        items: ['oval', 'emerald', 'round', 'bracelet']
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            )
                            .toList(),
                        onChanged: (v) => shape = v!,
                      ),
                      const SizedBox(height: 18),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Published in the store',
                      style: TextStyle(fontSize: 13),
                    ),
                    subtitle: const Text(
                      'Customers can view and buy this piece.',
                      style: TextStyle(fontSize: 10),
                    ),
                    value: published,
                    onChanged: (v) => setState(() => published = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Featured piece',
                      style: TextStyle(fontSize: 13),
                    ),
                    value: featured,
                    onChanged: (v) => setState(() => featured = v),
                  ),
                ] else if (kind == 'reports') ...[
                  photos(),
                  fieldInput(
                    'number',
                    'Report number (leave blank to generate)',
                    required: false,
                  ),
                  fieldInput('issued_at', 'Report date · YYYY-MM-DD'),
                  fieldInput('species', 'Species'),
                  fieldInput('variety', 'Variety'),
                  fieldInput('weight', 'Weight'),
                  fieldInput('color', 'Colour'),
                  fieldInput('cut', 'Shape & cut'),
                  fieldInput('dimensions', 'Dimensions', required: false),
                  fieldInput('comments', 'Comments', required: false, lines: 4),
                  fieldInput(
                    'customer_email',
                    'Assign to an existing customer email (optional)',
                    required: false,
                  ),
                  const Text(
                    'Save a draft first. Preview the PDF, then issue it after checking the details.',
                    style: TextStyle(fontSize: 11, color: muted, height: 1.8),
                  ),
                ] else if (kind == 'categories') ...[
                  fieldInput('name', 'Category name'),
                  fieldInput('sort_order', 'Display order', integer: true),
                  SwitchListTile(
                    title: const Text('Visible in store'),
                    value: active,
                    onChanged: (v) => setState(() => active = v),
                  ),
                ] else ...[
                  fieldInput('code', 'Coupon or voucher code'),
                  DropdownButtonFormField(
                    initialValue: couponType,
                    decoration: field('Offer type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'percent',
                        child: Text('Percentage discount'),
                      ),
                      DropdownMenuItem(
                        value: 'fixed',
                        child: Text('Fixed-value voucher'),
                      ),
                    ],
                    onChanged: (v) => setState(() => couponType = v!),
                  ),
                  const SizedBox(height: 18),
                  fieldInput(
                    'value',
                    couponType == 'percent'
                        ? 'Discount percentage · 1–90'
                        : 'Voucher value in ₹',
                    integer: couponType == 'percent',
                    amount: couponType == 'fixed',
                  ),
                  fieldInput(
                    'minimum',
                    'Minimum product subtotal in ₹',
                    amount: true,
                  ),
                  fieldInput(
                    'maximum',
                    'Maximum discount in ₹ (optional)',
                    required: false,
                    amount: true,
                  ),
                  fieldInput(
                    'uses',
                    'Total uses (blank for unlimited)',
                    required: false,
                    integer: true,
                  ),
                  fieldInput(
                    'per_customer',
                    'Uses per customer',
                    integer: true,
                  ),
                  fieldInput(
                    'ends_at',
                    'Last valid date · YYYY-MM-DD (optional)',
                    required: false,
                  ),
                  SwitchListTile(
                    title: const Text('Offer active'),
                    value: active,
                    onChanged: (v) => setState(() => active = v),
                  ),
                ],
                const SizedBox(height: 25),
                PrimaryButton(
                  kind == 'reports'
                      ? 'Save report draft'
                      : kind == 'products'
                      ? (published
                            ? (row['id'] == null
                                  ? 'Publish to store'
                                  : 'Update live product')
                            : 'Save product draft')
                      : 'Save changes',
                  busy: busy,
                  onPressed: save,
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PaymentReviewScreen extends StatefulWidget {
  final Map<String, dynamic> payment;
  const PaymentReviewScreen({super.key, required this.payment});
  @override
  State<PaymentReviewScreen> createState() => _PaymentReviewScreenState();
}

class _PaymentReviewScreenState extends State<PaymentReviewScreen> {
  final amount = TextEditingController(),
      reference = TextEditingController(),
      note = TextEditingController();
  bool checked = false, busy = false;
  @override
  void dispose() {
    amount.dispose();
    reference.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> review(String decision) async {
    if (!checked) {
      notice(context, 'Check the bank receipt before reviewing this payment.');
      return;
    }
    setState(() => busy = true);
    try {
      final s = OwnerScope.of(context);
      await s.request(
        '/payments/${widget.payment['id']}/review',
        body: {
          'decision': decision,
          'bank_checked': checked,
          'received_paise': ((double.tryParse(amount.text) ?? 0) * 100).round(),
          'bank_reference': reference.text.trim(),
          'note': note.text.trim(),
        },
      );
      await s.refresh();
      if (mounted) {
        Navigator.pop(context);
        notice(
          context,
          decision == 'confirmed'
              ? 'Receipt confirmed. Check the order’s fulfilment status.'
              : 'Reference rejected. Reserved stock released where applicable.',
        );
      }
    } catch (e) {
      if (mounted) notice(context, e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final p = widget.payment;
    final o = p['order'];
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Check a bank receipt',
          style: TextStyle(fontSize: 15),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(25),
            children: [
              eyebrow('Payment verification'),
              const SizedBox(height: 20),
              Text(rupees(p['expected_paise']), style: display(48)),
              const SizedBox(height: 14),
              Text(o['number']),
              const SizedBox(height: 12),
              SelectableText(
                'Customer reference: ${p['reference']}',
                style: const TextStyle(fontSize: 12, color: muted),
              ),
              if (o['upi_details']?['upi_id'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SelectableText(
                    'Payee at checkout: ${o['upi_details']['payee_name']} · ${o['upi_details']['upi_id']}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              const SizedBox(height: 22),
              const Text(
                'Open GTSC’s bank or merchant statement and match the amount and reference. Customer screenshots and app callbacks do not confirm a bank credit.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.8),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: reference,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(12),
                ],
                decoration: field('Reference found in the bank statement'),
              ),
              const SizedBox(height: 17),
              TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: field('Amount actually received in ₹'),
              ),
              const SizedBox(height: 17),
              TextField(
                controller: note,
                minLines: 2,
                maxLines: 4,
                decoration: field('Review note'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'I checked GTSC’s bank statement.',
                  style: TextStyle(fontSize: 12),
                ),
                value: checked,
                onChanged: (v) => setState(() => checked = v == true),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                'Confirm bank receipt',
                busy: busy,
                onPressed: () => review('confirmed'),
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                'Reject unmatched reference',
                secondary: true,
                busy: busy,
                onPressed: () => review('rejected'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TrackingScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  const TrackingScreen({super.key, required this.order});
  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  late final number = TextEditingController(
    text: widget.order['tracking_number'],
  );
  late final link = TextEditingController(text: widget.order['tracking_url']);
  bool busy = false;
  static const steps = [
    'confirmed',
    'processing',
    'packed',
    'shipped',
    'out_for_delivery',
    'delivered',
  ];
  @override
  void dispose() {
    number.dispose();
    link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final o = widget.order;
    final i = steps.indexOf(o['status']);
    final next = i >= 0 && i < steps.length - 1 ? steps[i + 1] : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order & delivery', style: TextStyle(fontSize: 15)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(25),
            children: [
              eyebrow('Every thoughtful step'),
              const SizedBox(height: 20),
              Text(o['number'], style: display(35)),
              const SizedBox(height: 13),
              Text(
                '${o['status'].toString().replaceAll('_', ' ')} · ${rupees(o['total_paise'])}',
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 24),
              Text(
                '${o['address']['name']}\n${o['address']['line1']}\n${o['address']['city']}, ${o['address']['state']} ${o['address']['pincode']}\n${o['address']['phone']}',
                style: const TextStyle(fontSize: 12, height: 1.8),
              ),
              const SizedBox(height: 20),
              ...(o['items'] as List).map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    item['name'],
                    style: const TextStyle(fontSize: 13),
                  ),
                  trailing: Text('× ${item['quantity']}'),
                ),
              ),
              const Divider(),
              if (o['payment_status'] == 'paid' && next != null) ...[
                const SizedBox(height: 20),
                TextField(
                  controller: number,
                  decoration: field('Courier tracking number'),
                ),
                const SizedBox(height: 17),
                TextField(
                  controller: link,
                  decoration: field('Courier tracking link · https://'),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  'Mark ${next.replaceAll('_', ' ')}',
                  busy: busy,
                  onPressed: () async {
                    setState(() => busy = true);
                    try {
                      final s = OwnerScope.of(context);
                      await s.request(
                        '/orders/${o['id']}/tracking',
                        body: {
                          'status': next,
                          'tracking_number': number.text.trim().isEmpty
                              ? null
                              : number.text.trim(),
                          'tracking_url': link.text.trim().isEmpty
                              ? null
                              : link.text.trim(),
                        },
                      );
                      await s.refresh();
                      if (c.mounted) {
                        Navigator.pop(c);
                        notice(
                          c,
                          'Order updated. The customer can see its progress.',
                        );
                      }
                    } catch (e) {
                      if (c.mounted) notice(c, e.toString());
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(
                    o['payment_status'] == 'paid' ? 'Delivery completed.' : 'Verify the bank receipt before preparing this order.',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                      height: 1.8,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
