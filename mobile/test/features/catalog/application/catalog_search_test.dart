import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';
import 'package:ecommerce_mobile/features/catalog/infrastructure/http_catalog_repository.dart';
import 'package:ecommerce_mobile/shared/http/api_endpoint.dart';

void main() {
  test('cursor is encoded without offset growth and rejects conflicting pagination', () async {
    final client = MockClient((request) async {
      expect(request.url.queryParameters['afterId'], '15000');
      expect(request.url.queryParameters['offset'], '0');
      return http.Response('[]', 200);
    });
    addTearDown(client.close);
    final useCase = ListProducts(
      HttpCatalogRepository(client, ApiEndpoint('https://shop.example/api')),
    );
    await useCase(afterId: 15000, limit: 21);
    expect(() => useCase(afterId: 0), throwsArgumentError);
    expect(() => useCase(afterId: 2, offset: 20), throwsArgumentError);
  });
  test(
    'normalizes boundary spaces, preserves literal punctuation and category',
    () async {
      final source = _Source();
      await ListProducts(source)(
        search: '  Café_50%\\  ',
        categoryId: 3,
        offset: 20,
      );
      expect(source.search, 'Café_50%\\');
      expect(source.category, 3);
      await ListProducts(source)(search: '   ');
      expect(source.search, isNull);
    },
  );

  test('invalid search never reaches provider', () {
    final source = _Source();
    for (final search in ['x' * 121, 'a\n', '\u0085', '\u0000']) {
      expect(() => ListProducts(source)(search: search), throwsArgumentError);
    }
    expect(source.calls, 0);
  });

  test(
    'HTTP query encodes literal Unicode and preserves deployment prefix',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/tienda/api/products');
        expect(request.url.queryParameters, {
          'offset': '20',
          'limit': '20',
          'categoryId': '3',
          'search': 'Café_50%\\',
        });
        return http.Response('[]', 200);
      });
      addTearDown(client.close);
      await ListProducts(
        HttpCatalogRepository(
          client,
          ApiEndpoint('https://shop.example/tienda/api'),
        ),
      )(offset: 20, categoryId: 3, search: 'Café_50%\\');
    },
  );
}

class _Source implements CatalogRepository {
  String? search;
  int? category;
  int calls = 0;
  @override
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  }) async {
    calls++;
    this.search = search;
    category = categoryId;
    return [];
  }
}
