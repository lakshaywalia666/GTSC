import 'package:flutter/material.dart';

import '../core/store.dart';
import '../core/scope.dart';
import '../ui/design.dart';
import '../ui/gem_view.dart';
import '../ui/product_artwork.dart';
import 'upi_payment.dart';
import '../ui/discover_hero.dart';
import 'library.dart';

void openProduct(BuildContext c, Product p) => Navigator.push(
  c,
  PageRouteBuilder(
    pageBuilder: (_, a, b) => ProductScreen(product: p),
    transitionsBuilder: (_, a, b, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: child,
    ),
    transitionDuration: MediaQuery.disableAnimationsOf(c)
        ? Duration.zero
        : const Duration(milliseconds: 320),
  ),
);

class ProductTile extends StatelessWidget {
  final Product p;
  const ProductTile(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: InkWell(
                  onTap: () => openProduct(context, p),
                  child: Hero(
                    tag: 'gem-${p.id}',
                    child: ColoredBox(
                      color: tile,
                      child: ProductArtwork(product: p),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 5,
                right: 5,
                child: IconButton(
                  tooltip: s.wishes.contains(p.id)
                      ? 'Remove favourite'
                      : 'Save favourite',
                  onPressed: () => s.wish(p.id),
                  icon: Icon(
                    s.wishes.contains(p.id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    size: 17,
                    color: s.wishes.contains(p.id)
                        ? const Color(0xffa42f49)
                        : forest,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          [p.specs['Weight'], p.specs['Origin']]
              .where(
                (value) => value != null && value.toString().trim().isNotEmpty,
              )
              .join('  ·  '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 8, color: muted, letterSpacing: .5),
        ),
        const SizedBox(height: 7),
        GestureDetector(
          onTap: () => openProduct(context, p),
          child: Text(
            p.name,
            style: display(20),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          rupees(p.price),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 3),
      ],
    );
  }
}

class DiscoverScreen extends StatelessWidget {
  final VoidCallback onShop, onReports;
  const DiscoverScreen({
    super.key,
    required this.onShop,
    required this.onReports,
  });
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.products.isEmpty) {
      if (MediaQuery.sizeOf(context).width >= 900) {
        return ReportLanding(
          onVerify: (number) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  VerifyScreen(initial: number.isEmpty ? null : number),
            ),
          ),
          onAccount: onReports,
        );
      }
      return Padding(
        padding: const EdgeInsets.all(24),
        child: QuietEmpty(
          title: 'The next collection is on its way.',
          copy: 'Your reports are ready to explore while GTSC prepares new pieces.',
          action: 'Explore my reports',
          onPressed: onReports,
        ),
      );
    }
    final p = s.products.first;
    return RefreshIndicator(
      onRefresh: s.refreshAccount,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(23, 26, 23, 25),
        children: [
          if (MediaQuery.sizeOf(context).width >= 900)
            DiscoverHero(
              product: p,
              onShop: onShop,
              onVerify: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const VerifyScreen()),
              ),
              onProduct: () => openProduct(context, p),
            )
          else ...[
            eyebrow('The GTSC collection'),
            const SizedBox(height: 18),
            Text('Rare by nature.\nYours by choice.', style: display(45)),
            const SizedBox(height: 15),
            const Text(
              'Gemstones with character. Objects with meaning.\nA story that stays with you.',
              style: TextStyle(fontSize: 12, color: muted, height: 1.8),
            ),
            const SizedBox(height: 25),
            Stack(
              children: [
                Container(
                  height: 270,
                  decoration: BoxDecoration(
                    color: const Color(0xffedf0e7),
                    borderRadius: BorderRadius.circular(140),
                  ),
                  child: ProductArtwork(product: p, animate: true),
                ),
                Positioned(
                  top: 18,
                  right: 22,
                  child: Text(
                    'THE SELECT EDIT — 01',
                    style: const TextStyle(
                      fontSize: 7,
                      letterSpacing: 1.4,
                      color: muted,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 18,
                  left: 0,
                  right: 0,
                  child: Column(
                    children: [
                      Text(
                        'A CLOSER LOOK',
                        style: const TextStyle(
                          fontSize: 7,
                          letterSpacing: 1.8,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 5),
                      GestureDetector(
                        onTap: () => openProduct(context, p),
                        child: Text('${p.name} ↗', style: display(22)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),
            PrimaryButton('Explore the collection', onPressed: onShop),
          ],
          const SizedBox(height: 33),
          const Divider(),
          const SizedBox(height: 21),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('A considered collection.', style: display(29)),
              IconButton(
                tooltip: 'View all pieces',
                onPressed: onShop,
                icon: const Icon(Icons.north_east, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 19),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: s.products.length < 4 ? s.products.length : 4,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 900
                  ? 4
                  : MediaQuery.sizeOf(context).width >= 650
                  ? 3
                  : 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 23,
              childAspectRatio: .61,
            ),
            itemBuilder: (_, i) => ProductTile(s.products[i]),
          ),
          const SizedBox(height: 30),
          Container(
            color: forest,
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                eyebrow(
                  'Confidence in every facet',
                  color: const Color(0xffc5d1bc),
                ),
                const SizedBox(height: 18),
                Text(
                  'Its story. Always\nin your hands.',
                  style: display(34, color: paper),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your reports, gemstone details, and current status. All together in one place.',
                  style: TextStyle(
                    color: Color(0xffb0c4b8),
                    fontSize: 11,
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 22),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: paper,
                    side: const BorderSide(color: Color(0xff789783)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(2),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 19,
                      vertical: 14,
                    ),
                  ),
                  onPressed: onReports,
                  child: const Text(
                    'Explore my reports ↗',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'CHOSEN WITH INTENTION.\nTHOUGHTFULLY BROUGHT TOGETHER.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 8,
              letterSpacing: 1.4,
              color: muted,
              height: 2,
            ),
          ),
        ],
      ),
    );
  }
}

class ShopScreen extends StatefulWidget {
  final bool favourites;
  const ShopScreen({super.key, this.favourites = false});
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  String category = 'All', query = '', sort = 'curated';
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    var list = s.products
        .where(
          (p) =>
              (category == 'All' || category == p.category) &&
              ('${p.name} ${p.category}').toLowerCase().contains(
                query.toLowerCase(),
              ) &&
              (!widget.favourites || s.wishes.contains(p.id)),
        )
        .toList();
    if (sort == 'low') list.sort((a, b) => a.price.compareTo(b.price));
    if (sort == 'high') list.sort((a, b) => b.price.compareTo(a.price));
    return ListView(
      padding: const EdgeInsets.all(23),
      children: [
        eyebrow(
          widget.favourites
              ? 'Saved for another look'
              : 'Gemstones & meaningful objects',
        ),
        const SizedBox(height: 18),
        Text(
          widget.favourites ? 'Your favourites.' : 'Find your\nextraordinary.',
          style: display(42),
        ),
        const SizedBox(height: 24),
        TextField(
          decoration: field('Search the collection')
              .copyWith(prefixIcon: const Icon(Icons.search, size: 19)),
          onChanged: (v) => setState(() => query = v),
        ),
        const SizedBox(height: 18),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children:
                [
                      'All',
                      ...{for (final p in s.products) p.category},
                    ]
                    .map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(c, style: const TextStyle(fontSize: 10)),
                          selected: category == c,
                          onSelected: (_) => setState(() => category = c),
                          showCheckmark: false,
                          selectedColor: forest,
                          labelStyle: TextStyle(
                            color: category == c ? Colors.white : forest,
                          ),
                          backgroundColor: paper,
                          side: const BorderSide(color: line),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ),
        const SizedBox(height: 15),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${list.length} pieces',
              style: const TextStyle(fontSize: 10, color: muted),
            ),
            DropdownButton<String>(
              value: sort,
              underline: const SizedBox(),
              style: const TextStyle(fontSize: 10, color: muted),
              items: const [
                DropdownMenuItem(
                  value: 'curated',
                  child: Text('Curated selection'),
                ),
                DropdownMenuItem(
                  value: 'low',
                  child: Text('Price: low to high'),
                ),
                DropdownMenuItem(
                  value: 'high',
                  child: Text('Price: high to low'),
                ),
              ],
              onChanged: (v) => setState(() => sort = v!),
            ),
          ],
        ),
        const SizedBox(height: 15),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(30),
            child: Text(
              'No pieces match this selection.',
              style: TextStyle(color: muted),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 900
                  ? 4
                  : MediaQuery.sizeOf(context).width >= 650
                  ? 3
                  : 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 24,
              childAspectRatio: .60,
            ),
            itemBuilder: (_, i) => ProductTile(list[i]),
          ),
      ],
    );
  }
}

class ProductScreen extends StatelessWidget {
  final Product product;
  const ProductScreen({super.key, required this.product});
  @override
  Widget build(BuildContext context) {
    final p = product, s = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('A closer look', style: TextStyle(fontSize: 13)),
        actions: [
          IconButton(
            tooltip: 'Save favourite',
            onPressed: () => s.wish(p.id),
            icon: Icon(
              s.wishes.contains(p.id) ? Icons.favorite : Icons.favorite_border,
              size: 20,
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          SizedBox(
            height: 330,
            child: Hero(
              tag: 'gem-${p.id}',
              child: ColoredBox(
                color: const Color(0xffe9ece2),
                child: ProductArtwork(product: p, animate: true, gallery: true),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(27),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                eyebrow(p.category),
                const SizedBox(height: 19),
                Text(p.name, style: display(41)),
                const SizedBox(height: 18),
                Text(
                  p.description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: muted,
                    height: 1.9,
                  ),
                ),
                const SizedBox(height: 23),
                Wrap(
                  spacing: 20,
                  runSpacing: 20,
                  children: p.specs.entries
                      .where(
                        (e) =>
                            e.value != null &&
                            e.value.toString().trim().isNotEmpty,
                      )
                      .map(
                        (e) => SizedBox(
                          width: 135,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.key.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 8,
                                  letterSpacing: 1.2,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                '${e.value}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 22),
                if (p.report != null)
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => VerifyScreen(initial: p.report),
                      ),
                    ),
                    child: const Text('Explore the GTSC report ↗'),
                  ),
                const SizedBox(height: 12),
                Text(
                  p.images.isEmpty
                      ? '3D illustration. Refer to the report and actual product photographs before purchasing.'
                      : 'Product photographs supplied by GTSC. Refer to the report for measurements and details.',
                  style: TextStyle(fontSize: 10, color: muted, height: 1.7),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 17),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rupees(p.price),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Text(
                      'Tax inclusive',
                      style: TextStyle(fontSize: 9, color: muted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PrimaryButton(
                  p.stock > 0 ? 'Add to bag' : 'Reserved',
                  onPressed: p.stock > 0
                      ? () {
                          try {
                            s.add(p);
                            notice(
                              context,
                              'A beautiful choice. Added to your bag.',
                            );
                          } catch (e) {
                            notice(context, e.toString());
                          }
                        }
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BagScreen extends StatelessWidget {
  const BagScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your bag', style: TextStyle(fontSize: 15)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          eyebrow('A few extraordinary choices'),
          const SizedBox(height: 20),
          Text('Make them yours.', style: display(39)),
          const SizedBox(height: 25),
          if (s.cart.isEmpty)
            QuietEmpty(
              title: 'Room for something special.',
              copy: 'Find a piece that speaks to you.',
              action: 'Keep exploring',
              onPressed: () => Navigator.pop(context),
            )
          else ...[
            ...s.cart.entries.map((e) {
              final p = s.products.firstWhere((p) => p.id == e.key);
              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Row(
                  children: [
                    SizedBox(
                      width: 83,
                      height: 95,
                      child: ColoredBox(
                        color: tile,
                        child: GemView(
                          color: hexColor(p.color),
                          shape: p.shape,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: display(23)),
                          const SizedBox(height: 8),
                          Text(
                            rupees(p.price),
                            style: const TextStyle(fontSize: 12),
                          ),
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Decrease quantity',
                                onPressed: () => s.quantity(p, -1),
                                icon: const Icon(Icons.remove, size: 16),
                              ),
                              Text(
                                '${e.value}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              IconButton(
                                tooltip: 'Increase quantity',
                                onPressed: () => s.quantity(p, 1),
                                icon: const Icon(Icons.add, size: 16),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [const Text('Subtotal'), Text(rupees(s.subtotal))],
            ),
            const SizedBox(height: 14),
            const Text(
              'Delivery is calculated securely at checkout.',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            const SizedBox(height: 27),
            PrimaryButton(
              'Continue to checkout',
              onPressed: () {
                if (s.user == null) {
                  requireSignIn(context, bag: true);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CheckoutScreen()),
                  );
                }
              },
            ),
            if (s.preview)
              const Padding(
                padding: EdgeInsets.only(top: 18),
                child: Text(
                  'Demo checkout · No money collected',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final form = GlobalKey<FormState>();
  final fields = {
    for (final k in ['name', 'phone', 'line1', 'city', 'state', 'pincode'])
      k: TextEditingController(),
  };
  final coupon = TextEditingController();
  bool busy = false, seeded = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!seeded) {
      fields['name']!.text = StoreScope.of(context).user?['name'] ?? '';
      seeded = true;
    }
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    coupon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery details', style: TextStyle(fontSize: 15)),
      ),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(25),
          children: [
            eyebrow('The final details'),
            const SizedBox(height: 20),
            Text('Where should\nit go?', style: display(44)),
            const SizedBox(height: 25),
            ...fields.entries.map((e) {
              const labels = {
                'name': 'Recipient name',
                'phone': '10-digit Indian mobile',
                'line1': 'House, street, locality',
                'city': 'City',
                'state': 'State',
                'pincode': 'PIN code',
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 17),
                child: TextFormField(
                  controller: e.value,
                  decoration: field(labels[e.key]!),
                  keyboardType: ['phone', 'pincode'].contains(e.key)
                      ? TextInputType.number
                      : TextInputType.text,
                  validator: (v) {
                    v = (v ?? '').trim();
                    if (v.isEmpty) return 'Please fill this in.';
                    if (e.key == 'phone' &&
                        !RegExp(r'^[6-9][0-9]{9}$').hasMatch(v)) {
                      return 'Enter a valid Indian mobile number.';
                    }
                    if (e.key == 'pincode' &&
                        !RegExp(r'^[1-9][0-9]{5}$').hasMatch(v)) {
                      return 'Enter a valid PIN code.';
                    }
                    if (e.key == 'line1' && v.length < 5) {
                      return 'Add your complete address.';
                    }
                    return null;
                  },
                ),
              );
            }),
            const SizedBox(height: 10),
            TextField(
              controller: coupon,
              decoration: field('Coupon or voucher code (optional)'),
              textCapitalization: TextCapitalization.characters,
            ),
            if (s.demo)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'Offline sample code: DEMO10',
                  style: TextStyle(color: muted, fontSize: 11),
                ),
              ),
            const SizedBox(height: 20),
            PrimaryButton(
              'Review & reserve my order',
              busy: busy,
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                setState(() => busy = true);
                try {
                  final o = await s.createOrder(
                    fields.map((k, c) => MapEntry(k, c.text.trim())),
                    couponCode: coupon.text.trim(),
                  );
                  if (context.mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => UpiPaymentScreen(order: o),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) notice(context, e.toString());
                } finally {
                  if (mounted) setState(() => busy = false);
                }
              },
            ),
            const SizedBox(height: 16),
            Text(
              s.preview
                  ? 'Demo only. No money collected and no shipment booked.'
                  : 'Your selected pieces are reserved for 20 minutes.',
              style: const TextStyle(fontSize: 10, color: muted, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }
}
