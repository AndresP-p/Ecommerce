import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../application/session.dart';
import '../application/buyer_profile.dart';
import '../../../shared/http/api_endpoint.dart';
import '../../../shared/http/api_transport.dart';
import '../../../shared/http/json_value.dart';

final class HttpAccounts {
  const HttpAccounts(this.client, this.endpoint);
  final http.Client client;
  final ApiEndpoint endpoint;
  Future<String> identify(Session session) async => (await profile(session)).id;

  Future<BuyerProfile> profile(Session session) => _profile(session);

  Future<BuyerProfile> saveName(Session session, String name) =>
      _profile(session, name: name);

  Future<BuyerProfile> _profile(Session session, {String? name}) async {
    try {
      final response = await ApiTransport(client).send(
        endpoint.route(['auth', 'me']),
        method: name == null ? 'GET' : 'PATCH',
        body: name == null ? null : {'name': name},
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const AuthFailure(AuthFailureKind.rejected);
      }
      if (response.statusCode == 429) {
        throw const AuthFailure(AuthFailureKind.throttled);
      }
      if (response.statusCode != 200) {
        throw const AuthFailure(AuthFailureKind.unavailable);
      }
      final body = JsonValue.object(
        jsonDecode(utf8.decode(response.bodyBytes)),
      );
      final id = JsonValue.text(body['id']);
      if (id.trim() != id || id.trim().isEmpty || id.length > 128) {
        throw const FormatException('Invalid buyer identity');
      }
      final savedName = body['name'];
      final email = body['email'];
      return BuyerProfile(
        id,
        savedName == null ? null : JsonValue.text(savedName),
        email == null ? null : JsonValue.text(email),
      );
    } on http.ClientException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    } on FormatException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    }
  }

  Future<void> logout(Session session) async {
    try {
      final response = await ApiTransport(client).send(
        endpoint.route(['auth', 'logout']),
        method: 'POST',
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      );
      if (response.statusCode == 200) return;
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const AuthFailure(AuthFailureKind.rejected);
      }
      if (response.statusCode == 429) {
        throw const AuthFailure(AuthFailureKind.throttled);
      }
      throw const AuthFailure(AuthFailureKind.unavailable);
    } on http.ClientException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    }
  }

  Future<void> register(String email, String password, [String? name]) async {
    await _post('register', {
      'email': email.trim(),
      'password': password,
      if (name != null) 'name': name.trim(),
    });
  }

  Future<http.Response> _credentials(
    String route,
    String email,
    String password,
  ) async {
    return _post(route, {'email': email.trim(), 'password': password});
  }

  Future<http.Response> _post(String route, Map<String, Object> body) async {
    try {
      final response = await ApiTransport(client)
          .send(endpoint.route(['auth', route]), method: 'POST', body: body);
      if (response.statusCode == 429) {
        throw const AuthFailure(AuthFailureKind.throttled);
      }
      if (response.statusCode == 400 || response.statusCode == 401) {
        throw const AuthFailure(AuthFailureKind.rejected);
      }
      if (response.statusCode != 200) {
        throw const AuthFailure(AuthFailureKind.unavailable);
      }
      return response;
    } on http.ClientException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    }
  }

  Future<Session> login(String email, String password) async =>
      _session(await _credentials('login', email, password));

  Future<Session> refresh(String token) async {
    if (token.isEmpty || token.length > 16384 || token.trim() != token) {
      throw const AuthFailure(AuthFailureKind.rejected);
    }
    return _session(await _post('refresh', {'refreshToken': token}));
  }

  Session _session(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map<String, dynamic> ||
          !_validToken(body['accessToken']) ||
          !_validToken(body['refreshToken']) ||
          body['expiresIn'] is! int ||
          body['expiresIn'] <= 0 ||
          body['expiresIn'] > 2147483647 ||
          (body['tokenType'] != null && body['tokenType'] != 'Bearer')) {
        throw const FormatException();
      }
      return Session(
        body['accessToken'] as String,
        body['refreshToken'] as String,
        body['expiresIn'] as int,
      );
    } on FormatException {
      throw const AuthFailure(AuthFailureKind.unavailable);
    }
  }

  bool _validToken(Object? value) =>
      value is String &&
      value.isNotEmpty &&
      value.length <= 16384 &&
      !RegExp(r'[\x00-\x20\x7f]').hasMatch(value);
}
