import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gtsc_customer/core/store.dart';
import 'package:gtsc_customer/core/scope.dart';
import 'package:gtsc_customer/core/report_download.dart';
import 'package:gtsc_customer/core/report_save_native.dart' as native;
import 'package:gtsc_customer/screens/auth.dart';
import 'package:gtsc_customer/screens/library.dart';
import 'package:gtsc_customer/ui/gem_view.dart';
import 'package:gtsc_customer/owner/owner_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'an active report displays its gem photo and a revoked report hides it',
    (tester) async {
      final store = Store(demo: true);
      final report = <String, dynamic>{
        'number': '000001ab/2026',
        'status': 'active',
        'variety': 'Ruby',
        'photo_url': '/api/v1/reports/photo?number=000001ab%2F2026',
      };
      Widget page() => StoreScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: ReportCard(report)),
          ),
        ),
      );
      await tester.pumpWidget(page());
      expect(find.byType(Image), findsOneWidget);
      final photo = tester.widget<Image>(find.byType(Image));
      expect(
        (photo.image as NetworkImage).url,
        'https://gtscshop.com/api/v1/reports/photo?number=000001ab%2F2026',
      );
      expect(photo.semanticLabel, contains('000001ab/2026'));
      report['status'] = 'revoked';
      await tester.pumpWidget(page());
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
  test('email-only sign-in rejects a phone number and manual UPI never auto-confirms', () async {
    final store = Store(demo: true);
    await store.initialize();
    await expectLater(
      store.sendOtp('9876543210'),
      throwsA(isA<ApiException>()),
    );
    await store.sendOtp('manual@example.test');
    await store.verifyOtp(store.previewCode!);
    store.add(store.products.first);
    final order = await store.createOrder({
      'name': 'Test',
      'phone': '9876543210',
      'line1': 'Test address',
      'city': 'Pune',
      'state': 'Maharashtra',
      'pincode': '411001',
    }, couponCode: 'DEMO10');
    expect(order['discount_paise'], 285000);
    expect(order['total_paise'], 2565000);
    final details = await store.upiDetails(order);
    expect(details['upi_uri'], isNull);
    expect(details['qr_payload'], contains('NOT PAYABLE'));
    await store.submitUpiReference(order['number'], '123456789012');
    expect(store.orders.first['payment_status'], 'submitted');
    expect(store.orders.first['status'], 'awaiting_verification');
    expect(store.bagCount, 0);
    store.dispose();
  });
  test('owner validation presents the field error without exposing transport details', () async {
    final store = OwnerStore(
      client: MockClient(
        (_) async => http.Response(
          '{"message":"Invalid data","errors":{"payment.upi_id":["Enter a valid merchant UPI ID."]}}',
          422,
        ),
      ),
    );
    await expectLater(
      store.request('/settings', body: {}),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Enter a valid merchant UPI ID.',
        ),
      ),
    );
    store.dispose();
  });
  test(
    'saving a report requires sign-in and persists without duplicates',
    () async {
      final store = Store(demo: true);
      await store.initialize();
      await expectLater(
        store.saveReport('GTSC-DEMO-1002'),
        throwsA(isA<ApiException>()),
      );
      await store.sendOtp('save@example.test');
      await store.verifyOtp(store.previewCode!);
      await store.saveReport('GTSC-DEMO-1002');
      await store.saveReport('gtsc-demo-1002');
      expect(
        store.reports.where((r) => r['number'] == 'GTSC-DEMO-1002').length,
        1,
      );
      await store.refreshAccount();
      expect(store.reports.any((r) => r['number'] == 'GTSC-DEMO-1002'), isTrue);
      store.dispose();
    },
  );
  test(
    'Android PDF save passes bytes and filename to the document picker channel',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      const channel = MethodChannel('com.gtsc.customer/reports');
      var saves = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'savePdf');
            expect(call.arguments['name'], 'GTSC-DEMO-1001.pdf');
            expect(String.fromCharCodes(call.arguments['bytes']), '%PDF-1.4');
            saves++;
            return true;
          });
      try {
        await native.savePdf(
          Uint8List.fromList('%PDF-1.4'.codeUnits),
          'GTSC-DEMO-1001.pdf',
        );
        expect(saves, 1);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      }
    },
  );
  test(
    'guests can verify distinct reports and obtain matching PDF bytes',
    () async {
      final store = Store(demo: true);
      await store.initialize();
      expect(store.user, isNull);
      for (final id in ['GTSC-DEMO-1001', 'GTSC-DEMO-1002', 'GTSC-DEMO-2001']) {
        final report = await store.lookup(id.toLowerCase());
        expect(report['number'], id);
        expect(
          String.fromCharCodes((await reportPdfBytes(store, report)).take(5)),
          '%PDF-',
        );
      }
      expect(
        (await store.lookup('GTSC-DEMO-1002'))['variety'],
        'Blue Sapphire',
      );
      await expectLater(store.lookup('UNKNOWN'), throwsA(isA<ApiException>()));
      await expectLater(
        reportPdfBytes(store, {
          'number': 'GTSC-DEMO-1001',
          'status': 'revoked',
        }),
        throwsA(isA<ApiException>()),
      );
      store.startSignIn(section: 2, report: 'GTSC-DEMO-1002');
      expect(store.resumeReport, 'GTSC-DEMO-1002');
      store.dispose();
    },
  );
  test(
    'demo OTP verifies once, profile is required, and cart respects stock',
    () async {
      final store = Store(demo: true);
      await store.initialize();
      expect(store.error, isNull);
      expect(store.products.length, 8);
      await store.sendOtp('collector@example.test');
      final code = store.previewCode!;
      await expectLater(
        store.verifyOtp('000000'),
        throwsA(isA<ApiException>()),
      );
      await store.verifyOtp(code);
      expect(store.user!['name'], '');
      await expectLater(store.verifyOtp(code), throwsA(isA<ApiException>()));
      await store.saveProfile('Test Collector');
      expect(store.user!['name'], 'Test Collector');
      final gem = store.products.first;
      store.add(gem);
      expect(store.bagCount, 1);
      expect(() => store.add(gem), throwsA(isA<ApiException>()));
      store.quantity(gem, -1);
      expect(store.bagCount, 0);
      store.dispose();
    },
  );
  test(
    'demo checkout remains pending until confirmed and does not collect money',
    () async {
      final store = Store(demo: true);
      await store.initialize();
      await store.sendOtp('test@example.test');
      await store.verifyOtp(store.previewCode!);
      await store.saveProfile('Test');
      store.add(store.products.first);
      final order = await store.createOrder({
        'name': 'Test',
        'phone': '9876543210',
        'line1': 'Test address',
        'city': 'Pune',
        'state': 'Maharashtra',
        'pincode': '411001',
      });
      expect(order['payment_status'], 'pending');
      expect(order['total_paise'], 2850000);
      await store.demoPay(order['number']);
      expect(store.orders.first['payment_status'], 'paid');
      expect(store.bagCount, 0);
      expect(
        store.orders.first['events'].last['message'],
        contains('No payment collected'),
      );
      store.dispose();
    },
  );
  testWidgets(
    'welcome offers OTP and reduced-motion gem paints without errors',
    (tester) async {
      final store = Store(demo: true);
      await tester.runAsync(() => store.initialize());
      await tester.pumpWidget(
        StoreScope(
          store: store,
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: const WelcomeScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(GemView), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Send my code'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Send my code'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Verify a report without signing in'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Verify a report without signing in'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    },
  );
}
