import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/scope.dart';
import '../ui/design.dart';
import '../ui/gem_view.dart';
import '../ui/desktop_layout.dart';
import 'library.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final contact = TextEditingController(), code = TextEditingController();
  bool sent = false, busy = false;
  String? error;
  @override
  void dispose() {
    contact.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final store = StoreScope.of(context);
      if (!sent) {
        await store.sendOtp(contact.text);
        if (mounted) setState(() => sent = true);
      } else {
        await store.verifyOtp(code.text);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      body: SafeArea(
        child: AccessFrame(
          title: 'Your collection.\nAlways close.',
          copy: 'Discover meaningful pieces, keep your gemstone reports together, and make the collection yours.',
          label: 'Naturally extraordinary',
          child: ListView(
            shrinkWrap: wide,
            physics: wide ? const NeverScrollableScrollPhysics() : null,
            padding: const EdgeInsets.symmetric(horizontal: 29, vertical: 20),
            children: [
              if (!wide)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'GTSC',
                      style: const TextStyle(
                        fontSize: 25,
                        letterSpacing: 5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const VerifyScreen()),
                      ),
                      icon: const Icon(Icons.fact_check_outlined, size: 18),
                      label: const Text(
                        'Verify a report',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              if (!sent) ...[
                if (!wide) ...[
                  const SizedBox(height: 12),
                  const SizedBox(height: 230, child: GemView(animate: true)),
                  eyebrow('Your next extraordinary'),
                  const SizedBox(height: 20),
                  Text(
                    'A little closer\nto the extraordinary.',
                    style: display(44),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Discover meaningful pieces. Keep your reports close. Make the collection yours.',
                    style: TextStyle(fontSize: 12, color: muted, height: 1.8),
                  ),
                  const SizedBox(height: 26),
                ] else ...[
                  const SizedBox(height: 15),
                  eyebrow('Your personal collection'),
                  const SizedBox(height: 18),
                  Text('Welcome to GTSC.', style: display(36)),
                  const SizedBox(height: 14),
                  const Text(
                    'Sign in with a code sent to your email.',
                    style: TextStyle(fontSize: 13, color: muted, height: 1.7),
                  ),
                  const SizedBox(height: 26),
                ],
                TextField(
                  controller: contact,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: field('Email address', hint: 'you@email.com'),
                  onSubmitted: (_) => busy ? null : submit(),
                ),
                const SizedBox(height: 15),
                PrimaryButton('Send my code', busy: busy, onPressed: submit),
                if (store.demoOtp)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            contact.text = 'collector@gtsc.test';
                            submit();
                          },
                    child: const Text('Explore the sample account'),
                  ),
                const SizedBox(height: 18),
                const Text(
                  'One-time verification. No password to remember.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10, color: muted),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  'Verify a report without signing in',
                  secondary: true,
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const VerifyScreen()),
                  ),
                ),
                TextButton(
                  onPressed: store.browse,
                  child: const Text('Explore the collection as a guest'),
                ),
              ] else ...[
                SizedBox(height: wide ? 16 : 60),
                eyebrow('A small step, then you’re in'),
                const SizedBox(height: 20),
                Text('Check your\nemail.', style: display(49)),
                const SizedBox(height: 18),
                Text(
                  'Enter the six-digit code for ${contact.text}.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: muted,
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 30),
                if (store.previewCode != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 20),
                    color: tile,
                    child: Column(
                      children: [
                        const Text(
                          'LOCAL PREVIEW · NO MESSAGE SENT',
                          style: TextStyle(
                            fontSize: 8,
                            letterSpacing: 1,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          store.previewCode!,
                          style: const TextStyle(
                            fontSize: 25,
                            letterSpacing: 8,
                            color: forest,
                          ),
                        ),
                      ],
                    ),
                  ),
                TextField(
                  controller: code,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  style: const TextStyle(fontSize: 26, letterSpacing: 9),
                  decoration: field('Verification code', hint: '000000'),
                  onSubmitted: (_) => busy ? null : submit(),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  'Verify & continue',
                  busy: busy,
                  onPressed: submit,
                ),
                TextButton(
                  onPressed: () => setState(() {
                    sent = false;
                    code.clear();
                    error = null;
                  }),
                  child: const Text('Use a different contact'),
                ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 15),
                  child: Text(
                    error!,
                    style: const TextStyle(fontSize: 12, color: Colors.red),
                  ),
                ),
              if (store.preview)
                Padding(
                  padding: const EdgeInsets.only(top: 25),
                  child: Text(
                    'DEMO PREVIEW · SAMPLE COLLECTION\nNo payments or shipments',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 8,
                      letterSpacing: 1,
                      color: muted,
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

class ProfileSetup extends StatefulWidget {
  const ProfileSetup({super.key});
  @override
  State<ProfileSetup> createState() => _ProfileSetupState();
}

class _ProfileSetupState extends State<ProfileSetup> {
  final name = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(30),
            children: [
              eyebrow('Make yourself at home'),
              const SizedBox(height: 23),
              Text('What should\nwe call you?', style: display(50)),
              const SizedBox(height: 20),
              const Text(
                'A few personal details. A collection that feels like yours.',
                style: TextStyle(color: muted, fontSize: 12, height: 1.8),
              ),
              const SizedBox(height: 30),
              TextField(
                controller: name,
                autofillHints: const [AutofillHints.name],
                textCapitalization: TextCapitalization.words,
                maxLength: 80,
                decoration: field('Your name'),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                'Make it mine',
                busy: busy,
                onPressed: () async {
                  setState(() => busy = true);
                  try {
                    await StoreScope.of(context).saveProfile(name.text);
                  } catch (e) {
                    if (mounted) setState(() => error = e.toString());
                  } finally {
                    if (mounted) setState(() => busy = false);
                  }
                },
              ),
              if (error != null)
                Text(
                  error!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
