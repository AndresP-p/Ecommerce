namespace ECommerce.Domain.Orders;

public sealed record OrderSummary(int Id, string OwnerId, string Reference, string State,
    DateTimeOffset IssuedAt, string Currency, decimal Total, string InvoiceState, string? DeliveryState = null, int? PreviewProductId = null);
public sealed record OrderItem(int ProductId, string Name, decimal Quantity, decimal UnitPrice,
    decimal DiscountPercent, decimal Subtotal, decimal Tax, decimal Total);
public sealed record OrderTransfer(string Reference, string State);
public sealed record OrderDetails(OrderSummary Header, decimal Untaxed, decimal Tax,
    IReadOnlyList<OrderItem> Lines, IReadOnlyList<OrderTransfer> Transfers);
public sealed record OrderHistoryPage(IReadOnlyList<OrderSummary> Items, int TotalCount);
