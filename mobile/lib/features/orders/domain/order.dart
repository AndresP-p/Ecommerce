final class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.reference,
    required this.state,
    required this.issuedAt,
    required this.currency,
    required this.total,
    required this.invoiceState,
    this.deliveryState,
    this.previewProductId,
  });
  final int id;
  final String? deliveryState;
  final int? previewProductId;
  final String reference, state, currency, invoiceState;
  final DateTime issuedAt;
  final double total;
}

final class OrderItem {
  const OrderItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.discountPercent,
    required this.subtotal,
    required this.tax,
    required this.total,
  });
  final int productId;
  final String name;
  final double quantity, unitPrice, discountPercent, subtotal, tax, total;
}

final class OrderTransfer {
  const OrderTransfer(this.reference, this.state);
  final String reference, state;
}

final class OrderDetails {
  OrderDetails({
    required this.header,
    required this.untaxed,
    required this.tax,
    required List<OrderItem> lines,
    required List<OrderTransfer> transfers,
  }) : lines = List.unmodifiable(lines),
       transfers = List.unmodifiable(transfers);
  final OrderSummary header;
  final double untaxed, tax;
  final List<OrderItem> lines;
  final List<OrderTransfer> transfers;
}

final class OrderHistoryPage {
  OrderHistoryPage(List<OrderSummary> items, this.totalCount)
    : items = List.unmodifiable(items);
  final List<OrderSummary> items;
  final int totalCount;
}
