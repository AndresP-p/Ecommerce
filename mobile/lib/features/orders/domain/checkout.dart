final class CheckoutLine {
  const CheckoutLine(this.productId, this.quantity);
  final int productId, quantity;
}

final class CheckoutQuote {
  const CheckoutQuote({
    required this.currency,
    required this.precision,
    required this.untaxed,
    required this.tax,
    required this.total,
    required this.acceptanceToken,
    required this.expiresAt,
  });
  final String currency, acceptanceToken;
  final int precision;
  final double untaxed, tax, total;
  final DateTime expiresAt;
  @override
  String toString() => 'CheckoutQuote($currency, acceptance redacted)';
}

final class CheckoutReceipt {
  const CheckoutReceipt(this.id, this.reference, this.orderState);
  final int id;
  final String reference, orderState;
}

enum CheckoutState { pending, confirmed, rejected }

final class CheckoutOutcome {
  const CheckoutOutcome(this.operationId, this.state, {this.receipt});
  final String operationId;
  final CheckoutState state;
  final CheckoutReceipt? receipt;
}
