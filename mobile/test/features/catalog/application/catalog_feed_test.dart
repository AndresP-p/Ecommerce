import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_feed.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';

void main() {
  test(
    'loads bounded cursor pages once, probes end without an empty-page request',
    () async {
      final source = _Source();
      final feed = CatalogFeed(ListProducts(source));
      final first = feed.reset(search: ' café ', categoryId: 3);
      expect(source.calls.single.limit, 21);
      await feed.loadNext();
      expect(source.calls.length, 1);
      source.calls.first.result.complete(_page(1, 21));
      await first;
      expect(feed.items.length, 20);
      expect(feed.hasMore, isTrue);
      final next = feed.loadNext();
      expect(source.calls.last.afterId, 20);
      expect(source.calls.last.search, 'café');
      expect(source.calls.last.category, 3);
      source.calls.last.result.complete(_page(21, 5));
      await next;
      expect(feed.items.length, 25);
      expect(feed.hasMore, isFalse);
      await feed.loadNext();
      expect(source.calls.length, 2);
    },
  );
  test('old filter response cannot append or replace new results', () async {
    final source = _Source();
    final feed = CatalogFeed(ListProducts(source));
    final old = feed.reset(search: 'Viejo', categoryId: 2);
    final current = feed.reset(search: 'Nuevo', categoryId: 3);
    source.calls.last.result.complete(_page(100, 3));
    await current;
    source.calls.first.result.complete(_page(1, 21));
    await old;
    expect(feed.items.map((p) => p.id), [100, 101, 102]);
    expect(feed.filter.search, 'Nuevo');
    expect(feed.filter.categoryId, 3);
    expect(feed.hasMore, isFalse);
  });
  test('append failure preserves content and retries same cursor', () async {
    final source = _Source();
    final feed = CatalogFeed(ListProducts(source));
    final first = feed.reset();
    source.calls.first.result.complete(_page(1, 21));
    await first;
    final next = feed.loadNext();
    source.calls.last.result.completeError(const CatalogUnavailable());
    await next;
    expect(feed.items.length, 20);
    expect(feed.error, isA<CatalogUnavailable>());
    final retry = feed.loadNext();
    expect(source.calls.last.afterId, 20);
    source.calls.last.result.complete(_page(21, 1));
    await retry;
    expect(feed.items.length, 21);
    expect(feed.error, isNull);
  });
  test(
    'invalid page ordering cannot loop or duplicate loaded products',
    () async {
      final source = _Source();
      final feed = CatalogFeed(ListProducts(source));
      final first = feed.reset();
      source.calls.first.result.complete(_page(1, 21));
      await first;
      final next = feed.loadNext();
      source.calls.last.result.complete(_page(1, 21));
      await next;
      expect(feed.items.length, 20);
      expect(feed.error, isA<CatalogUnavailable>());
    },
  );
  test('dispose prevents stale completion notifications', () async {
    final source = _Source();
    var notifications = 0;
    final feed = CatalogFeed(
      ListProducts(source),
      onChanged: () => notifications++,
    );
    final pending = feed.reset();
    feed.dispose();
    final before = notifications;
    source.calls.first.result.complete(_page(1, 5));
    await pending;
    expect(notifications, before);
    expect(feed.items, isEmpty);
  });
}

List<Product> _page(int start, int count) => List.generate(
  count,
  (i) =>
      Product(id: start + i, name: 'Artículo ${start + i}', indicativePrice: 1),
);

class _Call {
  _Call(this.afterId, this.limit, this.search, this.category);
  final int? afterId, category;
  final int limit;
  final String? search;
  final result = Completer<List<Product>>();
}

class _Source implements CatalogRepository {
  final calls = <_Call>[];
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) {
    expect(offset, 0);
    final call = _Call(afterId, limit, search, categoryId);
    calls.add(call);
    return call.result.future;
  }
}
