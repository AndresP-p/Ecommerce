import 'session.dart';

/// A platform adapter must encrypt these tokens; no passwords or access tokens.
abstract interface class RefreshTokens {
  Future<String?> read(String scope);
  Future<void> write(String scope, String token);
  Future<void> clear(String scope);
}

final class TokenStorageFailure implements Exception {
  const TokenStorageFailure();
}

/// Serializes renewal/login/logout so late results cannot restore a closed session.
final class AccountSessions {
  AccountSessions({
    required this.scope,
    required this.tokens,
    required this.authenticate,
    required this.renew,
    required this.revoke,
  });
  final String scope;
  final RefreshTokens tokens;
  final Future<Session> Function(String, String) authenticate;
  final Future<Session> Function(String) renew;
  final Future<void> Function(Session) revoke;
  Future<void> _tail = Future<void>.value();

  Future<Session> login(String email, String password) => _serial(() async {
    final session = await authenticate(email, password);
    await tokens.write(scope, session.refreshToken);
    return session;
  });

  Future<Session?> restore() => _serial(() async {
    final token = await tokens.read(scope);
    if (token == null) return null;
    try {
      final session = await renew(token);
      await tokens.write(scope, session.refreshToken);
      return session;
    } on AuthFailure catch (error) {
      if (error.kind != AuthFailureKind.rejected) rethrow;
      await tokens.clear(scope);
      return null;
    }
  });

  Future<void> logout(Session session) => _serial(() async {
    await revoke(session);
    await tokens.clear(scope);
  });

  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) async {
      try {
        return await action();
      } on TokenStorageFailure {
        throw const AuthFailure(AuthFailureKind.unavailable);
      }
    });
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace trace) {},
    );
    return result;
  }
}
