final class Session {
  const Session(this.accessToken, this.refreshToken, this.expiresIn);
  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  @override
  String toString() => 'Session(redacted)';
}

enum AuthFailureKind { rejected, throttled, unavailable }

final class AuthFailure implements Exception {
  const AuthFailure(this.kind);
  final AuthFailureKind kind;
}
