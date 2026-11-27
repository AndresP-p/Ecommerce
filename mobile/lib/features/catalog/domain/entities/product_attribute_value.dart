final class ProductAttributeValue {
  const ProductAttributeValue({
    required this.attributeId,
    required this.attribute,
    required this.valueId,
    required this.value,
  });
  final int attributeId, valueId;
  final String attribute, value;
}
