import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/orders/application/order_reader.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';
import 'package:ecommerce_mobile/features/orders/infrastructure/http_order_reader.dart';

const session = Session('private-access', 'private-refresh', 3600);
final summary = {
  'id': 42,
  'reference': 'S42',
  'state': 'sale',
  'issuedAt': '2026-11-12T12:00:00Z',
  'currency': 'USD',
  'total': 11.5,
  'invoiceState': 'no',
  'previewProductId': 1,
};

void main() {
  test(
    'history filters encode UTC bounds and literal reference with prefix',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/store/api/orders');
        expect(
          request.url.queryParameters['issuedFrom'],
          '2026-01-01T05:00:00.000Z',
        );
        expect(
          request.url.queryParameters['issuedBefore'],
          '2026-01-02T05:00:00.000Z',
        );
        expect(request.url.queryParameters['reference'], 'S%_');
        expect(request.url.queryParameters['state'], 'sale');
        return http.Response('{"items":[],"totalCount":0}', 200);
      });
      addTearDown(client.close);
      await HttpOrderReader(
        client,
        ApiEndpoint('https://example.test/store/api/'),
      ).list(
        session,
        offset: 0,
        limit: 10,
        filter: OrderHistoryFilter(
          from: DateTime.parse('2026-01-01T00:00:00-05:00'),
          before: DateTime.parse('2026-01-02T00:00:00-05:00'),
          reference: ' S%_ ',
          state: 'sale',
        ),
      );
    },
  );

  test(
    'history uses bearer header and preserves prefix and authoritative detail',
    () async {
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer private-access');
        expect(request.url.toString(), isNot(contains('private-access')));
        if (request.url.path.endsWith('/42')) {
          return http.Response(
            jsonEncode({
              'header': summary,
              'untaxed': 10,
              'tax': 1.5,
              'lines': [
                {
                  'productId': 1,
                  'name': 'Café',
                  'quantity': 2,
                  'unitPrice': 5,
                  'discountPercent': 0,
                  'subtotal': 10,
                  'tax': 1.5,
                  'total': 11.5,
                },
              ],
              'transfers': [
                {'reference': 'OUT/1', 'state': 'assigned'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        expect(request.url.path, '/store/api/orders');
        expect(request.url.queryParameters, {'offset': '0', 'limit': '5'});
        return http.Response(
          jsonEncode({
            'items': [summary],
            'totalCount': 1,
          }),
          200,
        );
      });
      addTearDown(client.close);
      final reader = HttpOrderReader(
        client,
        ApiEndpoint('https://shop.example/store/api'),
      );
      final page = await reader.list(session, offset: 0, limit: 5);
      expect(page.items.single.reference, 'S42');
      expect(page.items.single.previewProductId, 1);
      final detail = await reader.find(session, 42);
      expect(detail!.header.total, 11.5);
      expect(detail.lines.single.name, 'Café');
      expect(detail.header.issuedAt.isUtc, isTrue);
      expect(() => detail.lines.clear(), throwsUnsupportedError);
    },
  );
  test(
    'unauthorized and malformed responses never become an empty history',
    () async {
      for (final entry in [
        (401, '', OrderFailureKind.unauthorized),
        (503, 'private error', OrderFailureKind.unavailable),
        (200, '{}', OrderFailureKind.unavailable),
        (200, '{"items":[],"totalCount":-1}', OrderFailureKind.unavailable),
      ]) {
        final client = MockClient(
          (_) async => http.Response(entry.$2, entry.$1),
        );
        addTearDown(client.close);
        await expectLater(
          HttpOrderReader(
            client,
            ApiEndpoint('https://shop.example/api'),
          ).list(session, offset: 0, limit: 5),
          throwsA(
            isA<OrderFailure>().having((error) => error.kind, 'kind', entry.$3),
          ),
        );
      }
    },
  );
  test('foreign or absent detail remains absent', () async {
    final client = MockClient((_) async => http.Response('', 404));
    addTearDown(client.close);
    expect(
      await HttpOrderReader(
        client,
        ApiEndpoint('https://shop.example/api'),
      ).find(session, 42),
      isNull,
    );
  });
}
