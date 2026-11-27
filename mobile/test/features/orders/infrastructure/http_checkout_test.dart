import 'dart:convert';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/orders/application/checkout.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';
import 'package:ecommerce_mobile/features/orders/infrastructure/http_checkout.dart';

void main() {
  const session = Session('access-secret', 'refresh-secret', 3600);
  const operation = '4a2b581d-3bd3-41ba-8a30-c77155701983';
  final endpoint = ApiEndpoint('https://shop.example/mobile/api');
  for (final item in [
    (401, CheckoutFailureKind.unauthorized),
    (429, CheckoutFailureKind.throttled),
    (409, CheckoutFailureKind.reviewRequired),
  ]) {
    test(
      'HTTP ${item.$1} remains an explicit failure, never confirmation',
      () async {
        final client = MockClient((_) async => http.Response('', item.$1));
        addTearDown(client.close);
        await expectLater(
          HttpCheckout(client, endpoint).retry(session, operation),
          throwsA(
            isA<CheckoutFailure>().having(
              (error) => error.kind,
              'kind',
              item.$2,
            ),
          ),
        );
      },
    );
  }
  test('definitive rejection is terminal and is not represented as a lost response', () async {
    final client = MockClient((_) async => http.Response('', 422));
    addTearDown(client.close);
    expect(
      (await HttpCheckout(client, endpoint).retry(session, operation)).state,
      CheckoutState.rejected,
    );
  });
  test('invalid operation and invalid cart never send a request', () {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('', 200);
    });
    addTearDown(client.close);
    final gateway = HttpCheckout(client, endpoint);
    expect(() => gateway.retry(session, '../../foreign'), throwsArgumentError);
    expect(
      () => gateway.confirm(session, operation, [
        const CheckoutLine(7, 0),
      ], 'accepted'),
      throwsArgumentError,
    );
    expect(calls, 0);
  });
  test(
    'a status response for another operation cannot confirm this purchase',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'operationId': '00000000-0000-4000-8000-000000000001',
            'state': 'Confirmed',
            'order': {'id': 42, 'reference': 'S42', 'state': 'sale'},
          }),
          200,
        ),
      );
      addTearDown(client.close);
      await expectLater(
        HttpCheckout(client, endpoint).status(session, operation),
        throwsA(isA<CheckoutFailure>()),
      );
    },
  );
  testWidgets(
    'timeout aborts the owned request and preserves pending operation',
    (tester) async {
      final client = _WaitingClient();
      addTearDown(client.close);
      final result = HttpCheckout(client, endpoint).retry(session, operation);
      await tester.pump();
      await tester.pump(const Duration(seconds: 21));
      expect((await result).state, CheckoutState.pending);
      expect(client.aborted, isTrue);
    },
  );
  test(
    'quote preserves configured prefix and takes native precision',
    () async {
      final gateway = HttpCheckout(
        MockClient((request) async {
          expect(request.url.path, '/mobile/api/checkout/quote');
          expect(request.headers['Authorization'], 'Bearer access-secret');
          expect(jsonDecode(request.body), {
            'lines': [
              {'productId': 7, 'quantity': 2},
            ],
          });
          return http.Response(
            jsonEncode({
              'currency': 'KWD',
              'precision': 3,
              'untaxed': 20,
              'tax': 3.125,
              'total': 23.125,
              'acceptanceToken': 'protected-acceptance',
              'expiresAt': '2026-12-01T00:00:00Z',
            }),
            200,
          );
        }),
        endpoint,
      );
      final quote = await gateway.quote(session, [const CheckoutLine(7, 2)]);
      expect(quote.precision, 3);
      expect(quote.total, 23.125);
      expect(quote.expiresAt.isUtc, isTrue);
    },
  );
  test('lost confirmation response is pending with same operation, never auto-retried', () async {
    var calls = 0;
    final gateway = HttpCheckout(
      MockClient((request) async {
        calls++;
        expect(jsonDecode(request.body)['operationId'], operation);
        throw http.ClientException('connection lost');
      }),
      endpoint,
    );
    final result = await gateway.confirm(session, operation, [
      const CheckoutLine(7, 2),
    ], 'accepted');
    expect(result.state, CheckoutState.pending);
    expect(result.operationId, operation);
    expect(calls, 1);
  });
  test('retry sends neither a new cart nor another price token', () async {
    final gateway = HttpCheckout(
      MockClient((request) async {
        expect(
          request.url.path,
          '/mobile/api/checkout/operations/$operation/retry',
        );
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), isEmpty);
        return http.Response(
          jsonEncode({'id': 42, 'reference': 'S42', 'state': 'sale'}),
          200,
        );
      }),
      endpoint,
    );
    final result = await gateway.retry(session, operation);
    expect(result.state, CheckoutState.confirmed);
    expect(result.receipt!.id, 42);
  });
  test(
    'foreign or missing operation is absent, not confirmed or pending',
    () async {
      final gateway = HttpCheckout(
        MockClient((_) async => http.Response('', 404)),
        endpoint,
      );
      expect(await gateway.status(session, operation), isNull);
    },
  );
  test('malformed success never becomes confirmed', () async {
    final gateway = HttpCheckout(
      MockClient(
        (_) async =>
            http.Response('{"id":0,"reference":"S42","state":"sale"}', 200),
      ),
      endpoint,
    );
    final result = await gateway.retry(session, operation);
    expect(result.state, CheckoutState.pending);
  });
}

final class _WaitingClient extends http.BaseClient {
  final pending = Completer<http.StreamedResponse>();
  bool aborted = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request is http.Abortable) {
      request.abortTrigger?.then((_) {
        aborted = true;
        if (!pending.isCompleted) {
          pending.completeError(http.RequestAbortedException(request.url));
        }
      });
    }
    return pending.future;
  }

  @override
  void close() {
    if (!pending.isCompleted) {
      pending.completeError(http.ClientException('Closed'));
    }
  }
}
