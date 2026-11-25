import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const demoMode = bool.fromEnvironment('GTSC_DEMO', defaultValue: false);
const configuredApiBase = String.fromEnvironment(
  'GTSC_API_URL',
  defaultValue: '',
);
String get apiBase => configuredApiBase.isNotEmpty
    ? configuredApiBase
    : kIsWeb
    ? '${Uri.base.origin}/api/v1'
    : 'https://gtscshop.com/api/v1';

class Product {
  final int id, price;
  int stock;
  final String name, slug, category, description, color, shape;
  final Map<String, dynamic> specs;
  final String? report;
  final List<String> images;
  Product.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      price = j['price_paise'],
      stock = j['stock'],
      name = j['name'],
      slug = j['slug'],
      category = j['category'],
      description = j['description'],
      color = j['color_hex'],
      shape = j['shape'],
      specs = Map<String, dynamic>.from(j['specifications']),
      report = j['report_number'],
      images = List<String>.from(j['images'] ?? const []);
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class Store extends ChangeNotifier {
  final http.Client client;
  final bool demo;
  final FlutterSecureStorage secure;
  Store({
    http.Client? client,
    this.demo = demoMode,
    this.secure = const FlutterSecureStorage(),
  }) : client = client ?? http.Client();
  List<Product> products = [];
  Map<String, dynamic>? user;
  List<Map<String, dynamic>> reports = [], claims = [], orders = [];
  final Map<int, int> cart = {};
  final Set<int> wishes = {};
  bool loading = true;
  bool browsing = kIsWeb;
  int destination = 0;
  bool resumeBag = false;
  String? resumeReport;
  bool get preview => demo || config['demo'] == true;
  bool get demoOtp => demo || config['email_otp_demo'] == true;
  void browse() {
    browsing = true;
    notifyListeners();
  }

  void startSignIn({int section = 0, bool bag = false, String? report}) {
    destination = section;
    resumeBag = bag;
    resumeReport = report;
    browsing = false;
    notifyListeners();
  }

  String? error, token;
  Map<String, dynamic> config = {};
  SharedPreferences? prefs;
  String? challenge, previewCode;
  DateTime? codeExpiry;
  String? pendingOrderKey;
  int demoAttempts = 0;

  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final r = http.Request(method, Uri.parse('$apiBase$path'));
    r.headers.addAll({
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-GTSC-Client': kIsWeb ? 'web' : 'android',
      if (token != null) 'Authorization': 'Bearer $token',
    });
    if (body != null) r.body = jsonEncode(body);
    http.Response response;
    try {
      response = await http.Response.fromStream(
        await client.send(r).timeout(const Duration(seconds: 25)),
      );
    } catch (_) {
      throw ApiException(
        'The service is unavailable. Check your internet connection and try again.',
      );
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw ApiException(
        'The service is unavailable. Please try again shortly.',
      );
    }
    if (response.statusCode >= 400) {
      if (response.statusCode == 401) {
        user = null;
        token = null;
        if (!kIsWeb) await secure.delete(key: 'gtsc_token');
        notifyListeners();
      }
      throw ApiException(data['message'] ?? 'Please try again.');
    }
    return data;
  }

  Future<void> initialize() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(
        prefs!.getString('gtsc_cart') ?? '{}',
      ) as Map<String, dynamic>;
      cart.addAll(saved.map((k, v) => MapEntry(int.parse(k), v as int)));
      wishes.addAll((prefs!.getStringList('gtsc_wishes') ?? []).map(int.parse));
      if (demo) {
        final data = jsonDecode(
          (await rootBundle.loadString('assets/demo/catalog.json'))
              .replaceFirst('\uFEFF', ''),
        );
        products = (data['data'] as List)
            .map((j) => Product.fromJson(j))
            .toList();
        final raw = prefs!.getString('gtsc_demo_user');
        if (raw != null) user = jsonDecode(raw);
        orders = (jsonDecode(
          prefs!.getString('gtsc_demo_orders') ?? '[]',
        ) as List).map((e) => Map<String, dynamic>.from(e)).toList();
        config = {'demo': true};
      } else {
        if (!kIsWeb) token = await secure.read(key: 'gtsc_token');
        final data = await request('/products');
        products = (data['data'] as List)
            .map((j) => Product.fromJson(j))
            .toList();
        config = await request('/config');
        if (kIsWeb || token != null) {
          try {
            user = (await request('/me'))['user'];
          } catch (_) {
            token = null;
          }
        }
      }
      cart.removeWhere((id, _) => !products.any((p) => p.id == id));
      if (user != null) await refreshAccount();
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> sendOtp(String identifier) async {
    identifier = identifier.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(identifier)) {
      throw ApiException('Enter your email address.');
    }
    if (demo) {
      challenge = identifier;
      previewCode = (100000 + Random.secure().nextInt(900000)).toString();
      codeExpiry = DateTime.now().add(const Duration(minutes: 5));
      demoAttempts = 0;
    } else {
      final r = await request(
        '/auth/otp',
        method: 'POST',
        body: {'identifier': identifier},
      );
      challenge = r['challenge_id'];
      previewCode = r['demo_code'];
    }
    notifyListeners();
  }

  Future<void> verifyOtp(String code) async {
    if (demo) {
      demoAttempts++;
      if (code != previewCode ||
          codeExpiry == null ||
          DateTime.now().isAfter(codeExpiry!) ||
          demoAttempts > 5) {
        throw ApiException('This code is incorrect or expired.');
      }
      user = {
        'id': 1,
        'name': '',
        'email': challenge!.contains('@') ? challenge : null,
        'phone': challenge!.contains('@') ? null : challenge,
      };
      previewCode = null;
      codeExpiry = null;
    } else {
      final r = await request(
        '/auth/verify',
        method: 'POST',
        body: {'challenge_id': challenge, 'code': code},
      );
      user = r['user'];
      token = r['token'];
      if (!kIsWeb) await secure.write(key: 'gtsc_token', value: token);
    }
    await persist();
    await refreshAccount();
    notifyListeners();
  }

  Future<void> saveProfile(String name) async {
    if (name.trim().length < 2) throw ApiException('Please enter your name.');
    if (demo) {
      user!['name'] = name.trim();
    } else {
      user = (await request(
        '/me',
        method: 'PATCH',
        body: {'name': name.trim()},
      ))['user'];
    }
    await persist();
    notifyListeners();
  }

  Future<void> logout() async {
    if (!demo && (kIsWeb || token != null)) {
      await request('/auth/logout', method: 'POST');
    }
    user = null;
    token = null;
    reports = [];
    claims = [];
    orders = [];
    if (!kIsWeb) await secure.delete(key: 'gtsc_token');
    browsing = kIsWeb;
    await prefs?.remove('gtsc_demo_user');
    notifyListeners();
  }

  Future<void> refreshAccount() async {
    if (user == null) {
      await refreshCatalogue();
      return;
    }
    if (demo) {
      final r = jsonDecode(
        (await rootBundle.loadString('assets/demo/report.json'))
            .replaceFirst('\uFEFF', ''),
      );
      reports = [Map<String, dynamic>.from(r['data'])];
      for (final number
          in prefs!.getStringList('gtsc_demo_saved_reports') ?? <String>[]) {
        if (!reports.any((report) => report['number'] == number)) {
          reports.add(await lookup(number));
        }
      }
    } else {
      final r = await request('/my/reports');
      reports = (r['data'] as List)
          .map((j) => Map<String, dynamic>.from(j))
          .toList();
      claims = (r['claims'] as List)
          .map((j) => Map<String, dynamic>.from(j))
          .toList();
      orders = ((await request('/orders'))['data'] as List)
          .map((j) => Map<String, dynamic>.from(j))
          .toList();
      products = ((await request('/products'))['data'] as List)
          .map((j) => Product.fromJson(j))
          .toList();
      cart.removeWhere((id, _) => !products.any((p) => p.id == id));
    }
    notifyListeners();
  }

  Future<void> refreshCatalogue() async {
    if (demo) return;
    products = ((await request('/products'))['data'] as List)
        .map((j) => Product.fromJson(j))
        .toList();
    cart.removeWhere((id, _) => !products.any((p) => p.id == id));
    config = await request('/config');
    await persist();
    notifyListeners();
  }

  Future<Map<String, dynamic>> lookup(String number) async {
    final normalized = number.trim().toUpperCase();
    if (demo) {
      final entries = jsonDecode(
        await rootBundle.loadString('assets/demo/reports.json'),
      ) as List;
      final record = entries
          .where((r) => r['number'] == normalized)
          .firstOrNull;
      if (record == null) {
        throw ApiException('No report found for that number.');
      }
      return Map<String, dynamic>.from(record);
    }
    return Map<String, dynamic>.from(
      (await request(
        '/reports/lookup?number=${Uri.encodeComponent(normalized)}',
      ))['data'],
    );
  }

  Future<void> saveReport(String number) async {
    if (user == null) {
      throw ApiException('Sign in to add a report to your account.');
    }
    final normalized = number.trim().toUpperCase();
    if (demo) {
      await lookup(normalized);
      final saved =
          (prefs!.getStringList('gtsc_demo_saved_reports') ?? <String>[])
              .toSet()
            ..add(normalized);
      await prefs!.setStringList('gtsc_demo_saved_reports', saved.toList());
    } else {
      await request(
        '/my/reports',
        method: 'POST',
        body: {'number': normalized},
      );
    }
    await refreshAccount();
  }

  Future<void> claimReport(String number, String evidence) async {
    if (evidence.trim().length < 10) {
      throw ApiException('Add purchase details for GTSC to review.');
    }
    if (demo) {
      await lookup(number);
      if (claims.any((c) => c['number'] == number.trim().toUpperCase())) {
        throw ApiException('This claim is already under review.');
      }
      claims.add({'number': number.trim().toUpperCase(), 'status': 'pending'});
    } else {
      await request(
        '/my/report-claims',
        method: 'POST',
        body: {'number': number, 'evidence': evidence},
      );
    }
    if (!demo) await refreshAccount();
    notifyListeners();
  }

  void add(Product p) {
    final n = cart[p.id] ?? 0;
    if (n >= p.stock) {
      throw ApiException('You have added the available quantity.');
    }
    cart[p.id] = n + 1;
    pendingOrderKey = null;
    persist();
    notifyListeners();
  }

  void quantity(Product p, int delta) {
    final n = (cart[p.id] ?? 0) + delta;
    if (n <= 0) {
      cart.remove(p.id);
    } else {
      cart[p.id] = min(n, p.stock);
    }
    pendingOrderKey = null;
    persist();
    notifyListeners();
  }

  void wish(int id) {
    wishes.contains(id) ? wishes.remove(id) : wishes.add(id);
    persist();
    notifyListeners();
  }

  int get bagCount => cart.values.fold(0, (a, b) => a + b);
  Future<void> finishPaidOrder() async {
    cart.clear();
    pendingOrderKey = null;
    await persist();
    notifyListeners();
  }

  int get subtotal => cart.entries.fold(
    0,
    (a, e) => a + products.firstWhere((p) => p.id == e.key).price * e.value,
  );
  Future<void> persist() async {
    await prefs?.setString(
      'gtsc_cart',
      jsonEncode(cart.map((k, v) => MapEntry(k.toString(), v))),
    );
    await prefs?.setStringList('gtsc_wishes', wishes.map((e) => '$e').toList());
    if (demo) {
      if (user != null) {
        await prefs?.setString('gtsc_demo_user', jsonEncode(user));
      }
      await prefs?.setString('gtsc_demo_orders', jsonEncode(orders));
    }
  }

  String uuid() {
    final r = Random.secure();
    final b = List.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 15) | 64;
    b[8] = (b[8] & 63) | 128;
    final h = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<Map<String, dynamic>> createOrder(
    Map<String, String> address, {
    String? couponCode,
  }) async {
    if (cart.isEmpty) throw ApiException('Your bag is empty.');
    pendingOrderKey ??= uuid();
    if (demo) {
      final shipping = subtotal >= 1000000 ? 0 : 15000;
      final code = (couponCode ?? '').trim().toUpperCase();
      if (code.isNotEmpty && code != 'DEMO10') {
        throw ApiException('Use DEMO10 in the offline preview.');
      }
      final discount = code == 'DEMO10' ? subtotal ~/ 10 : 0;
      final now = DateTime.now().toIso8601String();
      final o = <String, dynamic>{
        'number':
            'DEMO-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}',
        'status': 'awaiting_payment',
        'payment_status': 'pending',
        'subtotal_paise': subtotal,
        'shipping_paise': shipping,
        'discount_paise': discount,
        'coupon_code': code.isEmpty ? null : code,
        'total_paise': subtotal + shipping - discount,
        'address': address,
        'created_at': now,
        'items': cart.entries
            .map(
              (e) => {
                'product_id': e.key,
                'name': products.firstWhere((p) => p.id == e.key).name,
                'quantity': e.value,
                'unit_price_paise': products
                    .firstWhere((p) => p.id == e.key)
                    .price,
              },
            )
            .toList(),
        'events': [
          {
            'status': 'awaiting_payment',
            'message': 'Demo order created. No money has been collected.',
            'created_at': now,
          },
        ],
      };
      orders.insert(0, o);
      await persist();
      return o;
    }
    return Map<String, dynamic>.from(
      (await request(
        '/orders',
        method: 'POST',
        body: {
          'idempotency_key': pendingOrderKey,
          'items': cart.entries
              .map((e) => {'product_id': e.key, 'quantity': e.value})
              .toList(),
          'address': address,
          'coupon_code': couponCode,
        },
      ))['data'],
    );
  }

  Future<void> demoPay(String number) async {
    if (demo) {
      final o = orders.firstWhere((o) => o['number'] == number);
      if (o['payment_status'] == 'paid') return;
      for (final item in o['items'] as List) {
        final product = products
            .where((p) => p.id == item['product_id'])
            .firstOrNull;
        if (product != null) {
          product.stock = max(0, product.stock - (item['quantity'] as int));
        }
      }
      o['status'] = 'confirmed';
      o['payment_status'] = 'paid';
      (o['events'] as List).add({
        'status': 'confirmed',
        'message':
            'Demo order confirmed. No payment collected; no shipment booked.',
        'created_at': DateTime.now().toIso8601String(),
      });
    } else if (config['demo'] == true) {
      await request('/orders/$number/demo-payment', method: 'POST');
    } else {
      throw ApiException('Use the secure payment checkout.');
    }
    cart.clear();
    pendingOrderKey = null;
    await persist();
    if (!demo) await refreshAccount();
    notifyListeners();
  }

  Future<Map<String, dynamic>> upiDetails(Map<String, dynamic> order) async {
    if (demo) {
      return {
        'demo': true,
        'amount_paise': order['total_paise'],
        'order_number': order['number'],
        'payee': 'GTSC demonstration',
        'upi_id': null,
        'upi_uri': null,
        'expires_at': DateTime.parse(order['created_at'])
            .add(const Duration(minutes: 20))
            .toIso8601String(),
        'qr_payload':
            'GTSC DEMO | ${order['number']} | INR ${(order['total_paise'] / 100).toStringAsFixed(2)} | NOT PAYABLE',
      };
    }
    return request('/orders/${order['number']}/upi');
  }

  Future<void> submitUpiReference(String number, String reference) async {
    if (!RegExp(r'^[0-9]{12}$').hasMatch(reference.trim())) {
      throw ApiException(
        'Enter the 12-digit UPI reference from your payment app.',
      );
    }
    if (demo) {
      final o = orders.firstWhere((o) => o['number'] == number);
      o['status'] = 'awaiting_verification';
      o['payment_status'] = 'submitted';
      (o['events'] as List).add({
        'status': 'awaiting_verification',
        'message': 'Demo reference received. Waiting for the owner to verify receipt. No money collected.',
        'created_at': DateTime.now().toIso8601String(),
      });
      await persist();
    } else {
      await request(
        '/orders/$number/upi-reference',
        method: 'POST',
        body: {'reference': reference.trim()},
      );
      await refreshAccount();
    }
    await finishPaidOrder();
  }

  Future<void> serviceRequest(String number, String type, String reason) async {
    if (reason.trim().length < 10) {
      throw ApiException('Please tell us a little more about your request.');
    }
    if (!demo) {
      await request(
        '/orders/$number/requests',
        method: 'POST',
        body: {'type': type, 'reason': reason},
      );
    }
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }
}
