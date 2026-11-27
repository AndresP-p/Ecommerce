/// One validation boundary shared by explicit search and incremental loading.
final class CatalogFilter {
  factory CatalogFilter({String? search, int? categoryId}) {
    if (categoryId != null && categoryId <= 0) {
      throw ArgumentError('Invalid category');
    }
    if (search != null &&
        (search.length > 120 ||
            RegExp(r'[\x00-\x1f\x7f-\x9f]').hasMatch(search))) {
      throw ArgumentError('Invalid search');
    }
    final value = search?.trim();
    return CatalogFilter._(
      value == null || value.isEmpty ? null : value,
      categoryId,
    );
  }
  const CatalogFilter._(this.search, this.categoryId);
  final String? search;
  final int? categoryId;
}
