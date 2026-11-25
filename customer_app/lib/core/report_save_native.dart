import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

Future<void> savePdf(Uint8List bytes, String name) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    await const MethodChannel('com.gtsc.customer/reports')
        .invokeMethod<bool>('savePdf', {'bytes': bytes, 'name': name});
    return;
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
      fileNameOverrides: [name],
      title: 'GTSC report',
      sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1),
    ),
  );
}
