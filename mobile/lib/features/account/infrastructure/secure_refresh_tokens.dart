import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../application/account_sessions.dart';

/// Platform encryption owns key material. Never falls back to plain preferences.
final class SecureRefreshTokens implements RefreshTokens {
  SecureRefreshTokens([
    this.storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
    ),
  ]);
  final FlutterSecureStorage storage;
  String _key(String scope) =>
      'account-refresh-v1:${base64Url.encode(utf8.encode(scope))}';
  @override
  Future<String?> read(String scope) =>
      _guard(() => storage.read(key: _key(scope)));
  @override
  Future<void> write(String scope, String token) =>
      _guard(() => storage.write(key: _key(scope), value: token));
  @override
  Future<void> clear(String scope) =>
      _guard(() => storage.delete(key: _key(scope)));

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PlatformException {
      throw const TokenStorageFailure();
    } on MissingPluginException {
      throw const TokenStorageFailure();
    } on UnsupportedError {
      throw const TokenStorageFailure();
    }
  }
}
