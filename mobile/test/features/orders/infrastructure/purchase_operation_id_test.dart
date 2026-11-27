import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/orders/domain/operation_id.dart';
import 'package:ecommerce_mobile/features/orders/infrastructure/purchase_operation_id.dart';

void main() {
  test('production operation identifiers are canonical RFC UUIDv4 values', () {
    final values = List.generate(128, (_) => newPurchaseOperationId());
    expect(values.toSet().length, values.length);
    for (final value in values) {
      expect(
        value,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      expect(() => validateOperationId(value), returnsNormally);
    }
  });
}
