import '../domain/entities/product.dart';

abstract interface class CatalogRepository {
  Future<List<Product>> list({
    required int offset,
    required int limit,
    int? categoryId,
    String? search,
    int? afterId,
  });
}

final class CatalogUnavailable implements Exception {
  const CatalogUnavailable();
}
