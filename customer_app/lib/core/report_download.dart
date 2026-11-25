import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'report_save_native.dart'
    if (dart.library.js_interop) 'report_save_web.dart';
import 'store.dart';

Future<Uint8List> reportPdfBytes(
  Store store,
  Map<String, dynamic> report,
) async {
  if (report['status'] != 'active') {
    throw ApiException('Downloads are unavailable for this report.');
  }
  final String name = '${report['number']}.pdf';
  Uint8List bytes;
  if (store.demo) {
    final asset = await rootBundle.load('assets/demo/$name');
    bytes = asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
  } else {
    final path = report['pdf_url'] ?? report['certificate_url'];
    if (path == null) {
      throw ApiException('No digital copy is available for this report yet.');
    }
    final url = Uri.parse(apiBase).resolve(path);
    final response = await http.get(url).timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw ApiException(
        'This digital copy is unavailable. Please verify the report again.',
      );
    }
    bytes = response.bodyBytes;
  }
  if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
    throw ApiException(
      'This digital copy is not a valid PDF. Please contact GTSC.',
    );
  }
  return bytes;
}

Future<void> downloadReport(Store store, Map<String, dynamic> report) async {
  await savePdf(await reportPdfBytes(store, report), '${report['number']}.pdf');
}
