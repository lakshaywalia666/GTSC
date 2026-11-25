import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../core/store.dart' show apiBase, ApiException;

class OwnerStore extends ChangeNotifier {
  final http.Client client;
  final secure = const FlutterSecureStorage();
  OwnerStore({http.Client? client}) : client = client ?? http.Client();
  Map<String, dynamic>? user;
  Map<String, dynamic> dashboard = {}, settings = {};
  List<Map<String, dynamic>> products = [],
      categories = [],
      coupons = [],
      reports = [],
      orders = [],
      payments = [];
  bool loading = true, demo = false;
  String? error, token;
  String? challenge, previewCode;
  Map<String, String> get headers => {
    'Accept': 'application/json',
    'X-GTSC-Client': kIsWeb ? 'web' : 'android',
    if (token != null) 'Authorization': 'Bearer $token',
  };
  String url(String path) => Uri.parse(apiBase).resolve(path).toString();
  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    http.Response response;
    try {
      final uri = Uri.parse('$apiBase/owner$path');
      response = body == null
          ? await client
                .get(uri, headers: headers)
                .timeout(const Duration(seconds: 25))
          : await client
                .post(
                  uri,
                  headers: {...headers, 'Content-Type': 'application/json'},
                  body: jsonEncode(body),
                )
                .timeout(const Duration(seconds: 25));
    } catch (_) {
      throw ApiException(
        'The owner service is unavailable. Check the connection and try again.',
      );
    }
    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(jsonDecode(response.body));
    } catch (_) {
      throw ApiException('The owner service is not ready at this address yet.');
    }
    if (response.statusCode >= 400) {
      if (response.statusCode == 401) {
        user = null;
        token = null;
        if (!kIsWeb) await secure.delete(key: 'gtsc_owner_token');
        notifyListeners();
      }
      final errors = data['errors'] as Map?;
      String? validation;
      if (errors != null && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          validation = first.first.toString();
        }
      }
      throw ApiException(
        validation ?? data['message'] ?? 'Unable to save this change.',
      );
    }
    return data;
  }

  Future<void> initialize() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      demo = (await request('/config'))['demo'] == true;
      if (!kIsWeb) token = await secure.read(key: 'gtsc_owner_token');
      if (kIsWeb || token != null) {
        try {
          user = (await request('/me'))['user'];
        } on ApiException {
          user = null;
        }
      }
      if (user != null) await refresh();
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> login({
    String? email,
    String? password,
    bool sample = false,
  }) async {
    final result = await request(
      sample ? '/demo' : '/login',
      body: sample ? {} : {'email': email, 'password': password},
    );
    if (result['challenge_id'] != null) {
      challenge = result['challenge_id'];
      previewCode = result['demo_code'];
      notifyListeners();
      return;
    }
    await completeSignIn(result);
  }

  Future<void> verifyOwner(String code) async {
    final result = await request(
      '/verify',
      body: {'challenge_id': challenge, 'code': code},
    );
    await completeSignIn(result);
  }

  void resetChallenge() {
    challenge = null;
    previewCode = null;
    notifyListeners();
  }

  Future<void> completeSignIn(Map<String, dynamic> result) async {
    user = result['user'];
    challenge = null;
    previewCode = null;
    token = result['token'];
    if (!kIsWeb) await secure.write(key: 'gtsc_owner_token', value: token);
    await refresh();
    notifyListeners();
  }

  Future<void> logout() async {
    await request('/logout', body: {});
    user = null;
    token = null;
    if (!kIsWeb) await secure.delete(key: 'gtsc_owner_token');
    notifyListeners();
  }

  Future<void> refresh() async {
    final data = await Future.wait(
      [
        '/dashboard',
        '/products',
        '/categories',
        '/coupons',
        '/reports',
        '/orders',
        '/payments',
        '/settings',
      ].map((path) => request(path)),
    );
    dashboard = data[0];
    List<Map<String, dynamic>> rows(int index) => (data[index]['data'] as List)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    products = rows(1);
    categories = rows(2);
    coupons = rows(3);
    reports = rows(4);
    orders = rows(5);
    payments = rows(6);
    settings = data[7];
    notifyListeners();
  }

  Future<void> save(String kind, Map<String, dynamic> data, {int? id}) async {
    await request('/$kind${id == null ? '' : '/$id'}', body: data);
    await refresh();
  }

  Future<Map<String, dynamic>> upload(XFile image) async {
    final bytes = await image.readAsBytes();
    if (bytes.length > 8 * 1024 * 1024) {
      throw ApiException('Choose an image smaller than 8 MB.');
    }
    final req = http.MultipartRequest('POST', Uri.parse('$apiBase/owner/media'))
      ..headers.addAll(headers)
      ..files.add(
        http.MultipartFile.fromBytes('image', bytes, filename: image.name),
      );
    final res = await http.Response.fromStream(
      await client.send(req).timeout(const Duration(seconds: 40)),
    );
    Map<String, dynamic> data;
    try {
      data = Map<String, dynamic>.from(jsonDecode(res.body));
    } catch (_) {
      throw ApiException(
        'The photo could not be uploaded. Please try again with a JPG or PNG smaller than 8 MB.',
      );
    }
    if (res.statusCode != 201) {
      throw ApiException(data['message'] ?? 'The photo could not be uploaded.');
    }
    return Map<String, dynamic>.from(data['data']);
  }

  Future<Uint8List> reportPreview(int id) async {
    final response = await client
        .get(Uri.parse('$apiBase/owner/reports/$id/preview'), headers: headers)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw ApiException('The report preview could not be created.');
    }
    return response.bodyBytes;
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }
}
