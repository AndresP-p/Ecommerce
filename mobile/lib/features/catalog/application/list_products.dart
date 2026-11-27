import '../domain/entities/product.dart';
import 'catalog_repository.dart';
import 'catalog_filter.dart';

final class ListProducts {
  const ListProducts(this.repository);
  final CatalogRepository repository;
  Future<List<Product>> call({
    int offset = 0,
    int limit = 20,
    int? categoryId,
    String? search,
    int? afterId,
  }) {
    final filter = CatalogFilter(search: search, categoryId: categoryId);
    if (afterId != null && (afterId <= 0 || offset != 0)) {
      throw ArgumentError('Invalid cursor');
    }
    if (offset < 0 || offset > 10000 || limit < 1 || limit > 50) {
      throw ArgumentError('Invalid pagination');
    }
    return repository.list(
      offset: offset,
      limit: limit,
      categoryId: filter.categoryId,
      afterId: afterId,
      search: filter.search,
    );
  }
}
