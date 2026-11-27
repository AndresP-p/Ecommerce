import '../../account/application/session.dart';
import '../domain/order.dart';
import 'order_history_filter.dart';
export 'order_history_filter.dart';

abstract interface class OrderReader {
  Future<OrderHistoryPage> list(
    Session session, {
    required int offset,
    required int limit,
    OrderHistoryFilter? filter,
  });
  Future<OrderDetails?> find(Session session, int id);
}

enum OrderFailureKind { unauthorized, throttled, unavailable }

final class OrderFailure implements Exception {
  const OrderFailure(this.kind);
  final OrderFailureKind kind;
}
