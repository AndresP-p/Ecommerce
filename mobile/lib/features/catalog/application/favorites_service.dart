import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final class FavoritesService {
  FavoritesService._({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
          );

  static final FavoritesService instance = FavoritesService._();

  final FlutterSecureStorage _storage;
  final ValueNotifier<Set<int>> favoritesNotifier = ValueNotifier<Set<int>>({});
  Future<void>? _initializing;
  int _generation = 0;

  static const _storageKey = 'ecommerce_user_favorites_v1';
  String _key = _storageKey;

  Future<void> bindBuyer(String? buyerId, {String scope = ''}) async {
    final key = buyerId == null
        ? _storageKey
        : '$_storageKey:${Uri.encodeComponent(scope)}:${Uri.encodeComponent(buyerId)}';
    if (_key == key) return;
    _key = key;
    _generation++;
    _initializing = null;
    favoritesNotifier.value = {};
    if (buyerId != null) await init();
  }

  Set<int> get favoriteIds => favoritesNotifier.value;

  bool isFavorite(int productId) => favoritesNotifier.value.contains(productId);

  Future<void> init() => _initializing ??= _read();

  Future<void> _read() async {
    final generation = _generation;
    try {
      final raw = await _storage.read(key: _key);
      if (generation != _generation) return;
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          favoritesNotifier.value = decoded.map((e) => e as int).toSet();
        }
      }
    } catch (_) {
      // In case of storage issues or test mocks, start with empty set.
    }
  }

  Future<bool> toggleFavorite(int productId) async {
    final generation = _generation;
    final key = _key;
    await init();
    if (generation != _generation) return false;
    final current = Set<int>.from(favoritesNotifier.value);
    final isFav = current.contains(productId);
    if (isFav) {
      current.remove(productId);
    } else {
      current.add(productId);
    }
    favoritesNotifier.value = current;
    try {
      await _storage.write(key: key, value: jsonEncode(current.toList()));
    } catch (_) {}
    return !isFav;
  }
}
