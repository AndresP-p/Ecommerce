import 'package:flutter_test/flutter_test.dart';
import 'package:ecommerce_mobile/features/orders/application/order_history_filter.dart';

void main() {
  final now = DateTime.utc(2026, 11, 14, 20);
  test('invalid bounds, reference and state are rejected locally', () {
    for (final filter in [
      OrderHistoryFilter(from: now.subtract(const Duration(microseconds: 1))),
      OrderHistoryFilter(from: now.add(const Duration(days: 1))),
      OrderHistoryFilter(before: now.add(const Duration(days: 2))),
      OrderHistoryFilter(from: now, before: now),
      const OrderHistoryFilter(state: 'unknown'),
      const OrderHistoryFilter(reference: 'S\u008542'),
      OrderHistoryFilter(reference: 'a' * 65),
    ]) {
      expect(() => filter.toQuery(now: now), throwsArgumentError);
    }
  });
  test(
    'empty filters omit all query keys and end of local today is permitted',
    () {
      expect(const OrderHistoryFilter().toQuery(now: now), isEmpty);
      final end = DateTime.parse('2026-11-15T00:00:00-05:00');
      expect(
        OrderHistoryFilter(before: end).toQuery(now: now)['issuedBefore'],
        '2026-11-15T05:00:00.000Z',
      );
    },
  );
}
