import 'package:flutter/material.dart';

import '../ui/design.dart';
import 'owner_app.dart';

class OwnerSettingsScreen extends StatefulWidget {
  const OwnerSettingsScreen({super.key});
  @override
  State<OwnerSettingsScreen> createState() => _OwnerSettingsScreenState();
}

class _OwnerSettingsScreenState extends State<OwnerSettingsScreen> {
  final fields = <String, TextEditingController>{};
  bool initialized = false,
      paymentEnabled = false,
      deliveryEnabled = false,
      emailLive = false,
      checked = false,
      busy = false;
  String host = 'smtp.hostinger.com';
  TextEditingController control(String key) =>
      fields.putIfAbsent(key, () => TextEditingController());
  String value(String key) => control(key).text.trim();
  int amount(String key) => ((double.tryParse(value(key)) ?? 0) * 100).round();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final data = OwnerScope.of(context).settings;
    final p = data['payment'] ?? {},
        d = data['delivery'] ?? {},
        e = data['email'] ?? {};
    control('upi').text = p['upi_id'] ?? '';
    control('payee').text = p['payee_name'] ?? '';
    control('mcc').text = p['mcc'] ?? '';
    control('shipping').text = ((d['flat_paise'] ?? 15000) / 100)
        .toStringAsFixed(2);
    control('free').text = ((d['free_above_paise'] ?? 1000000) / 100)
        .toStringAsFixed(2);
    control('email').text = e['username'] ?? '';
    control('limit').text = '${e['daily_limit'] ?? 90}';
    host = e['host'] == 'smtp.titan.email'
        ? 'smtp.titan.email'
        : 'smtp.hostinger.com';
    paymentEnabled = p['enabled'] == true;
    deliveryEnabled = d['enabled'] == true;
    emailLive = e['live'] == true;
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget input(
    String key,
    String label, {
    bool secret = false,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      controller: control(key),
      decoration: field(label),
      obscureText: secret,
      enableSuggestions: !secret,
      autocorrect: !secret,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
    ),
  );
  Future<void> publish() async {
    if (!checked) {
      notice(
        context,
        'Confirm that you checked the business receiving and email details.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      final s = OwnerScope.of(context);
      await s.request(
        '/settings',
        body: {
          'current_password': control('owner_password').text,
          'bank_checked': checked,
          'payment': {
            'enabled': paymentEnabled,
            'upi_id': value('upi').isEmpty ? null : value('upi'),
            'payee_name': value('payee').isEmpty ? null : value('payee'),
            'mcc': value('mcc').isEmpty ? null : value('mcc'),
          },
          'delivery': {
            'enabled': deliveryEnabled,
            'flat_paise': amount('shipping'),
            'free_above_paise': amount('free'),
          },
          'email': {
            'live': emailLive,
            'host': host,
            'username': value('email').isEmpty ? null : value('email'),
            'password': control('mail_password').text.isEmpty
                ? null
                : control('mail_password').text,
            'daily_limit': int.tryParse(value('limit')) ?? 90,
          },
        },
      );
      control('mail_password').clear();
      control('owner_password').clear();
      await s.refresh();
      if (mounted) {
        setState(() => checked = false);
        notice(
          context,
          'Settings published. The app and website will use these details.',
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
    final s = OwnerScope.of(c);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Business settings', style: TextStyle(fontSize: 15)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(25),
            children: [
              eyebrow('One store, always in sync'),
              const SizedBox(height: 19),
              Text('The details\nbehind every order.', style: display(42)),
              const SizedBox(height: 20),
              const Text(
                'Publish changes here to update the customer app and website. Existing order QR details stay attached to their original payee.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.8),
              ),
              if (s.demo) ...[
                const SizedBox(height: 16),
                Container(
                  color: tile,
                  padding: const EdgeInsets.all(15),
                  child: const Text(
                    'Demo payments remain non-payable. Enabling live email will send real codes once valid mailbox details are saved.',
                    style: TextStyle(fontSize: 11, height: 1.8),
                  ),
                ),
              ],
              const SizedBox(height: 26),
              Text('Merchant UPI', style: display(28)),
              const SizedBox(height: 18),
              input('upi', 'Merchant UPI ID'),
              input('payee', 'Exact bank-registered payee name'),
              input('mcc', 'Bank-provided MCC (optional)', number: true),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Accept merchant UPI payments',
                  style: TextStyle(fontSize: 13),
                ),
                value: paymentEnabled,
                onChanged: (v) => setState(() => paymentEnabled = v),
              ),
              const SizedBox(height: 23),
              const Divider(),
              const SizedBox(height: 23),
              Text('Delivery', style: display(28)),
              const SizedBox(height: 18),
              input('shipping', 'Flat delivery charge in ₹', number: true),
              input(
                'free',
                'Free delivery above product subtotal in ₹',
                number: true,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Open checkout for delivery',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'Your team adds the courier tracking number and link to each dispatched order.',
                  style: TextStyle(fontSize: 10, height: 1.7),
                ),
                value: deliveryEnabled,
                onChanged: (v) => setState(() => deliveryEnabled = v),
              ),
              const SizedBox(height: 23),
              const Divider(),
              const SizedBox(height: 23),
              Text('Email sign-in', style: display(28)),
              const SizedBox(height: 18),
              DropdownButtonFormField(
                initialValue: host,
                decoration: field('Mailbox provider'),
                items: const [
                  DropdownMenuItem(
                    value: 'smtp.hostinger.com',
                    child: Text('Hostinger Email'),
                  ),
                  DropdownMenuItem(
                    value: 'smtp.titan.email',
                    child: Text('Titan Email'),
                  ),
                ],
                onChanged: (v) => host = v!,
              ),
              const SizedBox(height: 17),
              input('email', 'Full sending mailbox address'),
              input(
                'mail_password',
                s.settings['email']?['password_configured'] == true
                    ? 'New mailbox password (blank keeps current)'
                    : 'Mailbox or provider app password',
                secret: true,
              ),
              input('limit', 'Maximum OTP emails per 24 hours', number: true),
              const Text(
                'For a mailbox with a 100-email allowance, start with 90 OTP emails to leave room for other messages. Confirm the actual allowance in hPanel.',
                style: TextStyle(fontSize: 11, color: muted, height: 1.8),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Send live email OTP',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'Uses the saved mailbox. Test codes disappear from customer screens.',
                  style: TextStyle(fontSize: 10, height: 1.7),
                ),
                value: emailLive,
                onChanged: (v) => setState(() => emailLive = v),
              ),
              const SizedBox(height: 25),
              if (!s.demo)
                input(
                  'owner_password',
                  'Confirm your owner password',
                  secret: true,
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'I checked that these receiving and email details belong to GTSC.',
                  style: TextStyle(fontSize: 12, height: 1.6),
                ),
                value: checked,
                onChanged: (v) => setState(() => checked = v == true),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                'Publish business settings',
                busy: busy,
                onPressed: publish,
              ),
              const SizedBox(height: 35),
            ],
          ),
        ),
      ),
    );
  }
}
