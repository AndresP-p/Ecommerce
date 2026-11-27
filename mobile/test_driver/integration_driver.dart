import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final flow = Platform.environment['ANDROID_ACCEPTANCE_FLOW'] ?? 'history';
  if (!{
    'history',
    'shopping',
    'checkout',
    'catalog-image',
    'editorial',
    'physical',
    'catalog-browser',
  }.contains(flow)) {
    throw ArgumentError('Invalid acceptance flow');
  }
  final directory = Directory('../artifacts/android');
  await directory.create(recursive: true);
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      if (!RegExp(r'^[a-z-]+$').hasMatch(name)) return false;
      await File('${directory.path}/$name.png').writeAsBytes(bytes);
      return true; // Capture succeeded; visual approval is a separate review.
    },
    responseDataCallback: (data) async {
      if (flow == 'physical' && data != null) {
        await File('${directory.path}/physical-performance.json')
            .writeAsString(jsonEncode(data));
      }
      await File(
        '${directory.path}/integration-$flow.json',
      ).writeAsString(jsonEncode(data?['acceptance'] ?? {'incomplete': true}));
    },
  );
}
