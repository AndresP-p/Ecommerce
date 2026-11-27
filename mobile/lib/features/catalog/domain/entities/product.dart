import 'product_attribute_value.dart';

final class Product {
  const Product({
    required this.id,
    this.templateId,
    this.isNew = false,
    this.attributes = const [],
    required this.name,
    required this.indicativePrice,
    this.currency = '',
    this.description = '',
    this.imageUri,
    this.galleryUris = const [],
    this.availablePairs,
  });
  final Uri? imageUri;
  final List<Uri> galleryUris;
  final int? availablePairs;
  final String currency;
  final String description;
  final int id;

  /// Parent model identity. Null means the server did not provide one.
  /// Never substitute a name or a variant ID when grouping products.
  final int? templateId;
  final bool isNew;
  final List<ProductAttributeValue> attributes;
  final String name;
  final double indicativePrice;
}
