import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/account/infrastructure/http_accounts.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';

void main() {
  test(
    'editing the name sends only that field under the configured API prefix',
    () async {
      final client = MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(
          request.url.toString(),
          'https://shop.example/store/api/auth/me',
        );
        expect(request.headers['authorization'], 'Bearer buyer-token');
        expect(jsonDecode(request.body), {'name': 'Ana Rivera'});
        return http.Response(
          jsonEncode({
            'id': 'buyer-1',
            'name': 'Ana Rivera',
            'email': 'ana@example.test',
          }),
          200,
        );
      });
      addTearDown(client.close);
      final accounts = HttpAccounts(
        client,
        ApiEndpoint('https://shop.example/store/api'),
      );
      final saved = await accounts.saveName(
        const Session('buyer-token', 'refresh', 3600),
        'Ana Rivera',
      );
      expect(saved.id, 'buyer-1');
      expect(saved.name, 'Ana Rivera');
      expect(saved.email, 'ana@example.test');
    },
  );

  test('unauthorized logout cannot claim all devices were revoked', () async {
    final client = MockClient((_) async => http.Response('', 401));
    addTearDown(client.close);
    await expectLater(
      HttpAccounts(
        client,
        ApiEndpoint('https://shop.example/api'),
      ).logout(const Session('expired', 'refresh', 3600)),
      throwsA(
        isA<AuthFailure>().having(
          (e) => e.kind,
          'kind',
          AuthFailureKind.rejected,
        ),
      ),
    );
  });

  test(
    'refresh sends only renewal token in body and maps validated session',
    () async {
      final client = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://shop.example/store/api/auth/refresh',
        );
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'refreshToken': 'old-refresh'});
        expect(request.headers.containsKey('Authorization'), isFalse);
        return http.Response(
          '{"accessToken":"new-access","refreshToken":"new-refresh","expiresIn":3600}',
          200,
        );
      });
      addTearDown(client.close);
      final session = await HttpAccounts(
        client,
        ApiEndpoint('https://shop.example/store/api'),
      ).refresh('old-refresh');
      expect(session.accessToken, 'new-access');
      expect(session.refreshToken, 'new-refresh');
    },
  );
  test('refresh rejection differs from outage and malformed success', () async {
    for (final code in [200, 401, 429, 503]) {
      final client = MockClient((_) async => http.Response('{}', code));
      addTearDown(client.close);
      await expectLater(
        HttpAccounts(
          client,
          ApiEndpoint('https://shop.example/api'),
        ).refresh('refresh'),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.kind,
            'kind',
            code == 401
                ? AuthFailureKind.rejected
                : code == 429
                ? AuthFailureKind.throttled
                : AuthFailureKind.unavailable,
          ),
        ),
      );
    }
  });

  test('purchase identity comes from authenticated profile, never from email or token text', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), 'https://shop.example/store/api/auth/me');
      expect(request.headers['Authorization'], 'Bearer access');
      return http.Response('{"id":"server-buyer-id"}', 200);
    });
    addTearDown(client.close);
    expect(
      await HttpAccounts(
        client,
        ApiEndpoint('https://shop.example/store/api'),
      ).identify(const Session('access', 'refresh', 3600)),
      'server-buyer-id',
    );
  });
  test(
    'invalid or unauthorized profile cannot select a local purchase namespace',
    () async {
      for (final response in [
        http.Response('{}', 200),
        http.Response('{"id":" "}', 200),
        http.Response('', 401),
      ]) {
        final client = MockClient((_) async => response);
        addTearDown(client.close);
        await expectLater(
          HttpAccounts(
            client,
            ApiEndpoint('https://shop.example/api'),
          ).identify(const Session('access', 'refresh', 3600)),
          throwsA(isA<AuthFailure>()),
        );
      }
    },
  );
  test(
    'login sends credentials only in body, preserves prefix and maps session',
    () async {
      final client = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://shop.example/store/api/auth/login',
        );
        expect(jsonDecode(request.body), {
          'email': 'buyer@example.com',
          'password': 'secret',
        });
        return http.Response(
          '{"accessToken":"access","refreshToken":"refresh","expiresIn":3600}',
          200,
        );
      });
      addTearDown(client.close);
      final session = await HttpAccounts(
        client,
        ApiEndpoint('https://shop.example/store/api'),
      ).login(' buyer@example.com ', 'secret');
      expect(session.accessToken, 'access');
      expect(session.toString(), isNot(contains('access')));
    },
  );
  test(
    'login rejects malformed success and distinguishes throttling',
    () async {
      for (final code in [200, 401, 429, 503]) {
        final client = MockClient((_) async => http.Response('{}', code));
        addTearDown(client.close);
        await expectLater(
          HttpAccounts(
            client,
            ApiEndpoint('https://shop.example/api'),
          ).login('a@b.com', 'secret'),
          throwsA(
            isA<AuthFailure>().having(
              (failure) => failure.kind,
              'kind',
              code == 429
                  ? AuthFailureKind.throttled
                  : code == 401
                  ? AuthFailureKind.rejected
                  : AuthFailureKind.unavailable,
            ),
          ),
        );
      }
    },
  );
  test(
    'registration requires server confirmation and preserves password',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/auth/register');
        expect(jsonDecode(request.body), {
          'email': 'buyer@example.com',
          'password': ' KeepSpaces!42 ',
        });
        return http.Response('', 200);
      });
      addTearDown(client.close);
      await HttpAccounts(
        client,
        ApiEndpoint('https://shop.example/api'),
      ).register(' buyer@example.com ', ' KeepSpaces!42 ');
    },
  );
  test('logout sends bearer token only to the configured server', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), 'https://shop.example/api/auth/logout');
      expect(request.headers['Authorization'], 'Bearer access');
      return http.Response('', 200);
    });
    addTearDown(client.close);
    await HttpAccounts(
      client,
      ApiEndpoint('https://shop.example/api'),
    ).logout(const Session('access', 'refresh', 3600));
  });
}
