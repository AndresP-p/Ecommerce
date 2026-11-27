import '../../account/application/session.dart';
import '../domain/checkout.dart';
export '../domain/checkout.dart';

abstract interface class Checkout {
  Future<CheckoutQuote> quote(Session session, List<CheckoutLine> lines);
  Future<CheckoutOutcome> confirm(
    Session session,
    String operationId,
    List<CheckoutLine> lines,
    String acceptanceToken, {
    String? stripeSessionId,
  });
  Future<CheckoutOutcome?> status(Session session, String operationId);
  Future<CheckoutOutcome> retry(Session session, String operationId);
}

enum CheckoutFailureKind {
  unauthorized,
  throttled,
  reviewRequired,
  unavailable,
  missing,
}

final class CheckoutFailure implements Exception {
  const CheckoutFailure(this.kind);
  final CheckoutFailureKind kind;
}

List<CheckoutLine> snapshotCheckoutLines(List<CheckoutLine> lines) {
  if (lines.isEmpty ||
      lines.length > 100 ||
      lines.any(
        (line) =>
            line.productId <= 0 || line.quantity < 1 || line.quantity > 999,
      ) ||
      lines.map((line) => line.productId).toSet().length != lines.length) {
    throw ArgumentError('Invalid checkout cart');
  }
  return List.unmodifiable(lines);
}
