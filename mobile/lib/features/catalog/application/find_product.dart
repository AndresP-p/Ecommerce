import '../domain/entities/product.dart';

abstract interface class ProductReader {
  Future<Product?> find(int id);
}

final class FindProduct {
  const FindProduct(this.reader);
  final ProductReader reader;
  Future<Product?> call(int id) {
    if (id <= 0) throw ArgumentError('Invalid product');
    return reader.find(id);
  }
}
