import 'package:flutter/material.dart';

import '../core/store.dart';
import 'design.dart';
import 'product_artwork.dart';

class ReportLanding extends StatefulWidget {
  final ValueChanged<String> onVerify;
  final VoidCallback onAccount;
  const ReportLanding({
    super.key,
    required this.onVerify,
    required this.onAccount,
  });

  @override
  State<ReportLanding> createState() => _ReportLandingState();
}

class _ReportLandingState extends State<ReportLanding> {
  final number = TextEditingController();
  @override
  void dispose() {
    number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(40, 55, 40, 35),
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                eyebrow('Confidence in every facet'),
                const SizedBox(height: 26),
                Text('Every stone\nhas a story.', style: display(72)),
                const SizedBox(height: 24),
                const Text(
                  'Know the details. Keep the confidence.',
                  style: TextStyle(fontSize: 18, color: forest),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 410),
                  child: const Text(
                    'Explore the identity of your gemstone with the report issued by GTSC. Your certificate is just a number away.',
                    style: TextStyle(fontSize: 15, color: muted, height: 1.9),
                  ),
                ),
                const SizedBox(height: 28),
                TextButton.icon(
                  onPressed: widget.onAccount,
                  icon: const Icon(Icons.bookmark_border, size: 19),
                  label: const Text(
                    'Open my personal collection',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 56),
          Expanded(
            flex: 5,
            child: Container(
              padding: const EdgeInsets.all(34),
              decoration: BoxDecoration(
                color: const Color(0xfffffefa),
                border: Border.all(color: line),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_outlined, color: gold, size: 34),
                  const SizedBox(height: 26),
                  eyebrow('The GTSC report register'),
                  const SizedBox(height: 15),
                  Text('Find your report.', style: display(36)),
                  const SizedBox(height: 14),
                  const Text(
                    'Enter the number printed on your certificate.',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.7),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: number,
                    maxLength: 50,
                    decoration: field('Report number'),
                    onSubmitted: (_) => widget.onVerify(number.text.trim()),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    'Verify report',
                    onPressed: () => widget.onVerify(number.text.trim()),
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Icon(Icons.lock_outline, size: 14, color: muted),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Public verification. No sign-in required.',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 48),
      const Divider(),
      const SizedBox(height: 25),
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _ReportBenefit(
              Icons.fact_check_outlined,
              'Check the details',
              'View the registered identity and status of your gemstone.',
            ),
          ),
          SizedBox(width: 32),
          Expanded(
            child: _ReportBenefit(
              Icons.file_download_outlined,
              'Keep your certificate',
              'Download the available report for your records.',
            ),
          ),
          SizedBox(width: 32),
          Expanded(
            child: _ReportBenefit(
              Icons.diamond_outlined,
              'More to discover',
              'A new collection is on its way. Your existing reports are ready now.',
            ),
          ),
        ],
      ),
    ],
  );
}

class _ReportBenefit extends StatelessWidget {
  final IconData icon;
  final String title, copy;
  const _ReportBenefit(this.icon, this.title, this.copy);
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 23, color: gold),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: forest,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              copy,
              style: const TextStyle(fontSize: 12, color: muted, height: 1.8),
            ),
          ],
        ),
      ),
    ],
  );
}

class DiscoverHero extends StatelessWidget {
  final Product product;
  final VoidCallback onShop, onVerify, onProduct;
  const DiscoverHero({
    super.key,
    required this.product,
    required this.onShop,
    required this.onVerify,
    required this.onProduct,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              eyebrow('The GTSC collection'),
              const SizedBox(height: 25),
              Text('Rare by nature.\nYours by choice.', style: display(64)),
              const SizedBox(height: 23),
              const Text(
                'Gemstones with character. Objects with meaning.\nA story that stays with you.',
                style: TextStyle(fontSize: 14, color: muted, height: 1.8),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: 250,
                child: PrimaryButton(
                  'Explore the collection',
                  onPressed: onShop,
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: onVerify,
                child: const Text(
                  'Verify & download a report without signing in ↗',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 30),
        Expanded(
          child: Stack(
            children: [
              Container(
                height: 430,
                decoration: BoxDecoration(
                  color: const Color(0xffedf0e7),
                  borderRadius: BorderRadius.circular(240),
                ),
                child: ProductArtwork(product: product, animate: true),
              ),
              Positioned(
                top: 24,
                right: 35,
                child: Text(
                  'THE SELECT EDIT — 01',
                  style: const TextStyle(
                    fontSize: 8,
                    letterSpacing: 1.3,
                    color: muted,
                  ),
                ),
              ),
              Positioned(
                bottom: 30,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    const Text(
                      'A CLOSER LOOK',
                      style: TextStyle(
                        fontSize: 8,
                        letterSpacing: 1.6,
                        color: muted,
                      ),
                    ),
                    TextButton(
                      onPressed: onProduct,
                      child: Text('${product.name} ↗', style: display(28)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
