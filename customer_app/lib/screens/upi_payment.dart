import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/scope.dart';
import '../ui/design.dart';

class UpiPaymentScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  const UpiPaymentScreen({super.key, required this.order});
  @override
  State<UpiPaymentScreen> createState() => _UpiPaymentScreenState();
}

class _UpiPaymentScreenState extends State<UpiPaymentScreen> {
  final reference = TextEditingController();
  Map<String, dynamic>? details;
  String? error;
  bool started = false, busy = false, submitted = false;
  Timer? timer;
  bool get expired =>
      details?['expires_at'] != null &&
      DateTime.now().isAfter(DateTime.parse(details!['expires_at']));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) load();
      });
    }
  }

  Future<void> load() async {
    setState(() => error = null);
    try {
      final data = await StoreScope.of(context).upiDetails(widget.order);
      if (mounted) {
        setState(() => details = data);
        timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() {});
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  @override
  void dispose() {
    reference.dispose();
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          submitted ? 'Reference received' : 'Pay with UPI',
          style: const TextStyle(fontSize: 15),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(26),
            children: [
              if (submitted) ...[
                const SizedBox(height: 35),
                const Icon(Icons.fact_check_outlined, size: 52, color: forest),
                const SizedBox(height: 24),
                Text(
                  'A final check.\nThen it’s yours.',
                  style: display(43),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Your payment reference has been sent to GTSC. The owner will verify the bank receipt before confirming your order. Follow its status in Orders.',
                  style: TextStyle(color: muted, height: 1.8),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 30),
                PrimaryButton(
                  'Return to my collection',
                  onPressed: () =>
                      Navigator.popUntil(context, (r) => r.isFirst),
                ),
              ] else ...[
                eyebrow('Your selection, reserved'),
                const SizedBox(height: 18),
                Text('One last look.', style: display(43)),
                const SizedBox(height: 10),
                Text(
                  order['number'],
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
                const SizedBox(height: 25),
                ...(order['items'] as List).map(
                  (i) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${i['name']} × ${i['quantity']}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Text(rupees(i['unit_price_paise'] * i['quantity'])),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Delivery'),
                    Text(
                      order['shipping_paise'] == 0
                          ? 'Included'
                          : rupees(order['shipping_paise']),
                    ),
                  ],
                ),
                if ((order['discount_paise'] ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Coupon ${order['coupon_code']}'),
                        Text('− ${rupees(order['discount_paise'])}'),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      rupees(order['total_paise']),
                      style: const TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (error != null)
                  QuietEmpty(
                    title: 'Payment details are unavailable.',
                    copy: error!,
                    action: 'Try again',
                    onPressed: load,
                  )
                else if (details == null)
                  const Center(
                    child: CircularProgressIndicator(strokeWidth: 1.5),
                  )
                else ...[
                  if (!expired) ...[
                    Center(
                      child: Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(15),
                        child: QrImageView(
                          data: details!['qr_payload'],
                          size: 215,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      details!['demo'] == true
                          ? 'DEMO QR · NOT PAYABLE'
                          : 'Pay with any UPI app',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(details!['payee'], textAlign: TextAlign.center),
                    if (details!['upi_id'] != null)
                      SelectableText(
                        details!['upi_id'],
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    const SizedBox(height: 15),
                    if (details!['upi_uri'] != null)
                      PrimaryButton(
                        'Open a UPI app',
                        onPressed: () async {
                          try {
                            final opened = await launchUrl(
                              Uri.parse(details!['upi_uri']),
                              mode: LaunchMode.externalApplication,
                            );
                            if (!opened && context.mounted) {
                              notice(
                                context,
                                'Use another phone to scan the QR, or open your UPI app and use the payment details.',
                              );
                            }
                          } catch (_) {
                            if (context.mounted) {
                              notice(
                                context,
                                'Open your UPI app and scan this QR from another device.',
                              );
                            }
                          }
                        },
                      ),
                  ] else
                    const Text(
                      'This payment window has closed. Check the order before making a new payment. If you already paid, submit the reference below.',
                      style: TextStyle(color: muted, height: 1.7),
                    ),
                  const SizedBox(height: 22),
                  Text(
                    details!['demo'] == true
                        ? 'Enter a fictitious 12-digit reference to review the demo. No money is collected.'
                        : 'After paying, enter the 12-digit UPI reference shown in your payment app. A reference is checked against GTSC’s bank receipt.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: muted,
                      height: 1.8,
                    ),
                  ),
                  const SizedBox(height: 15),
                  TextField(
                    controller: reference,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(12),
                    ],
                    decoration: field('12-digit UPI transaction reference'),
                  ),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    details!['demo'] == true
                        ? 'Submit demo reference'
                        : 'I paid — submit for verification',
                    busy: busy,
                    onPressed: () async {
                      setState(() => busy = true);
                      try {
                        await StoreScope.of(
                          context,
                        ).submitUpiReference(order['number'], reference.text);
                        if (mounted) setState(() => submitted = true);
                      } catch (e) {
                        if (context.mounted) notice(context, e.toString());
                      } finally {
                        if (mounted) setState(() => busy = false);
                      }
                    },
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'GTSC never asks for your UPI PIN or banking OTP.',
                    style: TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
