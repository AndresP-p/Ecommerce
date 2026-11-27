import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/catalog/application/catalog_repository.dart';
import 'package:ecommerce_mobile/features/catalog/application/list_products.dart';
import 'package:ecommerce_mobile/features/catalog/domain/entities/product.dart';

class StubCatalog implements CatalogRepository {
  bool fail = false;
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
    if (fail) throw const CatalogUnavailable();
    return [const Product(id: 7, name: 'Café', indicativePrice: 12.5)];
  }
}

void main() {
  test(
    'PA-02 returns repository products and preserves provider failure',
    () async {
      final repository = StubCatalog();
      final useCase = ListProducts(repository);
      expect((await useCase()).single.name, 'Café');
      repository.fail = true;
      await expectLater(useCase(), throwsA(isA<CatalogUnavailable>()));
    },
  );
  test('invalid pagination never calls repository', () {
    final repository = StubCatalog();
    final useCase = ListProducts(repository);
    for (final limit in [0, -1, 51]) {
      expect(() => useCase(limit: limit), throwsArgumentError);
    }
    expect(() => useCase(offset: -1), throwsArgumentError);
    expect(repository.calls, 0);
  });
}
