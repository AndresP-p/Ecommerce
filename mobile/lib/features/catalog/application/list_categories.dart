import '../domain/entities/category.dart';

abstract interface class CategoryReader {
  Future<List<Category>> categories();
}

final class ListCategories {
  const ListCategories(this.reader);
  final CategoryReader reader;
  Future<List<Category>> call() => reader.categories();
}
