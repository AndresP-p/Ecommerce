import 'dart:collection';

import '../domain/entities/product.dart';
import 'catalog_filter.dart';
import 'catalog_repository.dart';
import 'list_products.dart';

/// Query/cursor lifecycle, independent of widgets and HTTP implementation.
final class CatalogFeed {
  CatalogFeed(this._list, {this.onChanged});
  final ListProducts _list;
  final void Function()? onChanged;
  static const pageSize = 20;
  final _items = <Product>[];
  List<Product> get items => UnmodifiableListView(_items);
  CatalogFilter filter = CatalogFilter();
  bool loading = false;
  bool hasMore = true;
  CatalogUnavailable? error;
  int _generation = 0;
  bool _disposed = false;

  Future<void> reset({String? search, int? categoryId}) {
    final next = CatalogFilter(search: search, categoryId: categoryId);
    if (_disposed) return Future.value();
    _generation++;
    filter = next;
    _items.clear();
    loading = false;
    hasMore = true;
    error = null;
    return loadNext();
  }

  Future<void> loadNext() async {
    if (_disposed || loading || !hasMore) return;
    final generation = _generation;
    final afterId = _items.isEmpty ? null : _items.last.id;
    loading = true;
    error = null;
    _notify();
    try {
      final page = await _list(
        limit: pageSize + 1,
        afterId: afterId,
        search: filter.search,
        categoryId: filter.categoryId,
      );
      if (_disposed || generation != _generation) return;
      var previous = afterId ?? 0;
      for (final product in page) {
        if (product.id <= previous) throw const CatalogUnavailable();
        previous = product.id;
      }
      if (page.length > pageSize + 1) throw const CatalogUnavailable();
      hasMore = page.length > pageSize;
      _items.addAll(page.take(pageSize));
    } catch (failure) {
      if (!_disposed && generation == _generation) {
        error = const CatalogUnavailable();
      }
      if (failure is! CatalogUnavailable) rethrow;
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) onChanged?.call();
  }

  void dispose() {
    _disposed = true;
    _generation++;
  }
}
