import '../domain/entities/product.dart';

abstract interface class VariantReader {
  Future<List<Product>> listVariants(
    int templateId, {
    int? afterId,
    int limit = 50,
  });
}
