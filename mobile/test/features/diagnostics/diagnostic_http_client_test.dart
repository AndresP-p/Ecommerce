import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/diagnostics/domain/diagnostic_journal.dart';
import 'package:ecommerce_mobile/features/diagnostics/infrastructure/diagnostic_http_client.dart';

void main() {
  test(
    'records server failures without request or response contents',
    () async {
      final journal = DiagnosticJournal();
      final client = DiagnosticHttpClient(
        MockClient((_) async => http.Response('private body', 503)),
        journal,
      );
      addTearDown(client.close);
      final response = await client.get(
        Uri.parse('https://shop.test/?secret=abc'),
      );
      expect(response.statusCode, 503);
      final report = journal.export(at: DateTime.now());
      expect(report, isNot(contains('secret')));
      expect(report, isNot(contains('private')));
      expect(jsonDecode(report)['events'].single['code'], 'server');
    },
  );

  test(
    'preserves transport exception and records no exception message',
    () async {
      final journal = DiagnosticJournal();
      final error = http.ClientException('private transport detail');
      final client = DiagnosticHttpClient(
        MockClient((_) async => throw error),
        journal,
      );
      addTearDown(client.close);
      await expectLater(
        client.get(Uri.parse('https://shop.test')),
        throwsA(same(error)),
      );
      final report = journal.export(at: DateTime.now());
      expect(report, isNot(contains('private')));
      expect(jsonDecode(report)['events'].single['code'], 'transport');
    },
  );

  test('normal rejection is not classified as a server error', () async {
    final journal = DiagnosticJournal();
    final client = DiagnosticHttpClient(
      MockClient((_) async => http.Response('', 401)),
      journal,
    );
    addTearDown(client.close);
    await client.get(Uri.parse('https://shop.test'));
    expect(jsonDecode(journal.export(at: DateTime.now()))['events'], isEmpty);
  });
}
