import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/account/application/session.dart';
import 'package:ecommerce_mobile/features/account/application/account_sessions.dart';

const _scope = 'https://shop.example/store/api/';
const _session = Session('access', 'new-refresh', 3600);
void main() {
  test(
    'restore proves session by renewal and persists only its renewed token',
    () async {
      final vault = _Vault()..value = 'old-refresh';
      final sessions = _sessions(
        vault,
        renew: (token) async {
          expect(token, 'old-refresh');
          return _session;
        },
      );
      expect(await sessions.restore(), same(_session));
      expect(vault.value, 'new-refresh');
      expect(vault.scopes.every((s) => s == _scope), isTrue);
    },
  );
  test('absent token does not contact authentication server', () async {
    final sessions = _sessions(
      _Vault(),
      renew: (_) async => throw StateError('must not renew'),
    );
    expect(await sessions.restore(), isNull);
  });
  test(
    'rejected renewal clears token but unavailable and throttle preserve it',
    () async {
      for (final kind in AuthFailureKind.values) {
        final vault = _Vault()..value = 'old-refresh';
        final sessions = _sessions(
          vault,
          renew: (_) async => throw AuthFailure(kind),
        );
        if (kind == AuthFailureKind.rejected) {
          expect(await sessions.restore(), isNull);
          expect(vault.value, isNull);
        } else {
          await expectLater(sessions.restore(), throwsA(isA<AuthFailure>()));
          expect(vault.value, 'old-refresh');
        }
      }
    },
  );
  test(
    'login persists renewal token without storing password or access token',
    () async {
      final vault = _Vault();
      final sessions = _sessions(vault);
      expect(
        await sessions.login('buyer@example.com', 'secret-password'),
        same(_session),
      );
      expect(vault.value, 'new-refresh');
      expect(vault.writes, ['new-refresh']);
    },
  );
  test(
    'failed server logout cannot claim local or global session closed',
    () async {
      final vault = _Vault()..value = 'old-refresh';
      final sessions = _sessions(
        vault,
        revoke: (_) async =>
            throw const AuthFailure(AuthFailureKind.unavailable),
      );
      await expectLater(sessions.logout(_session), throwsA(isA<AuthFailure>()));
      expect(vault.value, 'old-refresh');
    },
  );
  test('late renewal cannot resurrect a session after queued logout', () async {
    final vault = _Vault()..value = 'old-refresh';
    final response = Completer<Session>();
    final sessions = _sessions(vault, renew: (_) => response.future);
    final restoring = sessions.restore();
    final closing = sessions.logout(_session);
    await Future<void>.delayed(Duration.zero);
    response.complete(_session);
    await restoring;
    await closing;
    expect(vault.value, isNull);
  });
  test(
    'vault failure is explicit and never downgraded to insecure persistence',
    () async {
      final vault = _Vault()..failWrite = true;
      await expectLater(
        _sessions(vault).login('buyer@example.com', 'secret'),
        throwsA(isA<AuthFailure>()),
      );
      expect(vault.value, isNull);
    },
  );
}

AccountSessions _sessions(
  _Vault vault, {
  Future<Session> Function(String)? renew,
  Future<void> Function(Session)? revoke,
}) => AccountSessions(
  scope: _scope,
  tokens: vault,
  authenticate: (_, _) async => _session,
  renew: renew ?? (_) async => _session,
  revoke: revoke ?? (_) async {},
);

final class _Vault implements RefreshTokens {
  String? value;
  bool failWrite = false;
  final scopes = <String>[], writes = <String>[];
  @override
  Future<String?> read(String scope) async {
    scopes.add(scope);
    return value;
  }

  @override
  Future<void> write(String scope, String token) async {
    if (failWrite) throw const TokenStorageFailure();
    scopes.add(scope);
    writes.add(token);
    value = token;
  }

  @override
  Future<void> clear(String scope) async {
    scopes.add(scope);
    value = null;
  }
}
